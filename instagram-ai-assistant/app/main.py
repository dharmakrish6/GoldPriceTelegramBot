"""FastAPI app: Meta webhooks in, AI replies out, plus a small owner dashboard."""
import html
import logging
import re
import secrets

from fastapi import BackgroundTasks, Depends, FastAPI, HTTPException, Query, Request
from fastapi.responses import HTMLResponse, PlainTextResponse, RedirectResponse
from fastapi.security import HTTPBasic, HTTPBasicCredentials

from .agent import SalesAgent
from .config import get_settings, load_business_profile
from .instagram import InstagramClient, verify_signature
from .store import Store

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
log = logging.getLogger("assistant")

settings = get_settings()
app = FastAPI(title="Instagram AI Sales Assistant")


class Services:
    """Created lazily so tests can swap in fakes."""
    store: Store | None = None
    agent: SalesAgent | None = None
    ig: InstagramClient | None = None
    profile: dict | None = None

    @classmethod
    def init(cls):
        if cls.store is None:
            cls.profile = load_business_profile()
            cls.store = Store(settings.database_path)
            cls.agent = SalesAgent(cls.profile, settings.anthropic_model, settings.claude_effort)
            cls.ig = InstagramClient(settings.ig_account_id, settings.ig_access_token, settings.graph_api_base)
        return cls


# ---------------------------------------------------------------- webhooks
@app.get("/webhook")
def verify_webhook(
    mode: str = Query(alias="hub.mode", default=""),
    token: str = Query(alias="hub.verify_token", default=""),
    challenge: str = Query(alias="hub.challenge", default=""),
):
    """Meta calls this once when you register the webhook URL."""
    if mode == "subscribe" and settings.meta_verify_token and secrets.compare_digest(token, settings.meta_verify_token):
        return PlainTextResponse(challenge)
    raise HTTPException(403, "Verification failed")


@app.post("/webhook")
async def receive_webhook(request: Request, background: BackgroundTasks):
    body = await request.body()
    if not verify_signature(settings.meta_app_secret, body, request.headers.get("X-Hub-Signature-256")):
        raise HTTPException(401, "Bad signature")
    payload = await request.json()
    # Answer Meta within a few seconds; do the AI work in the background.
    background.add_task(process_payload, payload)
    return {"ok": True}


def process_payload(payload: dict) -> None:
    if payload.get("object") != "instagram":
        return
    for entry in payload.get("entry", []):
        for event in entry.get("messaging", []):
            try:
                handle_message_event(event)
            except Exception:
                log.exception("Failed to handle message event")
        for change in entry.get("changes", []):
            if change.get("field") == "comments":
                try:
                    handle_comment(change.get("value", {}))
                except Exception:
                    log.exception("Failed to handle comment")


def handle_message_event(event: dict) -> None:
    s = Services.init()
    message = event.get("message")
    if not message or message.get("is_deleted"):
        return
    mid, text = message.get("mid"), message.get("text")

    if message.get("is_echo"):
        # A message sent from the business account. If we didn't send it, a human
        # replied from the Instagram app -> pause the AI for this conversation.
        customer_id = event["recipient"]["id"]
        if mid and not s.store.has_mid(mid):
            s.store.upsert_conversation(customer_id)
            s.store.add_message(customer_id, "human", text or "[attachment]", mid=mid)
            s.store.set_paused(customer_id, True)
            log.info("Human took over conversation %s", customer_id)
        return

    user_id = event["sender"]["id"]
    if not text:
        text = "[The customer sent an attachment (photo, video, sticker or voice note)]"
    s.store.upsert_conversation(user_id)
    if not s.store.add_message(user_id, "customer", text, mid=mid):
        return  # duplicate delivery

    if s.store.get_conversation(user_id)["ai_paused"]:
        log.info("AI paused for %s; leaving it for the team", user_id)
        return

    decision = s.agent.decide(s.store.recent_messages(user_id, settings.history_limit))
    s.store.set_intent(user_id, decision.intent)
    s.store.save_lead(user_id, decision.lead.model_dump())

    reply = decision.reply.strip()
    if decision.needs_human:
        s.store.add_handoff(user_id, decision.handoff_reason)
        s.store.set_paused(user_id, True)
        reply = reply or s.profile.get("handoff_message", "")
    if reply and decision.intent != "spam":
        send_reply(user_id, reply)


def send_reply(user_id: str, text: str) -> None:
    s = Services.init()
    if not settings.auto_send:
        s.store.add_message(user_id, "ai", text, sent=False)
        log.info("[draft, AUTO_SEND=false] to %s: %s", user_id, text)
        return
    result = s.ig.send_dm(user_id, text)
    s.store.add_message(user_id, "ai", text, mid=result.get("message_id"))


def handle_comment(value: dict) -> None:
    """Comment-to-DM: someone comments a keyword (e.g. PRICE) -> they get a DM."""
    s = Services.init()
    commenter = value.get("from", {})
    if commenter.get("id") == settings.ig_account_id:
        return  # our own comment
    text = value.get("text") or ""
    for keyword, dm_text in s.profile.get("comment_keywords", {}).items():
        if re.search(rf"\b{re.escape(keyword)}\b", text, re.IGNORECASE):
            if settings.auto_send:
                s.ig.private_reply_to_comment(value["id"], dm_text)
            s.store.upsert_conversation(commenter.get("id", value["id"]), commenter.get("username"))
            s.store.add_message(commenter.get("id", value["id"]), "ai", dm_text, sent=settings.auto_send)
            log.info("Keyword %s on comment %s -> DM sent", keyword, value["id"])
            return


# ---------------------------------------------------------------- dashboard
security = HTTPBasic()


def owner(creds: HTTPBasicCredentials = Depends(security)) -> None:
    ok = settings.dashboard_password and secrets.compare_digest(creds.password, settings.dashboard_password)
    if not ok:
        raise HTTPException(401, "Unauthorized", headers={"WWW-Authenticate": "Basic"})


@app.get("/api/conversations", dependencies=[Depends(owner)])
def api_conversations():
    return Services.init().store.list_conversations()


@app.get("/api/conversations/{user_id}", dependencies=[Depends(owner)])
def api_conversation(user_id: str):
    s = Services.init()
    return {"conversation": s.store.get_conversation(user_id), "messages": s.store.recent_messages(user_id, 200)}


@app.post("/api/conversations/{user_id}/resume", dependencies=[Depends(owner)])
def api_resume(user_id: str):
    Services.init().store.set_paused(user_id, False)
    return RedirectResponse("/", status_code=303)


@app.post("/api/conversations/{user_id}/pause", dependencies=[Depends(owner)])
def api_pause(user_id: str):
    Services.init().store.set_paused(user_id, True)
    return RedirectResponse("/", status_code=303)


@app.get("/", response_class=HTMLResponse, dependencies=[Depends(owner)])
def dashboard():
    rows = Services.init().store.list_conversations()
    e = lambda v: html.escape(str(v or ""))  # noqa: E731
    body = "".join(
        f"<tr class='{e(r['status'])}'><td>{e(r['username'] or r['user_id'])}</td><td>{e(r['status'])}</td>"
        f"<td>{e(r['last_intent'])}</td><td>{e(r['name'])} {e(r['phone'])} {e(r['email'])}<br><small>{e(r['interest'])}</small></td>"
        f"<td>{e(r['last_text'])[:120]}</td>"
        f"<td><form method=post action='/api/conversations/{e(r['user_id'])}/{'resume' if r['ai_paused'] else 'pause'}'>"
        f"<button>{'Resume AI' if r['ai_paused'] else 'Pause AI'}</button></form></td></tr>"
        for r in rows
    )
    return f"""<!doctype html><html><head><meta charset=utf-8><title>Inbox</title>
<style>body{{font-family:system-ui;margin:2rem}}table{{border-collapse:collapse;width:100%}}
td,th{{border-bottom:1px solid #ddd;padding:.5rem;text-align:left;vertical-align:top}}
tr.needs_human{{background:#fff4e5}}</style></head><body>
<h1>Instagram AI inbox</h1><p>Orange rows need a human. Reply in the Instagram app, then press "Resume AI".</p>
<table><tr><th>Customer</th><th>Status</th><th>Intent</th><th>Lead</th><th>Last message</th><th></th></tr>{body}</table>
</body></html>"""

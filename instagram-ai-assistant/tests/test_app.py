import hashlib
import hmac
import json
import os
from types import SimpleNamespace

os.environ.update(META_APP_SECRET="test-secret", META_VERIFY_TOKEN="verify-me",
                  IG_ACCOUNT_ID="BIZ", DASHBOARD_PASSWORD="pw", AUTO_SEND="true")

import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402

from app import main  # noqa: E402
from app.agent import Decision, Lead, SalesAgent, to_claude_messages  # noqa: E402
from app.config import load_business_profile  # noqa: E402
from app.store import Store  # noqa: E402


class FakeIG:
    def __init__(self):
        self.dms, self.private_replies, self.n = [], [], 0

    def send_dm(self, rid, text):
        self.n += 1
        self.dms.append((rid, text))
        return {"message_id": f"sent-{self.n}"}

    def private_reply_to_comment(self, cid, text):
        self.private_replies.append((cid, text))
        return {}


class FakeAgent:
    def __init__(self, decision):
        self.decision, self.calls = decision, []

    def decide(self, history):
        self.calls.append(history)
        return self.decision


@pytest.fixture
def env(tmp_path):
    S = main.Services
    S.store = Store(str(tmp_path / "t.db"))
    S.profile = load_business_profile(os.path.join(os.path.dirname(__file__), "..", "business_profile.json"))
    S.ig = FakeIG()
    S.agent = FakeAgent(Decision(reply="The kurti is ₹899 💖 Which size?", intent="purchase",
                                 needs_human=False, lead=Lead(interest="Cotton Kurti")))
    yield S, TestClient(main.app)
    S.store = S.agent = S.ig = S.profile = None


def post(client, payload, secret="test-secret"):
    body = json.dumps(payload).encode()
    sig = "sha256=" + hmac.new(secret.encode(), body, hashlib.sha256).hexdigest()
    return client.post("/webhook", content=body,
                       headers={"X-Hub-Signature-256": sig, "Content-Type": "application/json"})


def dm(text, mid="m1", sender="CUST", echo=False):
    msg = {"mid": mid, "text": text}
    if echo:
        msg["is_echo"] = True
        return {"object": "instagram", "entry": [{"messaging": [
            {"sender": {"id": "BIZ"}, "recipient": {"id": sender}, "message": msg}]}]}
    return {"object": "instagram", "entry": [{"messaging": [
        {"sender": {"id": sender}, "recipient": {"id": "BIZ"}, "message": msg}]}]}


def test_webhook_verification(env):
    _, c = env
    ok = c.get("/webhook", params={"hub.mode": "subscribe", "hub.verify_token": "verify-me", "hub.challenge": "42"})
    assert ok.status_code == 200 and ok.text == "42"
    assert c.get("/webhook", params={"hub.mode": "subscribe", "hub.verify_token": "nope", "hub.challenge": "42"}).status_code == 403


def test_rejects_bad_signature(env):
    _, c = env
    assert post(c, dm("hi"), secret="wrong").status_code == 401


def test_dm_gets_ai_reply_and_lead(env):
    S, c = env
    assert post(c, dm("price of kurti?")).status_code == 200
    assert S.ig.dms == [("CUST", "The kurti is ₹899 💖 Which size?")]
    conv = S.store.list_conversations()[0]
    assert conv["last_intent"] == "purchase" and conv["interest"] == "Cotton Kurti"


def test_duplicate_webhook_is_ignored(env):
    S, c = env
    post(c, dm("hi", mid="same"))
    post(c, dm("hi", mid="same"))
    assert len(S.ig.dms) == 1


def test_handoff_pauses_ai(env):
    S, c = env
    S.agent.decision = Decision(reply="", intent="complaint", needs_human=True,
                                handoff_reason="damaged item", lead=Lead())
    post(c, dm("my saree arrived torn!!"))
    assert S.ig.dms[-1][1] == S.profile["handoff_message"]
    assert S.store.get_conversation("CUST")["ai_paused"] == 1
    post(c, dm("hello??", mid="m2"))
    assert len(S.agent.calls) == 1  # AI stays quiet until the owner resumes it


def test_owner_reply_from_app_pauses_ai(env):
    S, c = env
    post(c, dm("hi"))
    post(c, dm("Hi, this is Priya from the shop!", mid="owner-1", echo=True))
    assert S.store.get_conversation("CUST")["ai_paused"] == 1
    # our own AI echo must NOT pause it
    S.store.set_paused("CUST", False)
    post(c, dm("The kurti is ₹899 💖 Which size?", mid="sent-1", echo=True))
    assert S.store.get_conversation("CUST")["ai_paused"] == 0


def test_comment_keyword_sends_private_reply(env):
    S, c = env
    payload = {"object": "instagram", "entry": [{"changes": [{"field": "comments", "value": {
        "id": "C1", "text": "price?", "from": {"id": "U9", "username": "meena"}, "media": {"id": "M1"}}}]}]}
    post(c, payload)
    assert S.ig.private_replies and S.ig.private_replies[0][0] == "C1"


def test_dashboard_requires_password(env):
    _, c = env
    assert c.get("/").status_code == 401
    assert c.get("/", auth=("owner", "pw")).status_code == 200


def test_history_mapping():
    msgs = to_claude_messages([
        {"role": "ai", "text": "welcome", "sent": 1},
        {"role": "customer", "text": "hi"},
        {"role": "ai", "text": "draft", "sent": 0},
        {"role": "human", "text": "hello from Priya", "sent": 1},
        {"role": "customer", "text": "price?"},
    ])
    assert [m["role"] for m in msgs] == ["user", "assistant", "user"]
    assert msgs[1]["content"].startswith("[Reply sent by a staff member]")


def _fake_claude(text, stop_reason="end_turn"):
    resp = SimpleNamespace(stop_reason=stop_reason, content=[SimpleNamespace(type="text", text=text)])
    calls = []
    create = lambda **kw: calls.append(kw) or resp  # noqa: E731
    return SimpleNamespace(beta=SimpleNamespace(messages=SimpleNamespace(create=create))), calls


def test_agent_parses_structured_output():
    out = {"reply": "Hi!", "intent": "question", "needs_human": False, "handoff_reason": "",
           "lead": {"name": "Meena", "phone": "", "email": "", "interest": ""}}
    client, calls = _fake_claude(json.dumps(out))
    d = SalesAgent({"business_name": "X"}, client=client).decide([{"role": "customer", "text": "hi"}])
    assert d.reply == "Hi!" and d.lead.name == "Meena"
    kw = calls[0]
    assert kw["model"] == "claude-opus-5-5" and kw["output_config"]["format"]["type"] == "json_schema"
    assert kw["fallbacks"] == "default"


def test_agent_refusal_hands_off():
    client, _ = _fake_claude("", stop_reason="refusal")
    d = SalesAgent({"business_name": "X"}, client=client).decide([{"role": "customer", "text": "hi"}])
    assert d.needs_human

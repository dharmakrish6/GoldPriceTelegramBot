"""Minimal Instagram Graph API client + webhook signature check."""
import hashlib
import hmac
import logging

import httpx

log = logging.getLogger(__name__)


def verify_signature(app_secret: str, body: bytes, header: str | None) -> bool:
    """Meta signs every webhook POST with X-Hub-Signature-256: sha256=<hmac>."""
    if not app_secret or not header or not header.startswith("sha256="):
        return False
    expected = hmac.new(app_secret.encode(), body, hashlib.sha256).hexdigest()
    return hmac.compare_digest(expected, header.removeprefix("sha256="))


class InstagramClient:
    def __init__(self, account_id: str, access_token: str, base_url: str):
        self.account_id = account_id
        self.base_url = base_url.rstrip("/")
        self._http = httpx.Client(timeout=15, headers={"Authorization": f"Bearer {access_token}"})

    def _post(self, path: str, payload: dict) -> dict:
        r = self._http.post(f"{self.base_url}/{path}", json=payload)
        if r.status_code >= 400:
            log.error("Instagram API error %s: %s", r.status_code, r.text)
        r.raise_for_status()
        return r.json()

    def send_dm(self, recipient_id: str, text: str) -> dict:
        """Reply in a DM thread (allowed within 24h of the customer's last message)."""
        return self._post(f"{self.account_id}/messages",
                          {"recipient": {"id": recipient_id}, "message": {"text": text}})

    def private_reply_to_comment(self, comment_id: str, text: str) -> dict:
        """Send a DM to someone who commented (one private reply per comment, within 7 days)."""
        return self._post(f"{self.account_id}/messages",
                          {"recipient": {"comment_id": comment_id}, "message": {"text": text}})

    def public_reply_to_comment(self, comment_id: str, text: str) -> dict:
        return self._post(f"{comment_id}/replies", {"message": text})

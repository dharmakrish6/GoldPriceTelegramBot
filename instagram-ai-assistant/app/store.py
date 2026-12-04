"""SQLite storage: conversations, messages, leads and human handoffs."""
import sqlite3
import time
from contextlib import contextmanager

SCHEMA = """
CREATE TABLE IF NOT EXISTS conversations (
    user_id     TEXT PRIMARY KEY,
    username    TEXT,
    ai_paused   INTEGER NOT NULL DEFAULT 0,
    status      TEXT NOT NULL DEFAULT 'open',      -- open | needs_human
    last_intent TEXT,
    updated_at  REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS messages (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id    TEXT NOT NULL,
    mid        TEXT UNIQUE,                       -- Instagram message id (dedupe)
    role       TEXT NOT NULL,                     -- customer | ai | human
    text       TEXT NOT NULL,
    sent       INTEGER NOT NULL DEFAULT 1,        -- 0 = AI draft not sent (AUTO_SEND=false)
    created_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS leads (
    user_id    TEXT PRIMARY KEY,
    name       TEXT, phone TEXT, email TEXT, interest TEXT,
    updated_at REAL NOT NULL
);
CREATE TABLE IF NOT EXISTS handoffs (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id    TEXT NOT NULL,
    reason     TEXT,
    resolved   INTEGER NOT NULL DEFAULT 0,
    created_at REAL NOT NULL
);
"""


class Store:
    def __init__(self, path: str):
        self.path = path
        with self._conn() as c:
            c.executescript(SCHEMA)

    @contextmanager
    def _conn(self):
        conn = sqlite3.connect(self.path)
        conn.row_factory = sqlite3.Row
        try:
            yield conn
            conn.commit()
        finally:
            conn.close()

    # --- conversations ---
    def upsert_conversation(self, user_id: str, username: str | None = None) -> None:
        with self._conn() as c:
            c.execute(
                "INSERT INTO conversations (user_id, username, updated_at) VALUES (?, ?, ?) "
                "ON CONFLICT(user_id) DO UPDATE SET updated_at=excluded.updated_at, "
                "username=COALESCE(excluded.username, conversations.username)",
                (user_id, username, time.time()),
            )

    def get_conversation(self, user_id: str) -> dict | None:
        with self._conn() as c:
            row = c.execute("SELECT * FROM conversations WHERE user_id=?", (user_id,)).fetchone()
            return dict(row) if row else None

    def set_paused(self, user_id: str, paused: bool) -> None:
        with self._conn() as c:
            c.execute(
                "UPDATE conversations SET ai_paused=?, status=?, updated_at=? WHERE user_id=?",
                (int(paused), "needs_human" if paused else "open", time.time(), user_id),
            )
            if not paused:
                c.execute("UPDATE handoffs SET resolved=1 WHERE user_id=?", (user_id,))

    def set_intent(self, user_id: str, intent: str) -> None:
        with self._conn() as c:
            c.execute("UPDATE conversations SET last_intent=? WHERE user_id=?", (intent, user_id))

    def list_conversations(self) -> list[dict]:
        with self._conn() as c:
            rows = c.execute(
                "SELECT c.*, l.name, l.phone, l.email, l.interest, "
                "(SELECT text FROM messages m WHERE m.user_id=c.user_id ORDER BY id DESC LIMIT 1) AS last_text "
                "FROM conversations c LEFT JOIN leads l ON l.user_id=c.user_id "
                "ORDER BY (c.status='needs_human') DESC, c.updated_at DESC"
            ).fetchall()
            return [dict(r) for r in rows]

    # --- messages ---
    def add_message(self, user_id: str, role: str, text: str, mid: str | None = None, sent: bool = True) -> bool:
        """Returns False if this Instagram message id was already stored (duplicate webhook)."""
        with self._conn() as c:
            try:
                c.execute(
                    "INSERT INTO messages (user_id, mid, role, text, sent, created_at) VALUES (?, ?, ?, ?, ?, ?)",
                    (user_id, mid, role, text, int(sent), time.time()),
                )
                return True
            except sqlite3.IntegrityError:
                return False

    def has_mid(self, mid: str) -> bool:
        with self._conn() as c:
            return c.execute("SELECT 1 FROM messages WHERE mid=?", (mid,)).fetchone() is not None

    def recent_messages(self, user_id: str, limit: int) -> list[dict]:
        with self._conn() as c:
            rows = c.execute(
                "SELECT role, text, sent FROM messages WHERE user_id=? ORDER BY id DESC LIMIT ?",
                (user_id, limit),
            ).fetchall()
            return [dict(r) for r in reversed(rows)]

    # --- leads & handoffs ---
    def save_lead(self, user_id: str, lead: dict) -> None:
        if not any(lead.values()):
            return
        with self._conn() as c:
            c.execute(
                "INSERT INTO leads (user_id, name, phone, email, interest, updated_at) VALUES (?, ?, ?, ?, ?, ?) "
                "ON CONFLICT(user_id) DO UPDATE SET "
                "name=COALESCE(NULLIF(excluded.name,''), leads.name), "
                "phone=COALESCE(NULLIF(excluded.phone,''), leads.phone), "
                "email=COALESCE(NULLIF(excluded.email,''), leads.email), "
                "interest=COALESCE(NULLIF(excluded.interest,''), leads.interest), "
                "updated_at=excluded.updated_at",
                (user_id, lead.get("name"), lead.get("phone"), lead.get("email"), lead.get("interest"), time.time()),
            )

    def add_handoff(self, user_id: str, reason: str) -> None:
        with self._conn() as c:
            c.execute(
                "INSERT INTO handoffs (user_id, reason, created_at) VALUES (?, ?, ?)",
                (user_id, reason, time.time()),
            )

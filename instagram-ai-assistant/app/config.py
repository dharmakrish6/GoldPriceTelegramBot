import json
import os
from dataclasses import dataclass
from functools import lru_cache

from dotenv import load_dotenv

load_dotenv()


@dataclass(frozen=True)
class Settings:
    anthropic_model: str = os.getenv("CLAUDE_MODEL", "claude-opus-5-5")
    claude_effort: str = os.getenv("CLAUDE_EFFORT", "low")
    ig_account_id: str = os.getenv("IG_ACCOUNT_ID", "")
    ig_access_token: str = os.getenv("IG_ACCESS_TOKEN", "")
    meta_app_secret: str = os.getenv("META_APP_SECRET", "")
    meta_verify_token: str = os.getenv("META_VERIFY_TOKEN", "")
    graph_api_base: str = os.getenv("GRAPH_API_BASE", "https://graph.instagram.com/v23.0")
    business_profile_path: str = os.getenv("BUSINESS_PROFILE_PATH", "business_profile.json")
    database_path: str = os.getenv("DATABASE_PATH", "assistant.db")
    dashboard_password: str = os.getenv("DASHBOARD_PASSWORD", "")
    auto_send: bool = os.getenv("AUTO_SEND", "true").lower() == "true"
    history_limit: int = int(os.getenv("HISTORY_LIMIT", "20"))


@lru_cache
def get_settings() -> Settings:
    return Settings()


def load_business_profile(path: str | None = None) -> dict:
    with open(path or get_settings().business_profile_path, encoding="utf-8") as f:
        return json.load(f)

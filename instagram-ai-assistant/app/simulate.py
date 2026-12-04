"""Chat with the assistant in your terminal, no Instagram needed.

    python -m app.simulate
"""
from .agent import SalesAgent
from .config import get_settings, load_business_profile


def main() -> None:
    s = get_settings()
    agent = SalesAgent(load_business_profile(), s.anthropic_model, s.claude_effort)
    history: list[dict] = []
    print("Type as a customer (Ctrl+C to quit)\n")
    while True:
        history.append({"role": "customer", "text": input("customer> ")})
        d = agent.decide(history)
        print(f"  [intent={d.intent} needs_human={d.needs_human} {d.handoff_reason}]")
        if any(d.lead.model_dump().values()):
            print(f"  [lead={d.lead.model_dump()}]")
        print(f"assistant> {d.reply}\n")
        if d.reply:
            history.append({"role": "ai", "text": d.reply})


if __name__ == "__main__":
    main()

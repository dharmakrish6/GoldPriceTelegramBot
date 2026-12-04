# Instagram AI Sales Assistant (MVP)

An AI assistant that answers Instagram DMs for a small business: it answers questions about products and prices, picks up leads, sends order links, and hands the conversation to a person when needed.

## What it does

| Feature | How |
|---|---|
| **AI DM replies** | Each incoming DM plus the recent history goes to Claude with your `business_profile.json`. Claude returns a structured decision: reply, intent, lead details, and whether a human is needed. |
| **Lead capture** | Name, phone, email and interest are saved when the customer shares them. |
| **Human handoff** | Complaints, refunds, order status, unknown answers or "talk to a person" pause the AI for that customer. The customer gets a polite holding message. |
| **Owner takeover** | If you reply yourself in the Instagram app, the AI pauses for that conversation automatically. |
| **Comment to DM** | Someone comments `PRICE` (or another keyword you set) on a post and automatically gets a DM. |
| **Dashboard** | `/` lists every conversation, with the ones needing a human at the top, plus leads and pause/resume buttons. |
| **Safe test mode** | With `AUTO_SEND=false`, replies are saved as drafts and never sent. |

```
Instagram ──webhook──▶ FastAPI /webhook ──▶ SQLite (history, leads, handoffs)
                             │
                             ├─▶ Claude (business profile + chat history → JSON decision)
                             │
                             └─▶ Instagram Graph API (send DM / private reply)
```

## Try the AI without Instagram

```bash
cd instagram-ai-assistant
pip install -r requirements.txt
cp .env.example .env            # put your ANTHROPIC_API_KEY in it
python -m app.simulate          # chat as a customer in the terminal
```

Edit `business_profile.json` with your real products, FAQs, links and rules. That file is all the AI knows about your business.

## Connect a real Instagram account

1. The Instagram account must be a **Business or Creator** account.
2. At [developers.facebook.com](https://developers.facebook.com), create an app and add the **Instagram** product ("Instagram API with Instagram Login").
3. Generate an access token for your account, then copy the token and the Instagram account ID into `.env`. Copy the app secret into `META_APP_SECRET`.
4. Run the server on a public HTTPS URL. For local testing, ngrok works:
   ```bash
   uvicorn app.main:app --port 8000
   ```
   ```bash
   ngrok http 8000
   ```
5. In the app's webhook settings, set the callback URL to `https://<your-url>/webhook` and the verify token to `META_VERIFY_TOKEN`. Subscribe to **messages** and **comments**.
6. Start with `AUTO_SEND=false`, DM the account from another account, and check the drafts in the dashboard. Switch to `true` when you're happy with the replies.
7. To serve customers other than your own test users, the app must pass **Meta App Review** for the messaging and comments permissions.

## Instagram rules this app follows

- It replies only to people who messaged first, and only within Meta's 24-hour messaging window. It never sends cold DMs.
- It sends at most one private reply per comment.
- It never follows, likes or unfollows automatically, because that breaks Instagram's terms.

## Tests

```bash
python -m pytest -q
```

The tests use fake Claude and Instagram clients, so they need no keys.

## Next steps toward a paid SaaS

1. **Multi-tenant:** add an `accounts` table, use "Login with Instagram" (OAuth) so customers connect their own accounts, and store one token and business profile per account.
2. **Web onboarding:** a form to build the business profile, or import a product catalogue from a website or Shopify.
3. **Billing:** Stripe or Razorpay plans that cap AI replies per month.
4. **Analytics:** leads per week, conversion clicks, response time, and the most-asked questions (to show the value it delivers).
5. **Queue + Postgres:** replace FastAPI background tasks and SQLite with a job queue (RQ or Celery) and Postgres once there are many accounts.

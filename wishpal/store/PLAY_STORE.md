# Publishing WishPal on Google Play

Everything needed for the Play Console, in the order the Console asks for it. Copy and paste the text blocks.

- Package name: `com.techieqa.wishpal`
- Version: `1.0.0` (version code `1`). Raise the number after `+` in `pubspec.yaml` for every upload.

---

## 1. Store listing (Grow → Store presence → Main store listing)

**App name** (30 max)
```
WishPal: Birthday Reminder
```

**Short description** (80 max)
```
Never miss a birthday. Get reminders and send heartfelt wishes in two taps.
```

**Full description** (4000 max)
```
Never forget a birthday or anniversary again. WishPal reminds you on the day and helps you send a warm, personal wish in seconds.

🎂 IMPORT IN ONE TAP
• Import birthdays and events from your phone's calendars, including the Google "Birthdays" calendar
• Import birthdays, anniversaries and phone numbers from your contacts
• Import .ics calendar files and .vcf contact files
• Or add people yourself; the birth year is optional

🔔 TIMELY REMINDERS
• A notification on the day, at the time you choose
• An optional early reminder 1, 2, 3 or 7 days before, so there's time to plan a gift
• Grouped reminders when several people celebrate on the same day

💬 SEND WISHES IN TWO TAPS
• Open WhatsApp with your message already written: just tap send
• Share through any other messaging app, or copy the text
• 30+ ready-made messages in English, Hindi, Tamil and Hinglish
• Choose a warm, fun or formal tone, shuffle for new ideas, or write your own templates
• Messages fill in the name and age automatically: "Happy 30th Birthday, Asha!"

🎉 MORE THAN A REMINDER
• "Wish everyone": go through all of today's birthdays one after another
• Festival greetings: send personalised Diwali, Pongal, New Year, Eid, Christmas and other wishes to many people, one by one
• Milestone highlights: turning 18, 30 or 50, silver and golden anniversaries
• Gift ideas and notes for each person
• Month calendar view, countdowns and zodiac signs
• Wish history and insights: see how many birthdays you remembered this year
• Backup and restore, dark mode

🔒 PRIVATE BY DESIGN
• Everything stays on your phone: no account, no servers, no ads, no tracking
• You choose exactly what to import

WishPal is an independent app and is not affiliated with, endorsed by or sponsored by WhatsApp or Meta. WhatsApp is a trademark of WhatsApp LLC.
```

**Graphics** (files are in `store/graphics/`)
| Item | File | Requirement |
| --- | --- | --- |
| App icon | `icon-512.png` | 512 × 512 PNG |
| Feature graphic | `feature-graphic.png` | 1024 × 500, no transparency |
| Phone screenshots | `screenshot-*.png` | 2 to 8 images, 1080 × 2160 |

**Category:** Lifestyle (Productivity also fits)
**Tags:** Birthday, Reminders, Calendar
**Contact email:** your support email (required, shown publicly)
**Privacy policy URL:** see section 3

---

## 2. App content (Policy → App content)

| Question | Answer |
| --- | --- |
| Privacy policy | URL from section 3 |
| App access | All functionality is available without special access (no login) |
| Ads | No, the app does not contain ads |
| Content rating | Category **Utility, Productivity, Communication, or Other**. Answer **No** to every content question (violence, sexuality, language, controlled substances, gambling). Users interacting: **No** (WishPal only opens other apps; it has no chat or user content of its own). Purchases: **No**. Expected rating: **Everyone / 3+** |
| Target audience | **13–15, 16–17, 18 and over**. Don't select ages under 13: that brings in the Families policy |
| Appeal to children | No |
| News app | No |
| COVID-19 app | No |
| Government app | No |
| Financial features | None |
| Health app | No |
| Data safety | see below |

### Data safety form

WishPal processes data **only on the device** and never transmits it, so under Google's definitions it does not "collect" or "share" any user data.

| Question | Answer |
| --- | --- |
| Does your app collect or share any of the required user data types? | **No** |
| (If asked) Is all user data encrypted in transit? | Not applicable: no data leaves the device |
| (If asked) Do you provide a way for users to request deletion? | Users delete data in the app (More → Delete all data) or by uninstalling |

Contacts and calendar access are not "restricted" permissions (unlike SMS and Call Log), so **no Permissions Declaration form** is needed. The app shows its own disclosure before the system prompt, as Play's User Data policy requires.

---

## 3. Privacy policy URL

The policy is `wishpal/PRIVACY_POLICY.md`; the app shows the same text under More → Privacy policy. Play needs a public web address. After this branch is merged into `main`, use:

```
https://github.com/dharmakrish6/GoldPriceTelegramBot/blob/main/wishpal/PRIVACY_POLICY.md
```

For a cleaner address, enable GitHub Pages (repo Settings → Pages) or paste the text into any web page you control.

---

## 4. Release

1. **Setup → App signing:** keep **Play App Signing** on (default). Google holds the app signing key; you sign uploads with your **upload key** (`wishpal-upload-keystore.jks`).
2. **Testing → Internal testing → Create new release.** Upload `app-release.aab`, paste the release notes below and roll out. Add yourself as a tester and install from the opt-in link to check it on a real phone.
3. **New personal developer account?** Google requires a **closed test with at least 12 testers for 14 days in a row** before you can apply for production. Create the closed track, invite 12+ people (a Google Group works), and keep them opted in for 14 days.
4. **Production → Create new release** with the same bundle, then **Send for review**. First reviews usually take a few days.

**Release notes (en-US)**
```
First release of WishPal 🎉
• Import birthdays from your calendar, contacts or files
• Reminders on the day and in advance
• Send personal wishes on WhatsApp in two taps
• Messages in English, Hindi, Tamil and Hinglish
• Festival greetings, milestones, gift notes and insights
```

---

## 5. Building the next version

1. Raise `version:` in `pubspec.yaml` (for example `1.0.1+2`); the number after `+` must always go up.
2. Put `key.properties` in `wishpal/android/` (it is git-ignored):
   ```
   storeFile=/absolute/path/to/wishpal-upload-keystore.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```
3. Build: `flutter build appbundle --release` → `build/app/outputs/bundle/release/app-release.aab`

Or build on GitHub: add these repository secrets (Settings → Secrets and variables → Actions) and the **WishPal app** workflow will produce a signed `.aab`:

| Secret | Value |
| --- | --- |
| `WISHPAL_KEYSTORE_BASE64` | output of `base64 -w0 wishpal-upload-keystore.jks` |
| `WISHPAL_KEYSTORE_PASSWORD` | keystore password |
| `WISHPAL_KEY_PASSWORD` | key password (same as the keystore password) |

⚠️ Keep the keystore and its password backed up somewhere safe (a password manager plus an offline copy) and never commit them. If the upload key is lost, you can ask Google to reset it through Play Console support, but it takes time.

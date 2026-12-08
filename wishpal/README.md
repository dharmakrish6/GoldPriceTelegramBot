# 🎉 WishPal: never miss a birthday

A Flutter app (Android & iOS) that collects the birthdays, anniversaries and other dates of the people you care about, reminds you on the day, and lets you send a personalised wish on **WhatsApp** in two taps.

## Features

### Core
- **Import from your phone calendar.** Google, Samsung, iCloud and Outlook calendars, including Google's "Birthdays" calendar. You choose the calendars; birthdays and anniversaries are detected from titles like "Asha's Birthday 🎂" or "Birthday of Ravi" and linked to a person automatically.
- **Import from phone contacts.** Pulls birthdays, anniversaries and mobile numbers saved in your contacts.
- **Import files.** `.ics` (Google Calendar export, Outlook, Apple) and `.vcf` (contact exports).
- **Add people manually** with WhatsApp number, relation, birthday and anniversary (the year is optional), plus any other occasion: graduation, work anniversary, exam day, one-time or yearly.
- **Notifications on the day** at a time you choose, and an optional early reminder (1, 2, 3 or 7 days before). Tapping a notification opens the wish screen for that person.
- **Send on WhatsApp.** Opens the chat with the message already typed. With no saved number, **Pick chat / group** lets you choose any chat or group. Share and Copy work for other apps.

### Extras
- **Smart message suggestions.** 30+ templates in **English, हिन्दी, தமிழ் and Hinglish**, each tagged *warm*, *fun* or *formal*. They fill in the first name, age ("Happy **30th** Birthday") and years married. Shuffle for a new suggestion, edit freely, and add your own templates.
- **"Wish everyone" queue.** When several people have an occasion on the same day, step through them: send, come back, the next one is ready.
- **Festival greetings.** Pick Diwali, Pongal, New Year, Eid, Christmas, Onam, Holi and more, select people (filter by Family, Friends, Colleagues…), and send a personalised message to each one in a queue.
- **Milestones.** Highlights turning 18, 21, 30, 50 and other big birthdays, and Silver, Golden and other anniversary milestones.
- **Zodiac sign** and **countdowns** for every birthday.
- **Gift ideas & notes** for each person, shown when you're about to wish them.
- **Wish history.** Marks occasions as *Wished ✓* and keeps a log per person.
- **Insights.** Your wish rate this year, birthdays per month (busiest month), upcoming milestones, and people missing a number or birthday.
- **Month calendar view** with coloured dots for birthdays, anniversaries and other events.
- **Favourites**, search and relation filters.
- **Backup & restore** to a JSON file (save it to Drive, email or WhatsApp).
- **Dark mode**, and **privacy first**: all data stays on the phone and messages go through your own WhatsApp.

## Getting started

Requires the Flutter SDK (3.50+).

```bash
cd wishpal
flutter pub get
flutter run            # on a connected phone or emulator
```

Build an installable Android APK:

```bash
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

For iOS, open `ios/Runner.xcworkspace` in Xcode, set your signing team, and run.

### Tests

```bash
flutter analyze
flutter test
```

## Publishing to Google Play

Store listing text, Data safety and content-rating answers, graphics and the release checklist are in [`store/PLAY_STORE.md`](store/PLAY_STORE.md). The privacy policy is [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md).

## How it works

| Piece | Where |
| --- | --- |
| Date maths (next occurrence, leap-day birthdays, ages, milestones, zodiac) | `lib/core/dates.dart` |
| `.ics` / `.vcf` parsing, birthday detection & name extraction | `lib/core/parsers.dart` |
| Templates, festivals, phone normalisation, `wa.me` links | `lib/core/messages.dart` |
| Data store (shared preferences, JSON) | `lib/data/store.dart` |
| Notification scheduling | `lib/services/notifications.dart` |
| Phone calendar / contacts / file importers | `lib/services/importers.dart` |
| Screens | `lib/screens/` |

**Notifications.** The app schedules one notification per day that has occasions (grouped), plus the early reminder. It reschedules whenever data changes or the app opens. This stays under iOS's 64-pending-notification limit and survives reboots on Android.

**WhatsApp.** WhatsApp has no public API for sending from your personal account, so WishPal opens `https://wa.me/<number>?text=<message>`. WhatsApp opens with the message ready and you tap send. Numbers saved without a `+` get your default country code (Settings → *Default country code*, `+91` out of the box).

## Ideas for later
- Home-screen widget showing today's birthdays
- Schedule WhatsApp Business API messages (needs a business account)
- AI-written personal wishes
- Sync across devices

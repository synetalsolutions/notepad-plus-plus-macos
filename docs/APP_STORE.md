# App Store submission status

App name on the App Store: **Notepad Plus Plus**

| Field | Value |
|---|---|
| App Store Connect app ID | `6850958729` |
| Bundle ID | `com.synetal.notepadplusplus` |
| SKU | `NotePad` |
| Team | `N26U5YVW9L` (Synetal Solutions Private Limited) |
| Version | `8.9.0` |
| Category | Developer Tools (primary), Utilities (secondary) |
| Age rating | 4+ |
| Price | Free (USA base territory) |
| Build | `8.9.0 (8.9.0)` — VALID, attached to version 8.9.0 |
| App icon | 1024x1024 extracted from the build (`AppIcon.icns` from Mac Editor Icons) |
| Screenshots | 1x 2560x1600 (`docs/appstore-screenshot-2560x1600.png`) |
| Privacy policy | https://github.com/synetalsolutions/notepad-plus-plus-macos/blob/main/PRIVACY.md |
| Support URL | https://github.com/synetalsolutions/notepad-plus-plus-macos/issues |
| Marketing URL | https://github.com/synetalsolutions/notepad-plus-plus-macos |

## Completed via App Store Connect API

- App name updated to **Notepad Plus Plus**, subtitle, description, keywords, promotional text,
  support/marketing URLs, privacy policy URL + text
- Primary category `DEVELOPER_TOOLS`, secondary category `UTILITIES`
- Age rating declaration completed (4+)
- Free price schedule created
- App Review detail created (contact: Synetal Support, info@synetalsolutions.com; no demo
  account required)
- `contentRightsDeclaration` = `USES_THIRD_PARTY_CONTENT`
- Screenshot uploaded and processed
- Build `NotepadPlusPlus-8.9.0-macos-arm64-appstore.pkg` uploaded, processed VALID and attached
  to version 8.9.0
- Review submission created (ready for review) — item pending App Privacy publication

## Remaining manual step (App Store Connect web UI only)

Apple's **App Privacy** data-usage answers can only be modified through the App Store Connect
website (private web-session API — not available to API keys):

1. Open https://appstoreconnect.apple.com/apps/6850958729/appstore/app-privacy
2. Click **Get Started** (or **Edit**) under App Privacy
3. Answer **"No, we do not collect data"** (the app is fully offline, no analytics/accounts)
4. Click **Publish**

After that, the pending review submission can be submitted (via API or the web UI).

## Pre-submission notes

- Notepad++ is GPLv3; App Store distribution terms may conflict with GPLv3 — review before
  submitting.
- "Notepad++" is the upstream project's mark; the store listing uses the distinct name
  **Notepad Plus Plus**.

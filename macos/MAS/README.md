# Mac App Store build

This directory contains the sandboxed **Mac App Store** variant of Notepad++ for macOS.

- `Info.plist` — bundle id `com.synetal.notepadplusplus`, display name `Notepad++`,
  version `8.9.0`, `ITSAppUsesNonExemptEncryption = false`, document types and icons.
- `Notepad++.entitlements` — App Sandbox, user-selected file access, security-scoped
  bookmarks, printing, and the application-identifier/team-identifier/keychain groups from
  the `MAC_APP_STORE` provisioning profile.

## Build

Requirements:

- `Apple Distribution: Synetal Solutions Private Limited (N26U5YVW9L)` in the login keychain
- `3rd Party Mac Developer Installer: Synetal Solutions Private Limited (N26U5YVW9L)` in a
  keychain (type `MAC_INSTALLER_DISTRIBUTION`)
- An active `MAC_APP_STORE` provisioning profile for `com.synetal.notepadplusplus`

```bash
MAS_PROFILE=/path/to/NotepadPlusPlus.provisionprofile \
MAS_INSTALLER_IDENTITY="3rd Party Mac Developer Installer: Synetal Solutions Private Limited (N26U5YVW9L)" \
./macos/build_mas.sh
```

Output:

- `macos/build/Notepad++.app` (sandboxed, signed with Apple Distribution, profile embedded)
- `macos/build/Notepad++-8.9.0-macos-arm64-appstore.pkg` (signed installer package for upload)

The build runs the Swift compiler with `-D MAS_BUILD`. In this mode the app:

- only loads plugins bundled in `Contents/PlugIns` (no external `.dylib` plugins)
- disables **Run…** and **Open Containing Folder > Terminal** (sandbox restrictions)
- skips command-line/session file auto-open (sandbox only allows files opened through
  LaunchServices/Open panels)

> **Keychain tip:** if `productbuild` asks for keychain access, create a dedicated keychain
> for the installer identity and put it first in the search list, or grant access with
> `security set-key-partition-list`.

## Upload to App Store Connect

An app record must exist in App Store Connect first. App records are created in the App Store
Connect web UI; the App Store Connect API key used in this repo cannot create app records or
Developer ID certificates (those require specific roles).

```bash
xcrun altool --validate-app -f macos/build/Notepad++-8.9.0-macos-arm64-appstore.pkg \
  -t macos --api-key ZA55MVQUY6 --api-issuer "$(cat ~/.appstoreconnect/issuer.txt)"

xcrun altool --upload-app -f macos/build/Notepad++-8.9.0-macos-arm64-appstore.pkg \
  -t macos --api-key ZA55MVQUY6 --api-issuer "$(cat ~/.appstoreconnect/issuer.txt)"
```

Then in App Store Connect, attach the processed build to version `8.9.0`, add metadata,
screenshots, privacy policy and App Review contact details, and submit for review.

## Account resources created for this build

| Resource | Value |
|---|---|
| Bundle ID | `com.synetal.notepadplusplus` (`M5ZQPH8WKC`, team `N26U5YVW9L`) |
| Provisioning profile | `Notepad++ macOS App Store` (`755QD9DZ44`, `MAC_APP_STORE`, ACTIVE) |
| Distribution certificate | `Apple Distribution: Synetal Solutions Private Limited (N26U5YVW9L)` |
| Installer certificate | `Mac Installer Distribution: Synetal Solutions Private Limited` (ID `AN7SD434CA`) |

## Important notes before submitting to App Store

- **GPLv3 + App Store**: Notepad++ is GPLv3. Apple's Mac App Store terms/DRM have historically
  conflicted with GPLv3 distribution; apps can be rejected for this. Review the license
  implications before submitting.
- **Name / trademark**: "Notepad++" is the upstream project's name and mark. Publishing a
  modified build under that name may be rejected under App Review Guideline 4.1 (Copycats) or
  raise trademark concerns unless you have permission or rebrand the app.
- **Developer ID / notarization** is a separate certificate (Account Holder only) and is needed
  to remove the macOS "unidentified developer"/"damaged" warnings for direct (non-App Store)
  downloads.

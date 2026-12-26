# TestFlight setup (manual, one time)

TestFlight is the only way to run NEON TOWER on a device: the development Mac
has no Xcode (docs/PROJECT_AUDIT.md). Every step below is done by you in
Apple's / Codemagic's web consoles (all completed 2026-12-06, see Progress).

Decisions (2026-12-06): dedicated App Store Connect API key for NEON TOWER;
separate distribution certificate and provisioning profile (nothing shared
with Muslim Prayer).

## Progress

| Step | Status |
|---|---|
| 1. Bundle ID `com.allcomp.neontower` (In-App Purchase) | ✅ Done 2026-12-06 |
| 2. App record — store name **Neon Tower Stack** ("NEON TOWER" was already taken), English (U.S.), SKU `neon-tower-ios`, Apple ID 6843640434 | ✅ Done 2026-12-06 |
| Codemagic app `neon-tower` (Flutter, reads `codemagic.yaml`); group `neon_tower_firebase` created with `FIREBASE_PLACEHOLDER=none` | ✅ Done 2026-12-06 |
| 3–5. API key, certificate key, Codemagic secrets | ✅ Done 2026-12-06 |
| 6. First build: 0.1.0 (3) installed and launching on iPhone via TestFlight | ✅ Done 2026-12-06 |

The home-screen name on the iPhone stays **NEON TOWER** (`CFBundleDisplayName`);
only the App Store name differs.

## Lessons from the first builds (Xcode 27.2 on Codemagic)

- Every pod must target iOS 15.0 (Podfile `post_install`), otherwise the
  archive fails with "supported deployment target versions is 15.0 to …".
- Apps built with the iOS 27 SDK must use the UIScene lifecycle
  (`UIApplicationSceneManifest` + `FlutterSceneDelegate`), otherwise they
  open to nothing. Both are guarded by `test/platform/ios_project_test.dart`.

## 1. Register the bundle ID — developer.apple.com

Certificates, Identifiers & Profiles → Identifiers → **+** → App IDs → App:

- Description: `NEON TOWER`
- Bundle ID (explicit): `com.allcomp.neontower`
- Capabilities: **In-App Purchase** (enabled by default for App IDs; check it).

## 2. Create the app — appstoreconnect.apple.com

Apps → **+** → New App: platform iOS, name `NEON TOWER` (or the store name you
choose, if available), primary language, bundle ID `com.allcomp.neontower`,
SKU e.g. `neon-tower-ios`.

## 3. Dedicated App Store Connect API key

Users and Access → Integrations → App Store Connect API → Team Keys → **+**:

- Name: `Codemagic NEON TOWER`, access: **App Manager**.
- Download the `.p8` once (it cannot be downloaded again). Never commit it.
- Note the **Key ID** and the **Issuer ID**.

## 4. Certificate private key for a separate distribution certificate

On the Mac (outside any repository):

```bash
ssh-keygen -t rsa -b 2048 -m PEM -f ~/neon_tower_cert_key -q -N ""
```

Codemagic uses this key to create a **new** Apple Distribution certificate
for NEON TOWER on the first build (`fetch-signing-files --create`). Apple
limits the number of distribution certificates per account; if the limit is
reached, Codemagic fails with a clear error — then revoke an unused one or ask
me to adapt the flow. Keep `~/neon_tower_cert_key` safe (backup in a password
manager).

## 5. Codemagic

1. Add the GitHub repository `neon-tower` as a new Codemagic application
   (configuration from `codemagic.yaml`).
2. App settings → Environment variables → group **`neon_tower_app_store`**
   (all marked Secret):

   | Variable | Value |
   |---|---|
   | `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID |
   | `APP_STORE_CONNECT_KEY_IDENTIFIER` | Key ID |
   | `APP_STORE_CONNECT_PRIVATE_KEY` | full content of the `.p8` file |
   | `CERTIFICATE_PRIVATE_KEY` | full content of `~/neon_tower_cert_key` |

3. Group **`neon_tower_firebase`**: create it now (Codemagic fails if a
   referenced group does not exist); its variables
   (`FIREBASE_IOS_DEV_PLIST_B64`, `FIREBASE_IOS_PROD_PLIST_B64`) come in
   Phase 3. If Codemagic refuses an empty group, add a placeholder variable
   `FIREBASE_PLACEHOLDER=none`.

## 6. First build

Codemagic → Start new build → workflow **iOS → TestFlight** (or push a tag
`v0.1.0`). The build uploads to App Store Connect; after processing
(≈ 10–30 min) add yourself as an **internal tester** (TestFlight → Internal
Testing) and install via the TestFlight app on the iPhone.

The first upload may require answering export compliance: the app declares
`ITSAppUsesNonExemptEncryption = NO` in Info.plist.

## GitHub builds (one time)

| Step | Status |
|---|---|
| `gh` installed, signed in with `gh auth login` | ☐ |
| Four signing values sent to the GitHub secrets | ☐ |
| Development Firebase file sent (`FIREBASE_IOS_DEV_PLIST_B64`) | ☐ |
| First GitHub build opened on the iPhone | ☐ |

```bash
python3 ~/.claude/skills/new-mobile-app/scripts/accounts.py github --app neon-tower
```

Use the certificate key of step 4, so that GitHub reuses the same Apple
certificate. Another key makes a second one, and Apple limits their number.
Then `/build-mobile-app` in Claude Code, or GitHub → Actions → **iOS →
TestFlight** → Run workflow.

## Later (Phase 3: economy & In-App Purchases)

- Paid Applications Agreement, banking and tax (required before IAP testing).
- In-App Purchase key for the App Store Server API (Phase 3).
- Sandbox tester accounts.

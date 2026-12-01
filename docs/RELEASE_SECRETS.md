# Release secrets and variables

Two manual workflows (Actions tab, "Run workflow"). Neither runs on push.
- `.github/workflows/android-release.yml`: signed release AAB, uploaded as a build artifact. Ali uploads it to Play Console by hand.
- `.github/workflows/ios-testflight.yml`: Godot export, signed IPA, optional upload to App Store Connect (TestFlight).

NOTHING HERE HAS BEEN RUN. They passed a YAML check and `actionlint` only. Expect to fix small things on the first real run.
Add every value yourself in GitHub: Settings > Secrets and variables > Actions. Never paste them in chat.

## Variables (Settings > Secrets and variables > Actions > Variables)
| Name | What | Used by |
|---|---|---|
| `PACKAGE_ID` | Set this to `com.littleline.game` (Ali's choice; singular "littleline"). Used as Android package name and iOS bundle id. Permanent once published. | both |
| `APPLE_TEAM_ID` | 10-character Team ID (developer.apple.com > Membership). | iOS |

Both workflows stop with a clear message if `PACKAGE_ID` is empty. `export_presets.cfg` already holds `com.littleline.game` for both Android and iOS; the workflows overwrite it from `PACKAGE_ID`, so the variable must match (set it to `com.littleline.game`).

## Android secrets
| Name | How to create |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Make an upload keystore: `keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000`. Then `base64 -w0 upload.keystore` (macOS: `base64 -i upload.keystore`) and paste the output. Keep the original file safe offline. |
| `ANDROID_KEY_ALIAS` | The alias you used (`upload` above). |
| `ANDROID_KEYSTORE_PASSWORD` | The keystore password. The workflow assumes the key password is the same (Godot uses one password variable). |

Use Play App Signing: in Play Console, enrol the app, and this keystore is only the upload key. Google keeps the real signing key.
Each upload needs a higher `version_code` than the last.

## iOS secrets
| Name | How to create |
|---|---|
| `IOS_DIST_CERT_P12_BASE64` | In Apple Developer > Certificates, create an "Apple Distribution" certificate from a CSR (Keychain Access > Certificate Assistant). Install it, export cert plus private key as `.p12` with a password, then `base64 -i cert.p12`. |
| `IOS_DIST_CERT_PASSWORD` | The `.p12` password. |
| `IOS_PROVISIONING_PROFILE_BASE64` | Register the App ID (same as `PACKAGE_ID`), create an "App Store" distribution provisioning profile for it using that certificate, download it, then `base64 -i profile.mobileprovision`. |
| `APPSTORE_API_KEY_ID` | App Store Connect > Users and Access > Integrations > App Store Connect API: create a key (App Manager role). The Key ID. |
| `APPSTORE_API_ISSUER_ID` | Issuer ID shown on the same page. |
| `APPSTORE_API_PRIVATE_KEY` | Full text of the downloaded `AuthKey_XXXX.p8` file (download works once). |

Also create the app record in App Store Connect with the same bundle id before the first upload.

## Pre-flight checklist
1. Set the `PACKAGE_ID` variable to `com.littleline.game` (decided). It cannot change after publishing.
2. Android: Play developer account, app created, Play App Signing on, keystore secrets set.
3. iOS: Apple Developer Program membership, App ID, certificate, App Store profile, App Store Connect app record, API key secrets set, `APPLE_TEAM_ID` set.
4. Store listing items (privacy policy URL, data-safety / privacy answers, age rating, screenshots from `tools/shoot_store.sh`, sizes unverified) are done by hand in the consoles.
5. Run Android first with version_code 1, download the AAB artifact, test the AAB path in Play internal testing.
6. Run iOS with `upload` unticked first to check the build and signing, then run again with it ticked.
7. Test on a real phone. Nothing in this game has been tested on a real device yet.
8. Godot's MIT licence asks that its copyright notice ships with the game. Add Godot's licence text to an in-game credits/about screen before release (https://godotengine.org/license/).

## Not covered
No Play Console upload automation (Ali uploads the AAB). No monetization, no store publishing, no achievements or leaderboards.
Action versions are pinned to major tags (`checkout@v4`, `setup-godot@v2`, etc.), not commit SHAs.

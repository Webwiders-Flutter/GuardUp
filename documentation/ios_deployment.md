# iOS deployment (CI/CD)

How the iOS app is built, signed and uploaded to TestFlight. Everything runs on GitHub's macOS runners; nobody builds on their own machine.

Workflow: [deploy-ios-appstore.yml](../.github/workflows/deploy-ios-appstore.yml)

## How a release works

1. Push to `release/ios` (`release/ios/**` and `appstore_deployment` also work), or run the workflow by hand from the **Actions** tab.
2. **Build & Sign IPA** creates `.env` from a secret, runs code generation, installs the certificate and profile, and builds the `prod` flavor.
3. **Upload to App Store Connect** sends the IPA to TestFlight.
4. Submit the build for App Store review by hand in App Store Connect.

The build number is the GitHub run number. The version comes from `version:` in `guardup/pubspec.yaml`.

## Apple account values

| Item | Value |
|---|---|
| Bundle ID | `com.guardup.security` |
| Team | WireFas Inc (`RRM53TWCCZ`) |
| Certificate | Apple Distribution: WireFas Inc (expires 25 Dec 2027) |

The certificate, profile and upload login must all belong to this team. Earlier builds used `com.webwiders.guardup` under team `AQTCP9Z9S7`; signing files from that setup do not work.

## GitHub secrets

GitHub → **Settings → Secrets and variables → Actions**.

### Always required

| Secret | Value |
|---|---|
| `P12_CERTIFICATE_BASE64` | The distribution certificate with its private key: `base64 -i cert.p12 \| pbcopy` |
| `P12_PASSWORD` | Password chosen when exporting the `.p12` |
| `PROVISIONING_PROFILE_BASE64` | The App Store profile: `base64 -i profile.mobileprovision \| pbcopy` |
| `ENV_FILE` | Full contents of `guardup/.env` (`DOT_ENV` is read if this is not set) |

`ENV_FILE` must contain `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY`, `FIREBASE_VAPID_KEY`, `GOOGLE_PLACES_API_KEY` and `PROD_STRIPE_PUBLISHABLE_KEY`. The build stops if one is missing.

### Upload login: use one option

**Option A: Apple ID.** Can upload builds only.

| Secret | Value |
|---|---|
| `APPLE_ID` | Email of an Apple ID that can upload builds for this app |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password from account.apple.com |

**Option B: App Store Connect API key.** Can also send builds to an external TestFlight group.

| Secret | Value |
|---|---|
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID |
| `APP_STORE_CONNECT_API_KEY_BASE64` | `base64 -i AuthKey_XXXX.p8 \| pbcopy` |

> If all three API key secrets exist, option B is used, even when the key is old or revoked. **To use option A, delete the old `APP_STORE_CONNECT_*` secrets.**

### Optional

| Secret | Value |
|---|---|
| `TESTFLIGHT_EXTERNAL_GROUP` | External tester group that receives each build (option B only) |
| `KEYCHAIN_PASSWORD` | Any text; protects the temporary keychain on the runner |

### No longer used

`IOS_BUNDLE_ID`, `IOS_PROVISIONING_PROFILE_NAME` and `APPLE_TEAM_ID` can be deleted. The bundle ID is set in the workflow; the other two are read from the profile.

## Creating the signing files

**Certificate (`.p12`):** Keychain Access → **My Certificates** → right-click *Apple Distribution: WireFas Inc (RRM53TWCCZ)* → **Export** → `.p12` → set a password.

**Provisioning profile:** developer.apple.com → **Profiles → + → App Store Connect** → App ID `com.guardup.security` → select the certificate above → download. The App ID needs **Push Notifications** and **Associated Domains** enabled before the profile is created.

**App-specific password:** account.apple.com → **Sign-In and Security → App-Specific Passwords**.

Never commit these files or passwords.

## First release checklist

- [ ] The app exists in App Store Connect with bundle ID `com.guardup.security`
- [ ] The required secrets are set from the WireFas Inc account
- [ ] One upload login is set, and old API key secrets are deleted if option A is used
- [ ] An internal TestFlight group has automatic distribution turned on
- [ ] `release/ios` is up to date with `main`

## Common errors

| Error | Fix |
|---|---|
| `The provisioning profile is for …, expected com.guardup.security` | `PROVISIONING_PROFILE_BASE64` is the old profile; replace it |
| Profile doesn't include signing certificate | The `.p12` and profile do not match; recreate the profile with the certificate above |
| `The ENV_FILE secret is missing …` | Add the key to `ENV_FILE` |
| Authentication error during upload | Old API key secrets are still set, or the app-specific password was revoked |

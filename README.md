# CG Net Mobile

Customer app for CG-NET subscribers. The app display name is Chen Guang.

## Stack

- Flutter 3.24+ / Dart 3.5+
- Riverpod, go_router, easy_localization (English, Myanmar, Chinese)
- Dio and flutter_secure_storage
- Material 3. Primary `#0100CA`, page background `#EDF1F7`
- Bundled fonts: Plus Jakarta Sans, Noto Sans Myanmar, Noto Sans SC

## Requirements

- Flutter SDK `>= 3.24.0` and Dart SDK `>= 3.5.0`
- Android: Android SDK `compileSdk` / `targetSdk` 36, `minSdk` 24, JDK 17
- iOS: Xcode, CocoaPods, iOS deployment target 15.0
- Run `flutter doctor` and resolve all required checks before building

## Setup

```bash
flutter pub get
flutter run --dart-define=API_BASE_URL=https://your-api.example.com/api
```

`APP_ENV` defaults to `dev`. A dev build uses `DEV_API_BASE_URL` when `API_BASE_URL` is omitted. Any other environment (for example `prod`) must set `API_BASE_URL`.

### Environment keys

| Key | Required | Notes |
| --- | --- | --- |
| `APP_ENV` | No (default `dev`) | Set to `prod` for production builds |
| `API_BASE_URL` | Yes for release | Must be `https://` in release builds and end with `/api`; must not contain query or fragment |
| `REVERB_APP_KEY` | Yes for release | Explicit production Reverb app key |
| `REVERB_HOST` | Optional | Defaults to the host of `API_BASE_URL` |
| `REVERB_PORT` | Optional | Defaults to the port from `API_BASE_URL`, or `443` for HTTPS / release |
| `REVERB_SCHEME` | Optional | Release builds require `https` |
| `DEV_API_BASE_URL` | Optional (dev only) | Dev fallback when `API_BASE_URL` is omitted |
| `REACHABILITY_HOSTS` | Optional | Hosts used for network reachability checks |
| `API_HEALTHCHECK_PATH` | Optional | Path used for API health checks |

Pass values with `--dart-define=KEY=value` or from a JSON file with `--dart-define-from-file=config/prod.json`.

The app validates the network configuration when API/Reverb settings are resolved and throws a `StateError` if required values are missing or invalid.

## Production build

### 1. Configure production values

```bash
cp config/prod.example.json config/prod.json
```

Example `config/prod.json`:

```json
{
  "APP_ENV": "prod",
  "API_BASE_URL": "https://replace-with-production-api-host/api",
  "REVERB_APP_KEY": "cgnet-reverb-key"
}
```

> Replace `API_BASE_URL` with the real production HTTPS API URL before release. `REVERB_APP_KEY` must match the production Reverb app key; `cgnet-reverb-key` is the key configured for this project and is passed explicitly in release builds. Never commit `config/prod.json`.

`config/prod.json` is git-ignored. Never commit it.

Release builds require:

- `APP_ENV=prod`
- HTTPS `API_BASE_URL`
- An explicit `REVERB_APP_KEY`

Reverb host, port, and scheme are derived from `API_BASE_URL` automatically unless overridden.

### 2. Android release

#### Signing

Create `android/key.properties` (git-ignored) with:

```properties
storeFile=/secure/path/upload-keystore.jks
storePassword=<store password>
keyAlias=<key alias>
keyPassword=<key password>
storeType=<jks or pkcs12>
```

`android/app/build.gradle.kts` reads this file and creates the `release` signing config. Release builds never fall back to the debug signing config.

- Keep the keystore and passwords outside the repository (password manager or CI secrets).
- Keystores (`*.jks`, `*.keystore`, `*.p12`), `android/key.properties`, and `config/prod.json` are git-ignored.
- If any keystore or password is exposed, rotate the key immediately.

Release details:

- Application ID: `com.cgnet.cg_net_mobile`
- `minSdk` 24, `compileSdk` / `targetSdk` 36, Java 17
- `isMinifyEnabled = true`, `isShrinkResources = true`, `isDebuggable = false`
- `versionCode` / `versionName` come from `pubspec.yaml` (`version: 1.0.0+1`)

#### Build commands

```bash
# Google Play App Bundle
flutter build appbundle --release --dart-define-from-file=config/prod.json

# APK for direct distribution
flutter build apk --release --dart-define-from-file=config/prod.json
```

Optional obfuscation (keep the symbol files for crash deobfuscation):

```bash
flutter build appbundle --release \
  --dart-define-from-file=config/prod.json \
  --obfuscate \
  --split-debug-info=build/symbols
```

### 3. iOS release

- Open `ios/Runner.xcworkspace` in Xcode and configure the signing team, distribution certificate, and provisioning profile.
- Bundle ID: `com.cgnet.cgNetMobile`
- Deployment target: iOS 15.0
- Firebase configuration file: `ios/Runner/GoogleService-Info.plist`
- Android Firebase configuration file: `android/app/google-services.json`
- Enable Push Notifications capability (`aps-environment`) and configure an APNs key before release.
- Review `ios/Runner/Info.plist` usage descriptions before release. Currently it declares camera and location access; verify any additional permissions (for example photo library access for `image_picker`) are documented before submitting to App Store Connect.
- Complete App Store privacy details and encryption/export compliance (`ITSAppUsesNonExemptEncryption`).

Build the IPA:

```bash
cd ios && pod install && cd ../..
flutter build ipa --release --dart-define-from-file=config/prod.json
```

Upload the archive with Xcode Organizer or Transporter.

## Firebase and push notifications

- Android config: `android/app/google-services.json`
- iOS config: `ios/Runner/GoogleService-Info.plist`
- Use separate Firebase projects for development and production when possible.
- Register the release SHA-1 and SHA-256 fingerprints in Firebase for Android.
- Android 13+ requires the `POST_NOTIFICATIONS` runtime permission.
- Configure an APNs authentication key in Firebase for iOS push delivery.
- Verify background/notification behavior on physical devices before release.

## Permissions and privacy

Android manifest permissions:

- `INTERNET`
- `CAMERA`
- `POST_NOTIFICATIONS`
- `VIBRATE`
- `ACCESS_FINE_LOCATION`
- `ACCESS_COARSE_LOCATION`

Network policy:

- Main/release manifest sets `android:usesCleartextTraffic="false"`.
- Debug and profile manifests allow cleartext traffic for local development only.

Privacy checklist:

- Publish the privacy policy and terms URLs in the store listings.
- Complete Google Play Data safety and Apple App Privacy forms.
- Provide an account deletion path if account creation is supported.
- Do not log tokens, passwords, OTPs, or personal data.
- Verify every permission has a matching user-facing purpose string.

## Release checklist

- [ ] Update `version` in `pubspec.yaml` (`major.minor.patch+buildNumber`)
- [ ] Create `config/prod.json` from `config/prod.example.json` with real values
- [ ] Confirm `config/prod.json` is not tracked by git
- [ ] Confirm `android/key.properties` and the keystore are stored securely
- [ ] Verify Android release signing and iOS signing/provisioning
- [ ] Verify Firebase configs, APNs key, and push notifications
- [ ] Verify iOS Info.plist permission strings and push capability
- [ ] Run `flutter analyze` and `flutter test`
- [ ] Smoke test on physical devices: cold start, login/OTP, Home profile/points, top-up, pay bill, packages, support chat, push notification
- [ ] Test network timeout/offline behavior
- [ ] Prepare store metadata, screenshots, privacy policy URL, and data safety forms
- [ ] Keep build symbols for crash reporting
- [ ] Choose a staged rollout and confirm rollback steps

## Testing

```bash
flutter analyze
flutter test
dart format --output=none --set-exit-if-changed .
```

## Troubleshooting

| Symptom | Cause / fix |
| --- | --- |
| `Release builds require --dart-define=API_BASE_URL=https://<host>/api` | Release build has no `API_BASE_URL`; pass `--dart-define-from-file=config/prod.json` |
| `Release API_BASE_URL must be an https:// URL` | Use an HTTPS URL for release builds |
| `Release builds require --dart-define=REVERB_APP_KEY=<key>` | Add `REVERB_APP_KEY` to `config/prod.json` or dart-define |
| `Release REVERB_SCHEME must be https` | Remove the override or set `REVERB_SCHEME=https` |
| Android release signing fails | Check `android/key.properties`, keystore path, alias, and passwords |
| iOS push notifications are not received | Check Push Notifications capability, APNs key, provisioning profile, and device permission |
| API requests fail on a release build | Confirm `API_BASE_URL` is the correct production HTTPS endpoint and the device has network access |

## App flow

1. Splash checks the saved session.
2. Onboarding, phone login, OTP, then username and password when the account is new.
3. Home, Packages, Inbox, Support, and Profile sit on the bottom bar.

From Home the subscriber can pay a bill, top up, open service history, and send installation, complaint, relocation, change-plan, and Wi-Fi requests. Support opens the chat.

## Structure

```
lib/
├── main.dart
├── core/         # network, storage, router, theme
├── components/   # shared widgets
├── data/         # API repositories
├── models/
└── pages/        # screens and their controllers
```

- Screen: `*_page.dart`
- Screen logic: `*_controller.dart`
- API access: `lib/data/**/*_repository.dart`

## Design reference

[CG-NT Figma](https://www.figma.com/design/11hEAsRtr3TPOtvhsnIPQJ/CG-NT?node-id=0-1)

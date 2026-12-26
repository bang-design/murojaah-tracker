# Murojaah Tracker project guidance

## Product and design direction

- This is a mobile-first Quran memorization and review app for Indonesian users.
- Preserve the existing mihrab, Quran, evergreen, warm ivory, and restrained gold identity from `assets/images/home_bg_mihrab.png`, `assets/images/app_logo.png`, and `lib/core/theme/app_theme.dart`.
- Use Plus Jakarta Sans for interface text and Uthmanic Hafs only for Quran text.
- Design read: calm, focused Quran practice; ENERGY 2 / RHYTHM 2 / MOTION 1.
- Keep the Mushaf and users' practice data as the focal content. Avoid decorative metrics, generic feature-card grids, excessive nested surfaces, and motion without a functional purpose.
- Do not remove or change the behavior of Beranda, Hafalan, Audio, Muroja'ah, statistics, calendar, targets, AI Coach, offline downloads, profile/settings, or backup flows when changing UI.
- Reuse existing product assets. Do not invent logos, people, user statistics, or testimonials.
- Keep phone layouts readable and tappable, support both light and dark themes, and give every control an accessible name and a working action.

## Build, publish, and device-install workflow

The canonical remote is `origin` at `bang-design/murojaah-tracker`. Pushing to `main` starts `.github/workflows/build-android.yml`.

For each user-approved project update:

1. Run the relevant checks available locally. The Android workflow runs `flutter analyze`, `flutter test`, and builds the release APK.
2. Stage only the intended project changes, commit using the repository's existing commit-message style, and push to `origin main`. Never amend or force-push.
3. Wait for the `Build Android APK & Play Store AAB` run for that commit to complete successfully before downloading anything.
4. Download the `murojaah-tracker-v2-android-arm64` artifact, extract `app-arm64-v8a-release.apk` to `C:\Users\LENOPO\Downloads\app-arm64-v8a-release.apk`, and verify the file exists.
5. Check that the Android device is connected, then update with `adb install -r` to preserve the app's local progress. Do not uninstall first. If Android rejects the update because the signing key differs, stop and ask before uninstalling because uninstalling erases the app's local data.
6. Confirm the install command succeeds. Do not claim a build or installation succeeded without checking its result.

Never commit credentials, signing keys, API keys, or generated APKs/artifacts.

# ParcelWeather

ParcelWeather is a Flutter app for Android, Windows and Linux, using Supabase Auth and Open-Meteo forecast/geocoding data. It includes email/password accounts, Google sign-in, guest access, saved city forecasts, location lookup, detailed conditions, pressure-level profiles, profile settings and local forecast reminders.

## Requirements

- Flutter 3.50.2 and Dart 3.14.2 are installed under `~/.local/opt/flutter` and added to Bash PATH
- Android command-line tools, platform-tools, Android 37.0 and build-tools 37 are installed under `~/Android/Sdk`
- Visual Studio with the Desktop development with C++ workload for Windows builds
- On Fedora: `pkgconf-pkg-config` and `gtk3-devel` are present. Linux builds still need `clang`, `cmake`, `ninja-build`, `geoclue2-devel` and `libnotify-devel`.

Android, Windows and Linux runner folders have been generated. Flutter dependencies are resolved. To install the remaining Fedora system packages, ask an administrator to run:

```sh
sudo dnf install clang cmake ninja-build geoclue2-devel libnotify-devel
```

Windows builds must be produced on Windows with Visual Studio; Flutter cannot compile the Windows runner from this Fedora host.

## Supabase and Google setup

1. Create a Supabase project and enable Email authentication. For Google, enable the Google provider and add its web OAuth client ID and client secret in **Authentication → Providers → Google**.
2. In **Authentication → URL Configuration → Redirect URLs**, add `parcelweather://auth-callback`.
3. For local builds, copy the example and add your Supabase project URL, publishable key (or legacy anon key), and Google web client ID:

```sh
cp .env.example .env
```

Edit `.env`, then build from the project root using `--dart-define-from-file=.env`:

```sh
flutter build apk --debug --dart-define-from-file=.env
flutter build linux --release --dart-define-from-file=.env
```

For Windows, run `flutter build windows --release --dart-define-from-file=.env` on Windows with Visual Studio installed. `.env` is excluded by `.gitignore`; keep real values out of Git. These are client configuration values, not server secrets. Never put a Supabase service-role key in the app. Without Supabase values, guest mode and weather browsing remain available.

The GitHub Actions workflows do not read `.env`. Add `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and `GOOGLE_WEB_CLIENT_ID` as repository **Settings → Secrets and variables → Actions** secrets. The Android workflow also needs `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID`.

## Firebase Android push setup

Firebase Cloud Messaging is used for Android remote reminders. The app reads these Android app values from `.env`: `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, and `FIREBASE_PROJECT_ID`. In Firebase Console, create a project, add an Android app with package ID `com.parcelweather.parcel_weather`, enable Cloud Messaging, and copy those values from the Android app configuration. Add the same four values as GitHub Actions secrets for CI builds. Firebase Messaging is not supported by the native Windows/Linux Flutter targets, so those keep their desktop local reminder behavior.

Remote sends are scheduled through Supabase. Apply `supabase/migrations/20261208000000_device_push_preferences.sql` in the Supabase SQL Editor (or with `supabase db push`), then create a Firebase service account with Firebase Cloud Messaging send permission and download its JSON key. Keep that key private and out of Git. Deploy the Edge Function and set its server-only secrets:

```sh
supabase secrets set --project-ref YOUR_PROJECT_REF \
    CRON_SECRET='YOUR_RANDOM_CRON_SECRET' \
    FIREBASE_SERVICE_ACCOUNT_JSON="$(cat /secure/path/firebase-service-account.json)"
supabase functions deploy send-daily-weather --project-ref YOUR_PROJECT_REF --no-verify-jwt
```

In `supabase/schedule_pushes.sql`, replace the Supabase project URL and the cron secret with the same values used above, then run that SQL once in the Supabase SQL Editor. It invokes the Edge Function each minute; the function sends at each device's chosen local time, once per local day. Android push reminders require an authenticated Supabase account and a primary location. The GitHub Actions workflows build the app but do not deploy Supabase backend changes.

For native Android Google sign-in, create an Android OAuth client in Google Cloud for the generated application ID and signing certificate SHA-1, and use the matching web client ID above as `GOOGLE_WEB_CLIENT_ID`. Add the Android package's callback scheme to the app's `MainActivity` intent filters and register it in the Supabase redirect URLs. On Windows and Linux, Google authentication opens the browser through Supabase OAuth; register the `parcelweather` protocol with the generated desktop runner so the browser can return to the app.

## Native platform setup

### Android

The generated Android manifest is configured with the required permissions:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
```

Android uses `compileSdk` 37 and core-library desugaring as required by the notification plugin. Firebase Cloud Messaging delivers remote Android alerts; the app does not schedule local Android reminders.

### Linux location and notifications

GeoClue must be installed and running for GPS lookup. Fedora builds also need the packages above. City search works even if no location provider is configured.

The Linux desktop notification specification has no scheduled-delivery API, so ParcelWeather runs a daily local reminder timer only while the app process is open. Windows uses local scheduled notifications for the next seven days; forecasts are refreshed when the app is opened. Windows notification cancellation and management are most reliable when the app is installed with package identity (MSIX).

## Weather data notes

All temperatures are Celsius and wind speeds are km/h. The detail page shows current, hourly-derived and daily forecast variables returned by the Open-Meteo forecast API, plus model pressure levels. Pressure-level altitudes vary with weather and are reported relative to the forecast grid-cell elevation; they are not fixed 100 m samples. Some model variables may be unavailable for a particular location or forecast run.

GPS coordinates are reverse-geocoded with OpenStreetMap Nominatim to display a city name. Manually added cities use Open-Meteo's geocoding API. User locations, theme, notification time and local profile image are stored on-device; Supabase Auth stores the account and display name.

## Run and test

```sh
flutter run -d linux
flutter build apk --debug --dart-define-from-file=.env
flutter test
flutter analyze
```
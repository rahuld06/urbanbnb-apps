# UrbanBnB mobile apps

Two Flutter apps for Android and iPhone, sharing one core package:

| Folder | App | Package / bundle id |
|---|---|---|
| `apps/guest` | **UrbanBnB** (guests) | `in.urbanbnb.guest` |
| `apps/host` | **UrbanBnB Host** (hosts) | `in.urbanbnb.host` |
| `packages/urbanbnb_core` | shared: API client, sign-in, theme, messages, support, account screens | — |

Both talk to `https://urbanbnb.in/api/v1`. Upload **urbanbnb-api-update.zip** to the server first; the apps need those endpoints.

## What is in each app

**Guest:** explore and search (city, dates, guests, price, instant book, categories) · stay page with photos, amenities, house rules, reviews and an availability calendar · live price quote · booking and Razorpay payment · trips (upcoming / past / cancelled) · check-in QR code · trip sheet, receipts and calendar file · cancel · report a problem (dispute with photos) · reviews · saved places · inbox · support tickets · help pages · notifications · profile, photo, password, email preferences, close account · email, Google and phone sign-in.

**Host:** apply to host · ID and property documents (camera or gallery) · payout bank account or UPI · dashboard (escrow, payouts, requests, arrivals) · bookings by stage · accept / decline · check-in by scanning the guest's QR or typing the code · listings (create, edit every field, photos, submit for review, archive) · calendar (block, open, reserve for offline guests) · calendar sync with Airbnb / Booking.com (iCal) · earnings statement · performance charts · reviews with replies · inbox · support · account.

## One-time setup (Windows, VS Code)

1. Install Flutter: https://docs.flutter.dev/get-started/install/windows/mobile (choose Android). Run `flutter doctor` until Android shows a green tick.
2. Install VS Code extensions **Flutter** and **Dart**.
3. Open this folder (`urbanbnb_apps`) in VS Code.
4. In the VS Code terminal, create the Android/iOS folders and configure them:

```powershell
cd apps\guest
flutter create --org in.urbanbnb --platforms=android,ios .
flutter pub get
dart run flutter_launcher_icons
cd ..\..
dart run tool\setup.dart guest

cd apps\host
flutter create --org in.urbanbnb --platforms=android,ios .
flutter pub get
dart run flutter_launcher_icons
cd ..\..
dart run tool\setup.dart host
```

`flutter create` only adds the missing platform folders; it does not touch the app code. `tool/setup.dart` then sets the app id, minimum Android version, permissions, Razorpay rules and iPhone settings.

## Run

Plug in an Android phone (USB debugging on) or start an emulator, then in VS Code: **Run and Debug → "Guest app (live server)"** or **"Host app (live server)"**. Or from a terminal inside the app folder: `flutter run`.

Email/password sign-in works straight away. Payments use whatever Razorpay keys the server has (test keys now).

## Google and phone sign-in (optional, recommended)

Until you do this the Google/phone buttons are hidden.

1. Install the Firebase CLI and FlutterFire: `npm install -g firebase-tools`, then `firebase login`, then `dart pub global activate flutterfire_cli`.
2. In each app folder run `flutterfire configure --project=urbanbnb-27620` and pick Android and iOS. It registers the app in Firebase and replaces `lib/firebase_options.dart`.
3. For Google sign-in on Android, add your computer's debug SHA-1 in Firebase → Project settings → your Android app → *Add fingerprint*. Get it with `cd android` then `.\gradlew signingReport`. Add the release SHA-1 too when you publish.
4. Phone sign-in on real numbers needs Firebase's Blaze plan; test numbers work for free (Authentication → Sign-in method → Phone).
5. iPhone Google sign-in: copy `REVERSED_CLIENT_ID` from `ios/Runner/GoogleService-Info.plist` into Xcode → Runner → Info → URL Types.

## Build for release

**Android APK (to share):** inside the app folder `flutter build apk --release` → `build\app\outputs\flutter-apk\app-release.apk`.

**Play Store:** create an upload key once (`keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`), set up signing as in https://docs.flutter.dev/deployment/android, then `flutter build appbundle`. Keep the keystore and passwords safe — without them you cannot update the app.

**iPhone:** needs a Mac with Xcode and an Apple Developer account ($99/year). Open `ios/Runner.xcworkspace`, pick your team under Signing & Capabilities, then `flutter build ipa` and upload with Transporter / Xcode. Without a Mac you can use Codemagic (codemagic.io) to build in the cloud.

## Pointing at another server

`flutter run --dart-define=API_BASE=https://staging.urbanbnb.in/api/v1`

# খামারি খাতা: Flutter app

Poultry farm bookkeeping app, built from the UI design in `../ui-design` and the plan in `../PROJECT_PLAN.md`.

> **Not yet compiled.** This code was written on a machine without Flutter, so it has never been built or run. Expect a few small fixes on the first `flutter analyze`. The places most likely to need a tweak are listed under "Check first".

## First-time setup

You need Flutter 3.27 or newer.

### Build the APK on Codemagic (no local Flutter needed)

`codemagic.yaml` (workflow **Khamari Khata**) builds a release APK in the cloud. `android/` and `ios/` aren't committed; every build makes them:

1. `scripts/prepare_platforms.py` runs `flutter create` with the app ID `com.lopintech.khamarikhata`, then `scripts/android_setup.py`. That copies `google-services.json`, adds the Firebase plugin, minSdk 23+, desugaring, the notification permissions, receivers and status-bar icon, the app name and keystore signing. It also writes `.env` for `--dart-define-from-file`.
2. `dart run flutter_launcher_icons` makes the app icons from `assets/icon/` (settings in `pubspec.yaml`).
3. Tests, then `flutter build apk --release`.

So steps 1, 3, 4 and 9 below are done for you on Codemagic.

In Codemagic:

- **Keystore:** Team settings → codemagic.yaml settings → Code signing identities → Android keystores. Upload the `.jks` whose SHA-1/SHA-256 are in Firebase, and set the reference name to `khamari_khata_keystore`. With a different key, Google login fails.
- **Environment group `khamari_khata`:** must exist (it can be empty). Optional variable: `GOOGLE_WEB_CLIENT_ID`, only if Android login reports a missing serverClientId.

If the build fails, send the failing step's log. Nothing in `lib/` had been compiled before the first Codemagic build, so expect a round of fixes.

### 1. Create the Android and iOS folders

This folder only has `lib/`, `assets/`, `test/` and `pubspec.yaml`. Generate the platform folders (existing files are not overwritten):

```bash
flutter create --org com.lopintech --project-name khamarikhata --platforms android,ios .
```

This gives the app ID **`com.lopintech.khamarikhata`** on Android (`applicationId`) and iOS (bundle ID), the same ID registered in Firebase. Check `applicationId` in `android/app/build.gradle.kts` (or `build.gradle`) before running `flutterfire configure`. The ID can't be changed once the app is on the Play Store.

### 2. Install packages, analyze, test

```bash
flutter pub get
```

```bash
flutter analyze
```

```bash
flutter test
```

### 3. Android minimum SDK

Firebase needs Android 6.0+. In `android/app/build.gradle(.kts)` set:

```
minSdk = 23
```

### 4. Android setup for vaccine reminders

`flutter_local_notifications` needs three things in the generated Android project.

In `android/app/build.gradle(.kts)`, turn on core library desugaring:

```kotlin
android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
    }
}
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

In `android/app/src/main/AndroidManifest.xml`, inside `<manifest>`:

```xml
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
```

and inside `<application>`, so reminders survive a phone restart:

```xml
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
    <intent-filter>
        <action android:name="android.intent.action.BOOT_COMPLETED"/>
        <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
        <action android:name="android.intent.action.QUICKBOOT_POWERON" />
        <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
    </intent-filter>
</receiver>
```

Reminders use inexact scheduling, so the exact-alarm permission is not needed. On iOS nothing extra is required; the app asks for permission after the first batch is opened.

### 5. Run without Firebase (guest mode)

The app works fully offline as a guest without any Firebase setup. `Firebase.initializeApp()` fails quietly, and the Google button shows "Google লগইন এখনো চালু হয়নি".

```bash
flutter run
```

### 6. Turn on Google login and cloud sync

Until this is done the app works fully as a guest, with data on the phone only. Section ১৮ of `../PROJECT_PLAN.md` has the console steps in Bangla, step by step. Checklist:

1. **Create the Firebase project** (free Spark plan, no card) at https://console.firebase.google.com.
2. **Authentication → Sign-in method → Google → Enable.** Do this *before* step 5, so the downloaded `google-services.json` contains the Web client ID that Android login needs.
3. **Firestore Database → Create database**, location `asia-south1` (Mumbai, can't be changed later), production mode.
4. **Rules:** this folder has `firestore.rules` (each user reaches only `users/{their uid}/…`, and only the app's tables). Deploy it:

   ```bash
   npm install -g firebase-tools
   ```

   ```bash
   firebase login
   ```

   ```bash
   firebase use --add
   ```

   ```bash
   firebase deploy --only firestore:rules
   ```

   (Or paste the file into Firestore → Rules → Publish.) No extra indexes are needed.

5. **Connect the app** (after `flutter create .` from step 1):

   ```bash
   dart pub global activate flutterfire_cli
   ```

   ```bash
   flutterfire configure --platforms=android,ios
   ```

   This registers the apps and writes `android/app/google-services.json` and `ios/Runner/GoogleService-Info.plist`, and adds the Google Services Gradle plugin. The app calls `Firebase.initializeApp()` with no options, which reads those native files, so the generated `lib/firebase_options.dart` is not imported. Delete it or leave it.

6. **Android SHA-1 / SHA-256** (without them Google login fails with error 10). Firebase must have the fingerprints of **every key that signs an APK you install**. Read them with Java's `keytool`:

   - **Your own keystore** (the one you made with keytool; it signs release builds once step 9 is set up):

     ```bash
     keytool -list -v -keystore /path/to/your-keystore.jks -alias YOUR_ALIAS
     ```

   - **The debug key** of the computer that runs `flutter run` (Android tooling creates it on the first build; each computer has its own):

     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```

   - **Play Store:** after the first upload, Play Console → Setup → App signing → "App signing key certificate". Google re-signs store downloads with this key, so add it too.

   Add each SHA-1 and SHA-256 in Firebase → Project settings → the `com.lopintech.khamarikhata` Android app → Add fingerprint. Then run `flutterfire configure` again (or download `google-services.json` again) so the file includes the new OAuth client.

7. **iOS:** add `REVERSED_CLIENT_ID` from `GoogleService-Info.plist` as a URL scheme in `ios/Runner/Info.plist` (snippet in the plan, step ৭). Building for iPhone needs a Mac.

8. **Check it:** log in from Settings ("Google দিয়ে লগইন করে ব্যাকআপ নিন"). The account appears under Authentication → Users, and a new entry appears in Firestore under `users/{uid}/…` within a few seconds.

9. **Sign release builds with your keystore.** Create `android/key.properties` (already in `.gitignore`, never commit it):

   ```properties
   storeFile=/path/to/your-keystore.jks
   storePassword=...
   keyAlias=YOUR_ALIAS
   keyPassword=...
   ```

   In `android/app/build.gradle.kts`, load it and use it for release:

   ```kotlin
   import java.util.Properties
   import java.io.FileInputStream

   val keyProps = Properties().apply {
       val f = rootProject.file("key.properties")
       if (f.exists()) load(FileInputStream(f))
   }

   android {
       signingConfigs {
           create("release") {
               storeFile = keyProps["storeFile"]?.let { file(it as String) }
               storePassword = keyProps["storePassword"] as String?
               keyAlias = keyProps["keyAlias"] as String?
               keyPassword = keyProps["keyPassword"] as String?
           }
       }
       buildTypes {
           release {
               signingConfig = signingConfigs.getByName("release")
           }
       }
   }
   ```

   (Merge these into the existing `android { }` block; replace the generated `signingConfig = signingConfigs.getByName("debug")` line under `release`. The `import` lines go at the top of the file.) Then `flutter build appbundle` gives a `.aab` signed with your key, ready for the Play Console. **Back up the keystore and its passwords**: losing them makes updating the app on the Play Store very hard.

**If Android login says "serverClientId" is missing:** copy the *Web client* ID (Firebase → Authentication → Sign-in method → Google → Web SDK configuration) and run with:

```bash
flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=YOUR_ID.apps.googleusercontent.com
```

**How the app uses Firebase:**
- Firebase Auth with Google only. Guest mode needs no account.
- Firestore stores one document per row: `users/{uid}/{table}/{rowId}`. SQLite on the phone stays the main copy; Firestore's own offline cache is turned off so data isn't stored twice.
- Sync uploads changed rows and downloads newer ones: at start-up, 3 seconds after a change, and when the network returns. Last write wins.
- Free-plan limits (50,000 reads and 20,000 writes a day) are far above what one farm writes. The heaviest moment is the first download on a new phone.
- **Account deletion:** Settings → "অ্যাকাউন্ট ও ক্লাউডের ডাটা মুছুন" deletes the cloud data and the account; the phone keeps its records as a guest. Google Play also asks for a **web page** where users can request deletion. Publish a simple page (for example on Firebase Hosting or Google Sites) with your contact email, and put its link in the Play Console's Data safety form.

### 7. Fonts offline (recommended before release)

Fonts come from `google_fonts`. They download on first launch and are then cached. To have them from the very first launch without internet, download **Baloo Da 2** and **Hind Siliguri** (`.ttf`) from Google Fonts into `assets/fonts/`, add `- assets/fonts/` under `assets:` in `pubspec.yaml`, and set `GoogleFonts.config.allowRuntimeFetching = false;` in `main()`.

## Check first

If the analyzer complains, look here first:

| File | Why |
|---|---|
| `lib/data/auth/auth_service.dart` | Written for the **google_sign_in 7.x** API (`GoogleSignIn.instance.initialize()` / `authenticate()`). If pub resolves 6.x, swap in the 6.x calls noted in the comment. |
| `pubspec.yaml` | Version ranges are from my knowledge, not from pub.dev today. Run `flutter pub outdated` and raise majors with `flutter pub upgrade --major-versions` if needed. Riverpod is pinned to 2.x: code uses `valueOrNull` and `ChangeNotifierProvider`, which changed in 3.x. |
| `lib/app/router.dart` | go_router 16 API. |
| `lib/data/notifications/reminder_service.dart` | Written for **flutter_local_notifications 19.x** (positional `zonedSchedule` arguments, no `uiLocalNotificationDateInterpretation`). Version 20 changed some signatures. |

## How it is built

| Part | Where | Notes |
|---|---|---|
| Theme and colours | `lib/app/theme.dart` | Colours copied from `ui-design/assets/styles.css` |
| Shared widgets | `lib/widgets/ui.dart` | One widget per design CSS class: `KCard` (.card), `StatTile` (.tile), `Pill`, `Segmented` (.seg), `KButton` (.btn), `GreenBar` (.gbar)… |
| Bangla formatting | `lib/core/bn.dart` | Bangla digits, ৳ with 2,33,650 grouping, dates, ages; parses Bangla or English digit input |
| Fixed lists | `lib/core/domain.dart` | Bird types, categories, payment methods, egg units |
| Calculations | `lib/core/calc.dart` | Live birds, mortality, FCR, egg %, profit, contract rules, hatch rates, egg and feed stock (unit tested) |
| Report figures | `lib/core/reports.dart` | Monthly income/expense, grouped by category (unit tested) |
| Charts | `lib/widgets/charts.dart` | Drawn with `CustomPaint`, no chart package |
| Local database | `lib/data/db/app_database.dart` | sqflite; every row has UUID, `updatedAt`, `deletedAt` (soft delete), `dirty` |
| Models, repositories | `lib/data/models`, `lib/data/repositories` | |
| Vaccine schedules | `lib/core/vaccine_schedules.dart` | Default schedule per bird type, created when a batch opens. **Have a vet check these before release.** |
| Reminders | `lib/data/notifications/reminder_service.dart` | Vaccines: 7 pm the evening before and 7 am on the day. Hatchery: 7 am on candling days, plus the evening before and morning of hatch day. Rescheduled whenever these change; tapping one opens the right screen |
| Cloud sync | `lib/data/sync/sync_service.dart` | Push dirty rows, pull newer ones into `users/{uid}/{table}/{id}`; last write wins; runs on app start, 3 s after a change, and when the network returns |
| State | `lib/state/providers.dart` | Riverpod; every query watches `dbTickProvider`, so screens refresh after any save or sync |
| Screens | `lib/features/…` | See below |

**Database:** version 2 adds `vaccinations` and `medications`. Version 3 adds `hatch_batches`, `stock_moves` (own use, damage and counted corrections of eggs and feed), and `hatchBatchId` / `feedType` columns on expenses and incomes. Older phones get these on upgrade.

**Money rules worth knowing:**
- Hatchery costs and chick sales are ordinary expenses and incomes with `hatchBatchId` set and no batch, so they appear in the farm's accounts.
- Chicks moved from the farm's own hatchery into a batch are charged to that batch at the hatch's cost per chick, but left out of farm-wide spending (no new money was spent). The same goes for feed and medicine supplied by a contract company.
- Eggs set in the incubator from an own batch come out of that batch's egg stock.

**Database choice:** the plan said Drift. I used **sqflite** with plain SQL instead, because Drift needs `build_runner` to generate code before anything compiles, and that couldn't be run here. The schema and sync design are the same.

## Screens built

| Design screen | Flutter |
|---|---|
| Welcome, GuestWarning | `features/onboarding/welcome_screen.dart` |
| FarmInfo, BirdTypes, BusinessType, OnboardDone | `features/onboarding/onboarding_screens.dart` |
| Home | `features/home/home_screen.dart` |
| bottom bar + QuickAdd | `features/home/main_shell.dart` |
| Batches | `features/batches/batches_screen.dart` |
| NewBatch | `features/batches/new_batch_screen.dart` |
| BatchDetail, BatchDetailLayer, ContractBatch | `features/batches/batch_detail_screen.dart` (sections adapt to bird type and contract) |
| CloseBatch | `features/batches/close_batch_sheet.dart` |
| DailyEntry | `features/daily_log/daily_entry_screen.dart` |
| AddExpense | `features/finance/add_expense_screen.dart` |
| AddIncome | `features/finance/add_income_screen.dart` |
| Accounts | `features/finance/accounts_screen.dart` (long-press a row to delete) |
| Settings, LogoutWarn | `features/settings/settings_screen.dart` |
| Edit farm info, bird types, business type (no design; reuses onboarding layouts) | `features/settings/farm_edit_screens.dart` |
| SyncMerge | `features/onboarding/sync_merge_screen.dart` (shown after Google login when both the phone and the cloud have data) |
| HatchList, NewHatch, HatchDetail | `features/hatchery/` (candling and hatch results are entered from a sheet; tap a finished step to correct it) |
| EggStock, FeedStock | `features/stock/` ("সমন্বয়" records own use, damage, or a count; long-press a correction to delete it) |
| Reports | `features/reports/reports_screen.dart` (monthly and per batch; the top-right button copies a text summary to share) |
| Notifications (bell on Home; no design) | `features/home/notifications_screen.dart` (what is due today and in the next 7 days) |
| Vaccines, Medication | `features/vaccines/vaccines_screen.dart` (long-press a vaccine to edit or delete it) |
| VaccineDone, plus an add/edit dialog | `features/vaccines/vaccine_sheets.dart` |

## Not built yet

Every screen in the design is built. Not done yet:

- Testing on a real phone (nothing here has been compiled).
- A vet's check of `lib/core/vaccine_schedules.dart`.
- Fonts bundled offline (step 7 above).

# HRMS Mobile

Flutter mobile app (Android & iOS) for signing in to an HRMS account and viewing the employee profile linked to that account's email.

The app connects to the Laravel API. It does not connect directly to the database. The login token is stored using platform secure storage (Android Keystore / iOS Keychain); it expires after 30 days without activity and is revoked when the user logs out. The employee profile photo is displayed in a portrait rectangle.

## Laravel API

The Laravel project provides these endpoints:

- `POST /api/mobile/login` — email and password; returns a bearer token.
- `GET /api/mobile/profile` — returns the signed-in account, linked employee profile, and profile photo from `tb_photos`.
- `GET /api/mobile/attendance` — returns the signed-in employee's recent attendance and next check-in/check-out action.
- `GET /api/mobile/inside-checktime` — returns fingerprint-device checktime records for the signed-in user's NIK. It defaults to the previous seven days; optional `start_date` and `end_date` query parameters use `YYYY-MM-DD` and may span at most 31 days.
- `GET /api/mobile/skd` — returns the signed-in employee's identity and active SKD diagnosis options.
- `POST /api/mobile/skd` — uploads a JPG, JPEG, PNG, or PDF medical certificate (maximum 600 KB) and creates matching `tb_sick` and `tb_leaves` records. The employee is resolved from the signed-in account's NIK.
- `POST /api/mobile/attendance` — records attendance with a new JPEG selfie, GPS coordinates, and work status.
- `GET /api/mobile/slips/salary` — returns published current and previous salary slip summaries for the signed-in employee.
- `GET /api/mobile/slips/overtime` — returns published current and previous overtime slip summaries for the signed-in employee.
- `GET /api/mobile/slips/{salary|overtime}/{current|previous}/{id}/pdf` — downloads a published PDF slip owned by the signed-in employee.
- `POST /api/mobile/logout` — revokes the current token.

Apply the mobile token-table migration from the Laravel project before using the app:

```powershell
php artisan migrate
```

For SQL Server databases where `dbo.users.id` is `INT`, make sure the migration defines `mobile_api_tokens.user_id` as `INT` before applying it. If the token table was created manually in SSMS, do not run the same table-creation migration.

The account must be verified and not locked. The profile is linked through `tb_emails.email_address`; if no employee uses that email, the app still displays the HRMS account and reports that no employee record is linked.
The profile menu uses a two-column card grid for Outside Checktime, Inside Checktime, Upload SKD, Salary Slip, and Overtime Slip. Slip screens show published current and previous period summaries using the signed-in mobile token. Current overtime and assignment slips download using the matching detailed HRMS payroll PDF layout; previous slips use a summary PDF because their stored records do not include daily detail. PDFs are saved to `Downloads/HRMS`.
Attendance uses the work statuses `TL`, `DRIVER`, `WFO`, and `WFH`. The API determines whether a submitted attendance is check-in or check-out from the latest attendance record, starts a new check-in after 20 hours, and requires both a front-camera selfie and device location. Selfies are stored with the attendance record without a framing overlay or forced crop; images are only resized while preserving their original aspect ratio.
Inside Checktime resolves the logged-in account's `users.NIK` to `tb_employees.NIK`, left-pads the employee badge number to nine digits, and reads matching records from `tb_iclock`.
Upload SKD uses the same `tb_sick` and `tb_leaves` records as `/SKD`; employee identity, approver, workday count, and leave balance row are resolved server-side. The upload uses the authenticated account's NIK and does not accept a client-supplied NIK or employee ID.

## API URL and deployment

The default API base URL is `https://hrms.summitadyawinsa.co.id/api/mobile`. Once the Laravel site is deployed at that domain with a valid HTTPS certificate, the APK can use the default without extra build flags.

On the Laravel server, configure the site/document root to serve Laravel's `public` directory, enable HTTPS with a valid certificate, and set the production `.env` URL:

```dotenv
APP_URL=https://hrms.summitadyawinsa.co.id
```

After changing Laravel configuration in production, clear/rebuild the cached config:

```powershell
php artisan config:clear
php artisan config:cache
```

Ensure `/api/mobile/login` and the other mobile API routes are reachable over HTTPS, and apply the mobile token-table migration before using the app.

## Run on an Android emulator

For local development, override the production default with the Android emulator host address:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/mobile
```

Start the Laravel server from the HRMS project:

```powershell
php artisan serve --host=0.0.0.0 --port=8000
```

For a physical phone using the computer's LAN server, pass the computer's current IPv4 address:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/mobile
```

Replace the example IP with the computer's actual address. Local HTTP is only for debug builds. To explicitly build a release APK for the production domain:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://hrms.summitadyawinsa.co.id/api/mobile
```

The APK is written to `build/app/outputs/flutter-apk/`.

## iOS Build (Cloud & Local)

iOS support is configured under `ios/` with:

- **Bundle Identifier:** `id.co.summitadyawinsa.hrms`
- **Display Name:** `HRMS Mobile`
- **Minimum iOS:** `14.0`
- **Permissions (`ios/Runner/Info.plist`):** Camera (selfie & SKD capture), Location When In Use (attendance GPS), Photo Library (document picker), and Files app sharing (`UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace`) so downloaded PDFs and training files appear under **Files → On My iPhone → HRMS Mobile**.

### Option 1: Cloud Build via GitHub Actions (No Local Xcode Needed)

Push this repository to GitHub and trigger **Actions → Build iOS (HRMS Mobile) → Run workflow**:

- **`unsigned-ipa` mode:** Works immediately with zero Apple Developer setup; verifies compilation, tests, and produces `HRMS-Mobile-unsigned.ipa` as an artifact.
- **`signed-ipa` mode:** Produces a signed `.ipa` for TestFlight, App Store, Ad-Hoc, or Enterprise distribution. Configure these repository secrets first:
  - `APPLE_CERTIFICATE_P12_BASE64` — Base64-encoded Apple Distribution `.p12` certificate
  - `APPLE_CERTIFICATE_PASSWORD` — Password for the `.p12` certificate
  - `APPLE_PROVISIONING_PROFILE_BASE64` — Base64-encoded `.mobileprovision` profile for `id.co.summitadyawinsa.hrms`
  - `APPLE_TEAM_ID` — 10-character Apple Developer Team ID
  - `APPLE_KEYCHAIN_PASSWORD` — Any password string for the temporary CI keychain

### Option 2: Cloud Build via Codemagic (Easiest TestFlight Signing)

Connect this repository to [Codemagic](https://codemagic.io/) using `codemagic.yaml`:

- **`ios-unsigned-check`:** Runs tests and builds `HRMS-Mobile-unsigned.ipa` without signing setup.
- **`ios-release-testflight`:** Automatically signs with App Store Connect API integration (`codemagic_app_store_connect`) and uploads directly to TestFlight.

### Option 3: Local Build on macOS (Requires Xcode + Flutter + CocoaPods)

```bash
flutter pub get
cd ios && pod install && cd ..
flutter build ipa --release --dart-define=API_BASE_URL=https://hrms.summitadyawinsa.co.id/api/mobile
```

To run on a local iOS Simulator or connected iPhone:

```bash
flutter run --dart-define=API_BASE_URL=https://hrms.summitadyawinsa.co.id/api/mobile
```

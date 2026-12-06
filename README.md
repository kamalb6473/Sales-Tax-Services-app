# Sales Tax Services

Offline-first Flutter taxpayer application for Android and iOS, backed by a device-local SQLite database.

## Implemented modules
- Taxpayer registration and local sign-in
- Local taxpayer profile editing
- Dashboard with taxpayer status, return count, outstanding amount and notice count
- Sales tax return preparation, calculation, draft saving and submission
- Return history, detail view and PDF export/share
- Challan generation from submitted returns, challan detail view and PDF export/share
- Simulated payment methods and local payment history
- Notices with read/resolved status
- Demo-only Active/Blocked status switch for testing

## Official BRA return template

The return-entry workflow follows the Government of Balochistan / Balochistan Revenue Authority BSTS-03 Sales Tax on Services Return (Balochistan Sales Tax on Services Rules, 2018). It includes the taxpayer registry, the 30 numbered main-return fields, and local entry sections for Annexures A–E (domestic purchases, imports, domestic sales, exports, and capital goods / fixed assets).

Official source template: https://www.ebra.com.pk/storage/uploads/downloads/1715240041.pdf

The offline PDF export includes the BSTS-03 heading, registry, numbered computation and annexure pages. Annexure capture is currently a prototype common transaction-detail layout, not a field-for-field replica of every BRA annexure column. The tax rates and legal admissibility rules are not inferred or hardcoded; the taxpayer enters amounts and the app computes only the printed arithmetic relationships. The official form's legal rules, line descriptions and annexure-specific requirements must be checked before production use.

## Demo account
- Email: `demo@taxpayer.pk`
- Password: `Demo@123`

You can also create a separate local taxpayer account from the registration screen.

## Run locally
Generate native Android and iOS project folders, then run:

```sh
flutter create . --platforms=android,ios
flutter pub get
flutter run
```

## Build
```sh
flutter build apk --release
flutter build ios --release
```

iOS release builds require macOS and Xcode. Android builds can run on Linux, macOS or Windows.

## Data and privacy
All taxpayer records are stored in the app's local SQLite database. There are no backend requests, remote APIs, analytics, or online payment integrations. Deleting app data or uninstalling the app may remove the local database. Data does not synchronize between devices.

## Prototype limitations
- The 18% tax calculation is a demonstration assumption, not an authoritative rate or legal tax calculation.
- Taxpayer status, notices and registration numbers are not verified by a government authority.
- Payment is simulated and does not transfer money or generate a bank-confirmed receipt.
- PDF files are marked as offline demonstration documents and are not official returns or valid bank challans.
- Local password hashing is for this prototype only. Production use requires secure credential storage, server-side authorization, audit logging, encryption and verified tax/payment integrations.
- Do not enter real taxpayer secrets or production financial data.

## CI
The GitHub Actions workflow is manual-only while development continues. It runs Flutter analysis and widget tests, builds an Android release APK, and compiles the iOS release target without code signing when dispatched.

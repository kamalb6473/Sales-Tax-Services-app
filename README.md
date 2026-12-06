# Sales Tax Services

Offline-first Flutter taxpayer application for Android and iOS.

## Features
- Local taxpayer registration and login
- SQLite persistence (no network/API calls)
- Taxpayer dashboard and status
- Sales tax return preparation, calculation, draft and submission
- Challan generation and simulated payment
- Notices and payment history

## Demo account
- Registration: create a taxpayer account in the app.
- Demo login: `demo@taxpayer.pk` / `Demo@123`

## Run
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

## Important
This is a local demonstration. Authentication, tax records, notices, challans, and payment states exist only in the local SQLite database. Payments are simulated; no money is transferred and no tax authority is contacted. Do not use real taxpayer credentials or sensitive production data.

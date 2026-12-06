# Sales Tax Services

Offline-first Flutter taxpayer application for Android and iOS, backed by a device-local SQLite database. The visual identity uses the BRA green wordmark, Balochistan Revenue Authority name and official tagline, with the navy/green palette drawn from eBRA's public-facing materials.

## BRA visual identity and app status

The app bundles the supplied BRA logo artwork as transparent full-wordmark and symbol-only PNG assets, so the branding remains visible without an internet connection. The app is an independent prototype and does not imply BRA endorsement or official integration. The app is an independent offline prototype, not an official BRA application, is not endorsed by BRA, and does not connect to the eBRA portal.

Brand references: https://ebra.com.pk/ and https://www.psw.gov.pk/our-partners (BRA partner logo).

## Implemented modules
- BSTS-01 step-by-step taxpayer registration and local sign-in
- Local taxpayer profile editing
- Dashboard with taxpayer status, return count, outstanding amount and notice count
- Sales tax return preparation, calculation, draft saving and submission
- Separate BSTS-03 filing paths: Easy Filing (question-and-answer), 1 Click Filing (dedicated tax-template flow), and Manual Filing (numbered BSTS-03 lines)
- Six-stage return wizard with explicit Back / Next navigation, progress indicator, step-by-step draft autosave, and ability to reopen and continue saved drafts
- Reduced-rate / fixed-amount tax templates are available only in the separate 1 Click Filing path; they do not alter Easy Filing or Manual Filing
- Return history, detail view and PDF export/share
- Challan generation from submitted returns, challan detail view and PDF export/share
- Simulated payment methods and local payment history
- Notices with read/resolved status
- Demo-only Active/Blocked status switch for testing
- Separate local administrator/staff sign-in with a drawer-style staff workspace
- Staff tools to issue local notices, view all returns, view payments and search payment references
- Year-selectable taxpayer filing mega register, including historical years from 2018 onward, with not-filed, nil-filed, filed-unpaid and locally-paid indicators
- Administrator tools to view staff users, all taxpayers and month-on-month revenue / taxpayer tax-dip monitoring

## Interface and staff workspace

The app uses a restrained navy and revenue-green palette with a soft green-grey page background, outlined form controls, bordered cards and a dark navigation bar. The taxpayer BSTS-03 workflow begins by asking the user to choose one filing mode. Easy Filing, 1 Click Filing and Manual Filing are separate paths and are not combined in a shared toggle-based form.

Each return stage can be saved locally as a draft. Drafts are keyed to taxpayer and tax period, updated as the user progresses, and can be reopened from return history to continue editing. The final action stores the return as a local submitted demonstration record only.

The staff drawer provides Overview, Return mega register, All returns, Issue notices, Payments and Search payments. Administrators additionally have Users, Taxpayers and Revenue monitoring. The mega register can select historical years from 2018 onward. Revenue monitoring compares adjacent months where both submitted-return records exist; it flags any reported month-on-month decline and does not treat missing filing months as zero revenue.

All staff and administrator functions operate on the same device-local SQLite data. Notices are local records, payment records are simulated, and revenue charts are based on locally saved returns. None of these screens are connected to BRA or a bank.

## Taxpayer master particulars and correction requests

Taxpayer identity and registration particulars used by BSTS-03 are read from the app's taxpayer master record. The filing wizard displays these fields as locked values; the taxpayer can change only return-specific fields such as the tax period and return type. Saved draft data cannot overwrite the registered taxpayer identity or service classification.

The taxpayer profile is read-only. A taxpayer who needs to correct registered details must submit the Particular Update Form, enter the proposed new values and provide a reason. Requests are stored with a reference number and Pending status. Staff can review and approve or reject them from the Particular Update Requests workspace. Approval updates the app's local taxpayer register; it does not change an official BRA/eBRA record.

**Integration limitation:** this repository currently has no authenticated BRA/eBRA taxpayer-lookup or registration-amendment API. "System record" in this prototype therefore means the app's local SQLite taxpayer register, not a live BRA record. Live authority verification and updates require an authorised BRA integration and credentials. The app must not present locally stored registration details as BRA-verified.

## Official BRA registration form

The sign-up process now uses the Government of Balochistan / Balochistan Revenue Authority **BSTS-01 Taxpayer Registration Form**, prescribed under the Balochistan Sales Tax on Services Rules, 2018 (Section 25, Rules 05/162).

Official source: https://www.ebra.com.pk/storage/uploads/downloads/1715240007.pdf

The mobile registration wizard divides the form into six steps: application and authorization; taxpayer identity; services and registered address; representative and contact particulars; directors / partners, activities, branches and bank accounts; and declaration. Repeating details can be added or removed as list entries. The form data is retained in the local SQLite taxpayer profile.

The portal email and password are app-only sign-in credentials. This app does not connect to BRA, submit BSTS-01, obtain an official BNTN, issue a registration certificate, or capture a legally binding signature. The issuing-officer section is authority-only and is not editable by the applicant. Use the official BRA portal / prescribed process for actual registration.

## Official BRA taxpayer de-registration form

The taxpayer dashboard includes an **Apply for taxpayer deregistration** service based on the official BRA **BSTS-02 Taxpayer De-Registration Form**, prescribed under Section 29 and Rule 11/163 of the Balochistan Sales Tax on Services Rules, 2018.

Official form: https://www.ebra.com.pk/storage/uploads/downloads/1715240024.pdf

The application pre-fills available registry details from the local taxpayer profile and captures the BNTN/NTN/FTN, token number, taxpayer type/status, identity and address, one or more de-registration grounds, relevant explanatory details, supporting-document references, and applicant declaration. Applications are stored in a taxpayer-specific SQLite table and can be reviewed from the dashboard service.

This is an offline application record only. It does not transmit the form or attachments to BRA, cancel a registration, or constitute BRA approval. Supporting evidence is currently described by the applicant rather than uploaded as files; signatures and official stamps are not digitally captured. The taxpayer must complete the official BRA process for an effective de-registration.

## Official BRA return template

The return-entry workflow follows the Government of Balochistan / Balochistan Revenue Authority BSTS-03 Sales Tax on Services Return (Balochistan Sales Tax on Services Rules, 2018). It includes the taxpayer registry, the 30 numbered main-return fields, and local entry sections for Annexures A–E (domestic purchases, imports, domestic sales, exports, and capital goods / fixed assets).

Official source template: https://www.ebra.com.pk/storage/uploads/downloads/1715240041.pdf

The offline PDF export includes the BSTS-03 heading, registry, numbered computation and annexure pages. Annexure capture is currently a prototype common transaction-detail layout, not a field-for-field replica of every BRA annexure column. The return now includes an **Easy mode • tax templates** selector based on the reduced-rate and specific-rate provisions in the supplied consolidated Balochistan Sales Tax on Services Act, 2015 (amended through the Balochistan Finance Act 2026). For example, the medical-practitioner template (tariff heading 9815.1000) calculates the higher of Rs. 3,000 per month or 2% of gross service receipts and places the calculated amount on output-tax line 11. Templates also cover selected medical diagnostic and consultancy services; restaurants; software/IT and call centres; beauty/POS and health/fitness centres; standalone laundry and cable TV; rent-a-car; tour/recruitment agents; property rental; money exchange; commission and corporate-law services; janitorial and construction cases; plus per-event marriage-hall, per-goods-declaration customs-agent and per-air-ticket travel-agent calculations. Special conditions (such as POS integration, government-funded work or an electronic election) require an explicit eligibility confirmation. The selected template, tariff heading, gross receipts, calculation, tax amount and legal basis are saved with the return and printed in its PDF. Easy mode is optional; manual entry remains available.

These are guided presets, not a substitute for determining the correct tariff classification or legal eligibility. The Act contains other fixed/per-event/per-case treatments and notifications that are not yet represented as automatic templates. The app does not verify POS integration, government funding, elections, exemptions or BRA approvals. Verify the current Act, schedules, notifications and taxpayer facts before filing.

## Official BRA PSID and BSTS-04 payment process

Under Rules 16 and 17 of the Balochistan Sales Tax on Services Rules, 2018, the taxpayer prepares the return and annexures, verifies the return using the authorised PIN, and then uses the e-payment action. The BRA computerized system automatically generates the prescribed BSTS-04 payment challan with its PSID. The taxpayer pays through NBP or another designated bank/payment channel; the bank issues the CPR, which is entered against the return before final submission. The ordinary payment due date under Rule 17 is the 15th day of the month following the tax period, unless otherwise specified.

Official rule text: https://ebra.com.pk/storage/uploads/downloads/1715239876.pdf
Official BSTS-04 form (Rule 165): https://ebra.com.pk/storage/uploads/downloads/1715240057.pdf
Official eBRA portal: https://ebra.com.pk/

BRA's published taxpayer payment guide also describes the portal sequence: log in, open e-Payments → Sales Tax on Services, retrieve taxpayer particulars using FTN/NTN/BSTN, select the tax year, open the Sales Tax link under Create Payment Slip, enter payment details and payment instrument particulars, create and confirm the slip, then use the displayed PSID for payment at a designated NBP branch. The bank issues the CPR as proof of payment. This guide describes portal operations; it does not disclose a locally reproducible PSID algorithm.

Official BRA payment guide: https://www.ebra.com.pk/public/assets/pdfs/HOWTOPAYTAXES.pdf

**Important technical limitation:** the public rules and form specify the workflow and challan fields, but do not publish the PSID numbering algorithm, signing key, issuance endpoint/API contract, or payment-gateway credentials. A PSID is a server-issued payment identifier, not a value that can be safely reverse-engineered from the taxpayer number, period, or amount. This app therefore must not fabricate a PSID or barcode and must not present a local reference as payable.

The app's challan feature creates a clearly labelled LOCAL-DRAFT reference and a BSTS-04-layout preview for record keeping only. It shows the B02387 head of account and the rule-based due-date reference, but explicitly states that no PSID has been issued. The local reference is not accepted by banks and does not prove payment. Actual PSID generation, payment status, CPR reconciliation and final e-filing require an authorised BRA integration or the official eBRA portal. No private API, credential, or cryptographic format has been guessed.

## UN Central Product Classification (CPC)

The old HS-code/business-category input has been replaced by an easy-mode service selector in BSTS-01 registration and BSTS-03 return preparation. Taxpayers choose a broad service category, then a subcategory, and then the closest CPC code/description. The selected CPC version, category, subcategory, code and description are saved with the registration or return. Annexure entries now accept CPC codes; the service picker can suggest a service code, while a code can also be entered manually for goods transactions.

**Version note:** the UN Statistics Division catalogue does not list a CPC Version 1.2. It publishes CPC Version 1.1 as the earlier 2004 release, followed by CPC Version 2 and later versions. This app labels the catalogue as **UN CPC Version 1.1** and currently bundles a practical service-sector index of relevant subclasses, not the complete CPC master dataset covering all goods and services. Do not treat a suggested code as a legal BRA tax determination; confirm the applicable classification against the official CPC publication and BRA guidance.

Official UNSD structure download: https://unstats.un.org/unsd/classifications/Econ/Download/In%20Text/CPC_V1_1_english_structure.txt

Official CPC chronology and downloads: https://unstats.un.org/unsd/classifications/Econ/cpc

To fetch and normalize the **complete** official CPC 1.1 hierarchy (goods and services) into `assets/data/cpc_v1_1_full.json`, run `python3 scripts/import_cpc_v1_1.py` from the repository root. The picker automatically loads all five-digit service subclasses from this generated asset when it is present. Until the full import has been generated, it falls back to the bundled 214-code service-sector quick index. A separate `Import UN CPC 1.1 master catalog` GitHub Actions workflow is available through manual dispatch; it has not been run.

### Administrator-configured CPC tax rates

The administrator workspace includes a CPC tax-rate register. Administrators select a five-digit UN CPC service subclass and configure its applicable rate; the rate is stored by CPC code, not on an individual taxpayer record. When BSTS-03 loads the taxpayer's registered CPC code, the return retrieves that code's configured rate. Taxpayer-supplied legacy `taxRate` / `ratePercent` registration fields are not used as the authority for the rate.

A configured CPC rate below 15% disables input-tax claims and carry-forward in Professional Filing. Template Filing continues to apply the selected statutory template's own treatment and does not expose input-tax claims. Easy Filing asks only for purchase amounts and does not ask the taxpayer to calculate or enter input tax. The restriction is applied in return calculations as well as the input screens.

**Offline limitation:** CPC rate settings are stored in the device-local SQLite database, like the rest of this prototype. They apply to users and returns on that same device only; they do not synchronize to other phones or installations. Central administration and enforcement for all taxpayers requires a shared authenticated backend/API and server-side validation. Until that integration exists, do not treat local settings as an official BRA rate feed or centrally enforced rate schedule.

## Demonstration accounts
- Taxpayer: `demo@taxpayer.pk` / `Demo@123`
- Local administrator: `admin@taxpayer.pk` / `Admin@123`

The administrator account is seeded for local demonstration and forces a password change on first sign-in. Staff accounts also require a password change on first sign-in. The administrator account must not be used with real taxpayer data or in a production deployment. The staff register reads only the current device's SQLite database.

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
- Manual return mode does not infer a tax rate. Easy-mode templates calculate only the selected, explicitly described schedule treatment; they do not establish eligibility or cover every notification, exemption, fixed/per-case treatment or special rate.
- Taxpayer status, notices and registration numbers are not verified by a government authority.
- Payment is simulated and does not transfer money or generate a bank-confirmed receipt.
- PDF files are marked as offline demonstration documents and are not official returns or valid bank challans.
- Local password hashing is for this prototype only. Production use requires secure credential storage, server-side authorization, audit logging, encryption and verified tax/payment integrations.
- Do not enter real taxpayer secrets or production financial data.

## CI
The GitHub Actions workflow is manual-only while development continues. It runs Flutter analysis and widget tests, builds an Android release APK, and compiles the iOS release target without code signing when dispatched.


## Important independence and connectivity notice

This repository contains an independent, offline-first taxpayer-services prototype. It is **not developed, operated, endorsed, sponsored, or authorised by the Balochistan Revenue Authority (BRA)** or the Government of Balochistan.

The app is **not connected to the official eBRA website or BRA systems**. Registration details, returns, notices, challans, taxpayer statuses, and payment records are stored or simulated locally for demonstration and are not transmitted to BRA. A locally generated PDF or displayed status is not an official filing, assessment, challan, receipt, or confirmation of payment.

For official services, users must visit [https://ebra.com.pk/](https://ebra.com.pk/). Always verify current forms, rates, deadlines, and filing requirements with BRA before relying on a calculation or document.


### CPC-specific Annexure-C output tax

Every Annexure-C service sale must carry its own five-digit UN CPC service subclass. The return applies that code's administrator-configured rate to that row's taxable value; a CPC code without an override uses 15%. Different service codes in the same return are calculated independently. Administrators may configure only rates below or above 15%; 15% is the system default and cannot be saved as an override. Easy Mode displays an explicit notice that input-tax claims require Regular Return Mode.


### Officer taxpayer profiles and annual return archives

Administrators can search the local taxpayer register by NTN, name, business name, email, or phone and open a taxpayer profile. Profiles show each month of the selected year and distinguish a missing return, a draft-only period, a submitted nil return, and a filed return. The annual PDF and XLSX archive includes a 12-month status summary, return records, and separate combined sheets/sections for Annexures A through E. Months without a return are explicitly marked as not filed; submitted nil returns are explicitly marked as nil and are not treated as missing. Exports are generated from this device's local prototype database and are not official BRA records.

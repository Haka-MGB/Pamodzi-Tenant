# Pamodzi Tenant App

A Flutter app for tenants deployed at [pamodzi-tenant.vercel.app](https://pamodzi-tenant.vercel.app), using the Pamodzi landlord backend at [pamodzi-pms.vercel.app](https://pamodzi-pms.vercel.app). Tenants connect to their landlord with a short code, then track rent, submit payments, report repairs, and read notifications — all from their phone.

---

## What it does

| Feature | Description |
|---|---|
| **Account** | Register with name, email, phone, and password. Email verification is required before sign-in. |
| **Connect** | Type or scan the 8-character code the landlord sends. The landlord approves and assigns a unit. |
| **Multiple tenancies** | One account can hold several active or past connections (e.g. a house and a shop). Switch between them from the app bar. |
| **Dashboard** | Rent card showing amount owed, confirmed and pending payments for the month, and arrears. |
| **Payments** | Submit a part or full payment with method, rent month, and transaction ID. Attach proof (JPEG, PNG, or WebP, max 5 MB). Download a PDF receipt once the landlord confirms. |
| **Repairs** | Report a problem with category, title, description, and priority. Attach a photo. Track status through Open → In progress → Resolved. |
| **Notifications** | In-app alerts from the landlord. Unread count shown as a badge. |
| **Past tenancies** | Ended connections become read-only: records are visible but payment and repair submission are disabled. |
| **Profile** | Edit name, email, and phone. Change password. |

---

## Architecture

```
lib/
├── main.dart                   App entry point and MaterialApp setup
├── models/models.dart          Plain Dart data classes (Tenant, Payment, Issue, …)
├── repositories/
│   └── tenant_repository.dart  Single data layer — all API calls go here
├── services/
│   ├── api_service.dart        HTTP client with Bearer token, timeout, and error handling
│   └── token_store.dart        Secure storage for the JWT (flutter_secure_storage)
├── viewmodels/
│   ├── session_viewmodel.dart  Sign-in / sign-out state, shared across the app
│   ├── loaders.dart            Generic async loader (AccountViewModel, Loader<T>)
│   └── validators.dart        Amount parsing, transaction ID and code validation
├── screens/
│   ├── account_gate.dart       Post-login router: connect screen or home
│   ├── home_shell.dart         Bottom nav, app bar, refresh, tenancy switcher
│   ├── dashboard_tab.dart      Rent card, arrears, quick actions, recent items
│   ├── payments.dart           Payment list, submit form, detail, PDF receipt
│   ├── maintenance.dart        Repair list, issue form, photo upload
│   ├── connect_screen.dart     Enter / scan landlord code, list pending requests
│   ├── scan_screen.dart        QR scanner (mobile only)
│   ├── account_tabs.dart       Notifications tab, profile tab, account settings
│   └── lease_screen.dart       Lease details and documents
└── widgets/common.dart         Shared widgets (AppCard, RowCard, Notice, …)
```

The app talks exclusively to the backend API at the URL compiled in at build time (`API_URL`). It never touches Supabase directly.

---

## Backend

The backend is a Next.js app deployed on Vercel. The tenant-facing routes all live under `/api/tenant/`.

| Method | Path | What it does |
|---|---|---|
| POST | `/api/tenant/register` | Create account |
| POST | `/api/tenant/login` | Sign in, receive JWT |
| GET | `/api/tenant/me` | Account profile and all connections |
| POST | `/api/tenant/connect` | Submit a connection request with a landlord code |
| GET | `/api/tenant/links/:id` | Full tenancy data (payments, issues, documents, summary) |
| POST | `/api/tenant/links/:id/payments` | Submit a payment |
| POST | `/api/tenant/links/:id/payments/:pid/proof` | Upload payment proof image |
| POST | `/api/tenant/links/:id/issues` | Report a repair issue |
| POST | `/api/tenant/links/:id/issues/:iid/photo` | Upload issue photo |
| PATCH | `/api/tenant/notifications/:id` | Mark a notification read |
| PATCH | `/api/tenant/profile` | Update name, email, phone |
| PATCH | `/api/tenant/password` | Change password |
| POST | `/api/tenant/password/forgot` | Request a password reset |
| POST | `/api/tenant/verification/resend` | Resend email verification |

The database schema for tenant support is in [`backend/tenant_tables.sql`](backend/tenant_tables.sql). It adds four tables (`tenant_accounts`, `landlord_codes`, `tenant_links`, `tenant_payment_txns`) without touching any existing landlord tables. All tables use Row Level Security with no public grants — the server accesses them only via the `service_role` key.

---

## Running locally

### Prerequisites

- Flutter 3.4 or later (`flutter --version`)
- An Android emulator, physical device, or Chrome

### 1. Clone and install dependencies

```bash
git clone https://github.com/Haka-MGB/Pamodzi-Tenant.git
cd Pamodzi-Tenant
flutter pub get
```

### 2. Generate platform files

**Android:**
```bash
flutter create . --platforms=android --org zm.pamodzi --project-name pamodzi_tenant
```

**Web (Chrome):**
```bash
flutter create . --platforms=web --org zm.pamodzi --project-name pamodzi_tenant
```

### 3. Run

Point the app at a backend. The API URL is compiled in at build time.

**Android emulator** (using the deployed backend):
```bash
flutter run --dart-define-from-file=app.env
```

**Android emulator** (local backend on port 3000):
```bash
flutter run --dart-define=API_URL=http://10.0.2.2:3000
```

**Chrome:**
```bash
flutter run -d chrome --dart-define-from-file=app.env
```

`app.env` is pre-configured to point Android builds at the live landlord API (`https://pamodzi-pms.vercel.app`). The tenant web app at `https://pamodzi-tenant.vercel.app` uses a same-origin API proxy, so browser requests never depend on landlord-server CORS or cross-origin redirects.

> **Note:** QR code scanning (`mobile_scanner`) does not work on web. All other features work in Chrome.

### 4. Run tests

```bash
flutter test
```

---

## Building a release APK

**Without a local Flutter install:** open GitHub Actions → **Build APK** → **Run workflow**, paste your deployed HTTPS backend URL, then download the APK from the run artifacts.

**With Flutter installed:**

1. Add the `INTERNET` permission to `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   ```
2. Build:
   ```bash
   flutter build apk --dart-define-from-file=app.env
   ```
   The APK is at `build/app/outputs/flutter-apk/app-release.apk`.

---

## Configuration

`app.env` holds the only build-time setting the app needs:

```env
API_URL=https://pamodzi-pms.vercel.app
```

This file is compiled into the app binary, so anyone who decompiles the APK can read it. **Never put secrets here.** Supabase keys and the session secret live only on the server.

---

## Security model

- Tenant JWTs are separate from landlord session cookies. Neither is accepted on the other's routes.
- Every API request verifies that the requested link belongs to the authenticated tenant account.
- Ended connections allow reads only — no payment submission or issue reporting.
- Duplicate transaction IDs are rejected at the database level.
- Rate limits on register, login, and connect apply across serverless instances.
- The server never trusts tenant or owner IDs sent by the app; it derives them from the verified token.

---

## Dependencies

| Package | Purpose |
|---|---|
| `http` | HTTP client |
| `http_parser` | MIME type handling for file uploads |
| `flutter_secure_storage` | Encrypted JWT storage |
| `mobile_scanner` | QR code scanner (Android/iOS) |
| `image_picker` | Pick photos for payment proof and repair issues |
| `pdf` + `printing` | Generate and share PDF payment receipts |
| `url_launcher` | Open WhatsApp, SMS, and email links |

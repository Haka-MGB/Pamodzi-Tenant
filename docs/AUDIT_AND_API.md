# Pamodzi Tenant — current architecture, features and verification

## Current architecture

The Flutter app in this repository uses the Pamodzi landlord portal as its only
backend: https://github.com/Haka-MGB/Pamodzi. The active tenant integration
backend is maintained in the landlord repository. The app must not connect
directly to Supabase and must never contain a service-role key.

- Landlord authentication: existing signed landlord session cookie.
- Tenant authentication: separate signed `tn.` bearer token, seven-day expiry.
- Tenant data model: landlord → property → unit → tenant, with a tenant account
  linked to the landlord's existing tenant record after approval.
- One tenant account can have multiple landlord/tenancy links.
- Ended links are read-only and expose only records dated before the end time.

## Implemented tenant features

### Accounts
- Registration and sign-in.
- Email verification using a one-time link.
- Forgot-password email and password reset.
- Signed-in profile and password changes, including resending verification for a pending email change.
- Secure token storage and sign-out.

### Connections
- Enter landlord connection code or scan QR.
- Pending request, landlord approval/rejection, and ended read-only tenancy.
- Multiple landlords supported without mixing tenant records.

### Payments
- Submit rent payment for landlord confirmation.
- Attach payment proof image to a pending payment.
- See confirmed, pending and rejected payment status, including rejection reason.
- View a PDF receipt for a confirmed payment.
- See arrears and configured late-fee estimates.

### Maintenance
- Submit repair requests.
- Attach repair photos.
- Track open, in-progress and resolved status updates.

### Notifications
- In-app notifications for connection decisions, payment confirmation/rejection,
  repair updates, document uploads and configured rent reminders.
- Rent reminders are generated when the tenancy is loaded and the configured
  due date is within three days or has passed. They are not push notifications
  or scheduled emails.

### Tenancy documents
- Landlord uploads private PDF lease documents.
- Tenant receives an in-app alert and opens a short-lived signed document link.

## Backend API contract

All tenant routes are under `/api/tenant` and require the tenant bearer token
except registration, login, forgot-password, email verification and password
reset.

| Route | Purpose |
|---|---|
| POST /register, /login | Create account and sign in |
| GET /me | Account and tenancy links |
| POST /connect | Request a landlord connection |
| GET /links/:id | Tenancy, payments, repairs, documents and rent summary |
| POST /links/:id/payments | Submit a payment |
| POST /links/:id/payments/:paymentId/proof | Attach payment proof |
| POST /links/:id/issues | Submit a repair request |
| POST /links/:id/issues/:issueId/photo | Attach repair photo |
| GET /notifications | Tenant notification inbox |
| PATCH /notifications/:id | Mark a notification read |
| PATCH /profile | Update name, phone or pending email change |
| POST /verification/resend | Resend a pending email-change verification link |
| PATCH /password | Change password |
| POST /password/forgot | Request password reset |
| GET /verify-email | Verify email link |
| GET, POST /password/reset | Display and complete password reset |

## Required deployment configuration

The landlord backend requires the existing Supabase URL and server-only service
role key. Email verification and password reset also require:
- `PAMODZI_APP_URL` set to the canonical HTTPS landlord deployment URL.
- `RESEND_API_KEY`
- `PAMODZI_EMAIL_FROM` using a sender address verified with Resend.

Apply `scripts/tenant-app-tables.sql` first if the tenant integration tables are
not present, then review and apply
`scripts/tenant-features-2026-12.sql` to a backed-up database. The migration
creates private storage buckets for tenant uploads and lease documents.

## Known limitations and safeguards

- Tenant proof/photo uploads are images in the Flutter app; the payment API
  also accepts PDF proof from other supported clients.
- Rent due dates and late fees are not assumed. A landlord must configure them.
- Late fees are estimates displayed to tenants; the system does not deduct or
  charge money automatically.
- Rent reminders are in-app and created on tenancy load; no background scheduler,
  push delivery or scheduled email is configured.
- Email delivery depends on valid Resend configuration and a verified sender.
- Historical tenant records can still be deleted by existing landlord delete
  operations. Archival/retention protection remains a separate hardening task.

## Verification status

The current feature branch is under implementation and its GitHub Actions
checks are the source of truth for code validation. Do not treat a written test
case or a successful static check as proof of an end-to-end Supabase workflow.

Before production:
- Pass landlord lint, typecheck, tests and production build.
- Pass Flutter analyze, widget tests and Android build.
- Apply migrations to a disposable Supabase project and verify idempotency.
- Verify email delivery, account reset, private uploads and signed-URL expiry.
- Test cross-landlord isolation, rejected payments, rent-fee boundaries,
  notification deduplication and ended-tenancy read-only behaviour.

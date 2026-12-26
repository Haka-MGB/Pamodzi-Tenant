# Audit, API contract and gaps

## Branches (reviewed 25 Dec 2026)
- `main`: current code. Needs security cleanup before use.
- `api-validation-fixes`: one unmerged commit. Same cleanup needed.
- `security/hardening-2026-12`: unmerged, most complete. Includes security fixes.
- Deployed version: unknown.

## Existing backend
Cookie sessions for landlords only. Landlord > Property > Unit > Tenant; no House.
There are no tenant accounts or routes, so the app cannot work against it unchanged.

## Connecting a tenant
One code per landlord (text and QR) > tenant account asks to connect > landlord
approves and picks the tenant record > connected > later "ended" (read only).

## Proposed API (in `backend/`, not applied)
Tenant routes use `Authorization: Bearer <token>`; landlord routes use the cookie.

| Route | Request | Response |
|---|---|---|
| POST /api/tenant/register | name, email, phone, password | token |
| POST /api/tenant/login | email, password | token (7 days) |
| GET /api/tenant/me | | account, links[id, status, landlord, unit, property] |
| POST /api/tenant/connect | code | success (pending) |
| GET /api/tenant/links/:id | | readOnly, summary, tenant, payments, issues |
| POST /api/tenant/links/:id/payments | amount, method, period, transactionId | success; pending |
| POST /api/tenant/links/:id/issues | title, description, category, priority | success |
| GET /api/landlord/code | | code |
| POST /api/landlord/code | | new code |
| GET /api/tenant-links | | links with account details |
| PATCH /api/tenant-links/:id | action, tenantId | success |

Errors are `{ "error": "..." }`. 401 signs the app out.
Database: four new tables in `backend/tenant_tables.sql`.

## Still missing
| Feature | Needed |
|---|---|
| Forgot password, email verification | email service and routes |
| Notifications (including "you were approved") | tenant recipient, writers, route |
| Profile and password changes | update routes |
| Payment proof, repair photos | private storage, upload route |
| Rejecting payments | status, reason, landlord action |
| Arrears, late fees | charge records and due-date rules |
| Lease document, PDF receipts | storage and generation |

## Known limits
- Deleting a tenant record removes its payments, including the read-only history.
- Rate limits are per server instance.
- A transaction ID stays reserved even if the landlord deletes that payment.
- Emails are not verified, so check the request details before approving.

## Verification
Backend: TypeScript check against the hardening branch. SQL: loads twice on the
existing schema in an in-memory Postgres. Flutter: not compiled or tested.
Routes: never run against a database.

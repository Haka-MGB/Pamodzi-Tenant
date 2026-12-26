# Prompt for your coding agent

Give it this repo and paste everything below.

---

Add tenant support to the Pamodzi landlord app (Next.js + Supabase) so the
Flutter tenant app can connect. The repo https://github.com/Haka-MGB/Pamodzi-Tenant has draft API routes and SQL in
backend/, and the contract in docs/AUDIT_AND_API.md. Review the draft
critically; don't just copy it.

HOW CONNECTING WORKS
Pamodzi serves many landlords and many tenants.
- Each landlord has one code, shown as text and as a QR code.
- The landlord sends it by WhatsApp, SMS or email.
- A tenant creates their own account with email and password, then scans or
  types the code. That only creates a request.
- The landlord approves it by choosing which of their tenant records (unit) it
  belongs to, or rejects it.
- One account can hold several tenancies (for example a house and a shop, with
  the same or different landlords).
- After move-out the landlord ends the connection. The tenant keeps read-only
  access to records from before that date.
- Tenants cannot search for landlords.

RULES
- New branch from security/hardening-2026-12. First tell me whether it builds
  and which branch is deployed.
- Show me your plan before writing code.
- Don't merge, deploy or run SQL on the live database without my approval.
- Never print or commit secrets. The service_role key stays on the server.
  Flutter talks only to our API.
- Don't change existing landlord behaviour except as listed here.

DATABASE
- A migration for: tenant_accounts, landlord_codes, tenant_links,
  tenant_payment_txns (see backend/tenant_tables.sql). Server access only.

API (keep paths and field names exactly; the app depends on them)
- Tenant (Bearer token): POST /api/tenant/register, POST /api/tenant/login,
  GET /api/tenant/me, POST /api/tenant/connect, GET /api/tenant/links/:id,
  POST /api/tenant/links/:id/payments, POST /api/tenant/links/:id/issues
- Landlord (existing cookie session): GET and POST /api/landlord/code,
  GET /api/tenant-links, PATCH /api/tenant-links/:id
  {action: "approve" | "reject" | "end", tenantId}

SECURITY
- Existing scrypt helper for passwords. Tenant tokens are separate from
  landlord sessions, signed and expiring. Neither works on the other's routes.
- Every tenant request checks that the link belongs to that account and is
  approved (or ended, for reading only). Never trust tenant or owner IDs sent
  by the app.
- A landlord can only see and decide requests made with their own code, and
  only attach their own tenant records.
- Tenant payments are always pending until the landlord confirms them, and
  only pending payments can be confirmed.
- Rate limits for register, login and connect must work across serverless
  instances.
- Keep the same-origin check on landlord routes. Tenant routes use Bearer
  tokens and must accept the mobile app.

LANDLORD SCREENS
- "Invite tenants": my code, a QR image containing just the code, and Copy,
  WhatsApp (https://wa.me/?text=), SMS and email buttons with the message
  filled in. A "New code" button with a warning that the old one stops working.
  Offer "Send code" after adding a tenant.
- "Connection requests": name, email, phone and date; pick the tenant record;
  Approve or Reject.
- On a connected tenant: "End connection", with a confirmation.
- Check that tenant payments and repair requests appear in the existing screens.

ALSO REPORT (don't change yet)
- Deleting a tenant or property cascades to payment history, which would also
  remove the tenant's read-only records. Propose archiving.
- Check whether logout signs out more than the current session.
- Propose email verification and "forgot password" for tenant accounts, and
  which email service it needs.

TESTS (show proof)
Wrong password; tampered or expired token; account A cannot open account B's
link; tenant token rejected on landlord routes; landlord A cannot act on
landlord B's requests; pending, rejected and ended links cannot submit
anything; duplicate transaction ID; old code fails after "New code"; existing
landlord login still works.

Finish with the changed files, the SQL to run, and anything not done.

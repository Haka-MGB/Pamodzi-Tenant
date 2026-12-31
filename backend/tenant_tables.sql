-- New tables only. No existing table is changed.
CREATE TABLE IF NOT EXISTS public.tenant_accounts (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  phone TEXT NOT NULL DEFAULT '',
  password_hash TEXT,
  clerk_user_id TEXT UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
-- One code per landlord. It only lets someone ASK to connect.
CREATE TABLE IF NOT EXISTS public.landlord_codes (
  owner_id TEXT PRIMARY KEY REFERENCES public.users(id) ON DELETE CASCADE,
  code TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS public.tenant_links (
  id TEXT PRIMARY KEY,
  account_id TEXT NOT NULL REFERENCES public.tenant_accounts(id) ON DELETE CASCADE,
  owner_id TEXT NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  tenant_id TEXT REFERENCES public.tenants(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','approved','rejected','ended')),
  requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  decided_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  CHECK (status NOT IN ('approved','ended') OR tenant_id IS NOT NULL)
);
CREATE UNIQUE INDEX IF NOT EXISTS tenant_links_one_pending ON public.tenant_links(account_id, owner_id) WHERE status = 'pending';
CREATE UNIQUE INDEX IF NOT EXISTS tenant_links_one_account_per_tenant ON public.tenant_links(tenant_id) WHERE status = 'approved';
-- Lets the database refuse a repeated transaction ID, even for simultaneous requests.
CREATE TABLE IF NOT EXISTS public.tenant_payment_txns (
  owner_id TEXT NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  txn TEXT NOT NULL,
  PRIMARY KEY (owner_id, txn)
);
-- Server only: RLS on with no policies, and no public grants.
ALTER TABLE public.tenant_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.landlord_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_links ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_payment_txns ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tenant_accounts, public.landlord_codes, public.tenant_links, public.tenant_payment_txns FROM anon, authenticated;
GRANT ALL ON public.tenant_accounts, public.landlord_codes, public.tenant_links, public.tenant_payment_txns TO service_role;

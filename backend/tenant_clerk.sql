ALTER TABLE public.tenant_accounts
  ALTER COLUMN password_hash DROP NOT NULL,
  ADD COLUMN IF NOT EXISTS clerk_user_id TEXT;

CREATE UNIQUE INDEX IF NOT EXISTS tenant_accounts_one_clerk_user
  ON public.tenant_accounts(clerk_user_id)
  WHERE clerk_user_id IS NOT NULL;

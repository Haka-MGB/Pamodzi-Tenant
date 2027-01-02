-- Tenant onboarding: general landlord-code requests and existing-tenant invitations.
-- A new tenant may not have supplied optional demographic details at approval.
-- Keep the existing tenant form validation, but permit an unknown sex value in
-- the database instead of making automatic approval fail on an empty value.
ALTER TABLE public.tenants DROP CONSTRAINT IF EXISTS tenants_sex_check;
ALTER TABLE public.tenants ADD CONSTRAINT tenants_sex_check
  CHECK (sex IN ('male', 'female') OR sex = '');
ALTER TABLE public.tenant_links
  ADD COLUMN IF NOT EXISTS request_type TEXT NOT NULL DEFAULT 'existing',
  ADD COLUMN IF NOT EXISTS requested_property_id TEXT,
  ADD COLUMN IF NOT EXISTS requested_unit_id TEXT,
  ADD COLUMN IF NOT EXISTS invitation_id TEXT;

DO $$ BEGIN
  ALTER TABLE public.tenant_links ADD CONSTRAINT tenant_links_request_type_check
    CHECK (request_type IN ('general', 'invitation', 'existing'));
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

CREATE TABLE IF NOT EXISTS public.tenant_invitations (
  id TEXT PRIMARY KEY,
  owner_id TEXT NOT NULL REFERENCES public.users(id) ON DELETE CASCADE,
  tenant_id TEXT NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  revoked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS tenant_invitations_owner_tenant_idx
  ON public.tenant_invitations(owner_id, tenant_id);
ALTER TABLE public.tenant_invitations
  ADD COLUMN IF NOT EXISTS used_at TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS tenant_links_invitation_unique
  ON public.tenant_links(invitation_id) WHERE invitation_id IS NOT NULL;

ALTER TABLE public.tenant_invitations ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.tenant_invitations FROM anon, authenticated;
GRANT ALL ON public.tenant_invitations TO service_role;

-- Approval is transactional: create the landlord tenant record only for a general
-- request, then assign the vacant unit and activate the link in the same transaction.
CREATE OR REPLACE FUNCTION public.approve_tenant_connection(p_link_id TEXT, p_owner_id TEXT)
RETURNS TABLE(tenant_id TEXT, property_id TEXT, unit_name TEXT)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_link public.tenant_links%ROWTYPE;
  v_account public.tenant_accounts%ROWTYPE;
  v_unit public.units%ROWTYPE;
  v_property public.properties%ROWTYPE;
  v_tenant_id TEXT;
  v_start DATE := CURRENT_DATE;
BEGIN
  SELECT * INTO v_link FROM public.tenant_links
    WHERE id = p_link_id AND owner_id = p_owner_id AND status = 'pending'
    FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'REQUEST_NOT_PENDING'; END IF;

  IF v_link.tenant_id IS NOT NULL THEN
    SELECT * INTO v_tenant_id FROM (SELECT id FROM public.tenants
      WHERE id = v_link.tenant_id AND owner_id = p_owner_id) t;
    IF v_tenant_id IS NULL THEN RAISE EXCEPTION 'TENANT_NOT_FOUND'; END IF;
    UPDATE public.tenant_links SET status='approved', decided_at=NOW()
      WHERE id=p_link_id;
    RETURN QUERY SELECT v_tenant_id, NULL::TEXT, NULL::TEXT;
    RETURN;
  END IF;

  IF v_link.request_type <> 'general' OR v_link.requested_unit_id IS NULL THEN
    RAISE EXCEPTION 'UNIT_SELECTION_REQUIRED';
  END IF;

  SELECT * INTO v_account FROM public.tenant_accounts WHERE id=v_link.account_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'ACCOUNT_NOT_FOUND'; END IF;
  SELECT * INTO v_unit FROM public.units
    WHERE id=v_link.requested_unit_id AND owner_id=p_owner_id
      AND property_id=v_link.requested_property_id AND tenant_id IS NULL AND status='vacant'
    FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'UNIT_NO_LONGER_AVAILABLE'; END IF;
  SELECT * INTO v_property FROM public.properties
    WHERE id=v_unit.property_id AND owner_id=p_owner_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'PROPERTY_NOT_FOUND'; END IF;

  v_tenant_id := 'tenant_' || gen_random_uuid()::TEXT;
  INSERT INTO public.tenants
    (id, owner_id, name, initials, unit, property_id, property_name, rent,
     lease_start, lease_end, status, email, phone, nrc, sex, created_at, updated_at)
  VALUES
    (v_tenant_id, p_owner_id, v_account.name,
     UPPER(LEFT(regexp_replace(v_account.name, '\s+', '', 'g'), 2)),
     v_unit.unit_name, v_unit.property_id, v_property.name, v_unit.rent_amount,
     v_start, (v_start + INTERVAL '1 year')::DATE, 'active',
     v_account.email, v_account.phone, '', '', NOW(), NOW());

  UPDATE public.units SET tenant_id=v_tenant_id, status='occupied', updated_at=NOW()
    WHERE id=v_unit.id AND owner_id=p_owner_id AND tenant_id IS NULL;
  IF NOT FOUND THEN RAISE EXCEPTION 'UNIT_NO_LONGER_AVAILABLE'; END IF;

  UPDATE public.tenant_links SET tenant_id=v_tenant_id, status='approved', decided_at=NOW()
    WHERE id=p_link_id;
  UPDATE public.properties SET
    occupied_units=(SELECT COUNT(*) FROM public.units WHERE property_id=v_property.id AND owner_id=p_owner_id AND tenant_id IS NOT NULL),
    monthly_revenue=(SELECT COALESCE(SUM(t.rent), 0) FROM public.units u JOIN public.tenants t ON t.id=u.tenant_id
      WHERE u.property_id=v_property.id AND u.owner_id=p_owner_id),
    updated_at=NOW()
    WHERE id=v_property.id AND owner_id=p_owner_id;

  RETURN QUERY SELECT v_tenant_id, v_property.id, v_unit.unit_name;
END;
$$;
REVOKE ALL ON FUNCTION public.approve_tenant_connection(TEXT,TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.approve_tenant_connection(TEXT,TEXT) TO service_role;

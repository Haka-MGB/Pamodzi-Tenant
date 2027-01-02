import crypto from 'crypto'
import type { NextRequest } from 'next/server'
import { fail, ok, readJson } from '@/lib/server/http'
import { rateLimit } from '@/lib/server/rate-limit'
import { cleanCode, db, requireAccount } from '@/lib/server/tenant'

// Resolve a general landlord code to available units only. No tenant information is exposed.
export async function GET(request: NextRequest) {
  const account = await requireAccount(request)
  if (!account) return fail('Please sign in again.', 401)
  const code = cleanCode(new URL(request.url).searchParams.get('code'))
  const s = await db()
  const { data: landlord } = await s.from('landlord_codes').select('owner_id').eq('code', code).maybeSingle()
  if (!landlord) return fail('That code is not valid. Ask your landlord for the current one.', 404)
  const { data: units, error } = await s.from('units')
    .select('id, property_id, unit_name, unit_number, rent_amount, properties!units_property_id_fkey(name, location)')
    .eq('owner_id', landlord.owner_id).is('tenant_id', null).eq('status', 'vacant')
    .order('property_id').order('unit_name')
  if (error) return fail('Unable to load available units.', 500)
  return ok({ units: (units ?? []).map((u: any) => ({
    id: u.id, propertyId: u.property_id, unit: u.unit_name,
    unitNumber: u.unit_number, rent: u.rent_amount,
    property: u.properties?.name ?? '', location: u.properties?.location ?? '',
  })) })
}

export async function POST(request: NextRequest) {
  const account = await requireAccount(request)
  if (!account) return fail('Please sign in again.', 401)
  if (!rateLimit(`tenant-connect:${account.id}`, 5, 60_000)) return fail('Too many attempts. Try again shortly.', 429)
  const body = await readJson<{ code?: unknown; unitId?: unknown }>(request)
  const code = cleanCode(body?.code)
  const unitId = typeof body?.unitId === 'string' ? body.unitId.trim() : ''
  if (!unitId) return fail('Select an available property and unit.')
  const s = await db()
  const { data: landlord } = await s.from('landlord_codes').select('owner_id').eq('code', code).maybeSingle()
  if (!landlord) return fail('That code is not valid. Ask your landlord for the current one.', 404)
  const { data: unit } = await s.from('units').select('id, property_id')
    .eq('id', unitId).eq('owner_id', landlord.owner_id).is('tenant_id', null).eq('status', 'vacant').maybeSingle()
  if (!unit) return fail('That unit is no longer available. Refresh the list and choose another.', 409)
  const { error } = await s.from('tenant_links').insert({
    id: `tl_${crypto.randomUUID()}`, account_id: account.id, owner_id: landlord.owner_id,
    request_type: 'general', requested_property_id: unit.property_id, requested_unit_id: unit.id,
  })
  if (error) return error.code === '23505' ? fail('You already have a request waiting for this landlord.', 409) : fail('Unable to send the request.', 500)
  return ok({ success: true }, { status: 201 })
}

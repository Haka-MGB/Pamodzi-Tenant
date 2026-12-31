import crypto from 'crypto'
import type { NextRequest } from 'next/server'
import { getSessionSecret } from './config'
import { getSupabaseClient } from './supabase'

const TTL = 60 * 60 * 24 * 7

// The new tables are not in the generated Database types.
export async function db(): Promise<any> {
  return getSupabaseClient()
}

const sign = (v: string) => crypto.createHmac('sha256', getSessionSecret()).update(v).digest('base64url')
const version = (hash: string) => sign(`v.${hash}`).slice(0, 16)

// Three parts starting "tn", so landlord session checks always reject it.
export function createTenantToken(accountId: string, hash: string | null, clerkUserId?: string) {
  const body = Buffer.from(JSON.stringify({
    accountId,
    v: version(hash ?? clerkUserId ?? ''),
    exp: Math.floor(Date.now() / 1000) + TTL,
  })).toString('base64url')
  return `tn.${body}.${sign(`tn.${body}`)}`
}

export async function requireAccount(request: NextRequest) {
  const [kind, body, sig] = (request.headers.get('authorization') ?? '').replace(/^Bearer /, '').split('.')
  if (kind !== 'tn' || !body || !sig) return null
  const expected = Buffer.from(sign(`tn.${body}`))
  const actual = Buffer.from(sig)
  if (actual.length !== expected.length || !crypto.timingSafeEqual(actual, expected)) return null
  const p = JSON.parse(Buffer.from(body, 'base64url').toString('utf8'))
  if (p.exp < Date.now() / 1000) return null
  const s = await db()
  const { data: a } = await s.from('tenant_accounts').select('id, name, email, phone, password_hash, clerk_user_id').eq('id', p.accountId).maybeSingle()
  return a && version(a.password_hash ?? a.clerk_user_id ?? '') === p.v ? a : null
}

// A link is only usable by its own account, and only after approval.
export async function findLink(accountId: string, linkId: string) {
  const s = await db()
  const { data: link } = await s.from('tenant_links').select('*').eq('id', linkId).eq('account_id', accountId)
    .in('status', ['approved', 'ended']).maybeSingle()
  if (!link) return null
  const { data: tenant } = await s.from('tenants').select('*').eq('id', link.tenant_id).eq('owner_id', link.owner_id).maybeSingle()
  return tenant ? { link, tenant } : null
}

// No 0/O or 1/I, so codes are easy to type.
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
export const newCode = () => Array.from({ length: 8 }, () => ALPHABET[crypto.randomInt(ALPHABET.length)]).join('')
export const cleanCode = (v: unknown) => (typeof v === 'string' ? v.toUpperCase().replace(/[^A-Z0-9]/g, '') : '')

export const today = () => new Date().toLocaleDateString('en-CA', { timeZone: 'Africa/Lusaka' })

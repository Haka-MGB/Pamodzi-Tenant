import crypto from 'crypto'
import type { NextRequest } from 'next/server'
import { fail, ok, readJson } from '@/lib/server/http'
import { createTenantToken, db } from '@/lib/server/tenant'

const splitBase64Url = (value: string) => value.replace(/-/g, '+').replace(/_/g, '/')

function clerkIssuer() {
  const explicit = process.env.CLERK_FRONTEND_API
  if (explicit) return explicit.replace(/\/$/, '')
  const publishableKey = process.env.CLERK_PUBLISHABLE_KEY
  if (!publishableKey) throw new Error('Clerk is not configured.')
  const encoded = publishableKey.split('_').slice(2).join('_').split('$')[0]
  const frontendApi = Buffer.from(splitBase64Url(encoded), 'base64').toString('utf8')
  if (!frontendApi) throw new Error('Invalid Clerk publishable key.')
  return `https://${frontendApi.replace(/\$$/, '')}`
}

async function clerkKeys(issuer: string) {
  const response = await fetch(`${issuer}/.well-known/jwks.json`)
  if (!response.ok) throw new Error('Unable to load Clerk keys.')
  return response.json() as Promise<{ keys: Array<any> }>
}

function verifyClerkToken(token: string) {
  const parts = token.split('.')
  if (parts.length !== 3) throw new Error('Invalid Clerk token.')
  const header = JSON.parse(Buffer.from(splitBase64Url(parts[0]), 'base64').toString('utf8'))
  const payload = JSON.parse(Buffer.from(splitBase64Url(parts[1]), 'base64').toString('utf8'))
  if (header.alg !== 'RS256' || typeof payload.sub !== 'string' || typeof payload.iss !== 'string') {
    throw new Error('Invalid Clerk token.')
  }
  if (payload.iss !== clerkIssuer()) throw new Error('Invalid Clerk issuer.')
  if (payload.exp < Math.floor(Date.now() / 1000)) throw new Error('Expired Clerk token.')
  return { header, payload }
}

async function verifySignature(token: string, header: any, payload: any) {
  const { keys } = await clerkKeys(payload.iss)
  const jwk = keys.find((key) => key.kid === header.kid)
  if (!jwk) throw new Error('Unknown Clerk signing key.')
  const publicKey = crypto.createPublicKey({ key: jwk, format: 'jwk' })
  const parts = token.split('.')
  const valid = crypto.verify(
    'RSA-SHA256',
    Buffer.from(`${parts[0]}.${parts[1]}`),
    publicKey,
    Buffer.from(splitBase64Url(parts[2]), 'base64'),
  )
  if (!valid) throw new Error('Invalid Clerk token signature.')
}

async function clerkUser(userId: string) {
  const secret = process.env.CLERK_SECRET_KEY
  if (!secret) throw new Error('Clerk is not configured.')
  const response = await fetch(`https://api.clerk.com/v1/users/${encodeURIComponent(userId)}`, {
    headers: { Authorization: `Bearer ${secret}` },
  })
  if (!response.ok) throw new Error('Unable to load Clerk user.')
  return response.json() as Promise<any>
}

export async function POST(request: NextRequest) {
  const body = await readJson<Record<string, unknown>>(request)
  const clerkToken = typeof body?.clerkToken === 'string' ? body.clerkToken : ''
  if (!clerkToken) return fail('A Clerk session is required.')

  try {
    const { header, payload } = verifyClerkToken(clerkToken)
    await verifySignature(clerkToken, header, payload)
    const user = await clerkUser(payload.sub)
    const email = user.email_addresses?.find((item: any) => item.id === user.primary_email_address_id)?.email_address
      ?? user.email_addresses?.[0]?.email_address
    if (typeof email !== 'string' || email.length === 0) return fail('The Clerk account needs an email address.')

    const name = [user.first_name, user.last_name].filter(Boolean).join(' ').trim()
      || user.username
      || email
    const phone = user.phone_numbers?.find((item: any) => item.id === user.primary_phone_number_id)?.phone_number
      ?? ''
    const s = await db()
    const { data: byClerk } = await s.from('tenant_accounts').select('*').eq('clerk_user_id', payload.sub).maybeSingle()
    const { data: byEmail } = byClerk
      ? { data: null }
      : await s.from('tenant_accounts').select('*').eq('email', email).maybeSingle()
    const account = byClerk ?? byEmail

    if (account) {
      const { error } = await s.from('tenant_accounts').update({
        clerk_user_id: payload.sub,
        name,
        phone,
      }).eq('id', account.id)
      if (error) throw error
      return ok({ token: createTenantToken(account.id, account.password_hash ?? null, payload.sub) })
    }

    const id = `ta_${crypto.randomUUID()}`
    const { error } = await s.from('tenant_accounts').insert({
      id,
      name,
      email,
      phone,
      password_hash: null,
      clerk_user_id: payload.sub,
    })
    if (error) throw error
    return ok({ token: createTenantToken(id, null, payload.sub) })
  } catch (_) {
    return fail('Unable to verify the Clerk session.', 401)
  }
}

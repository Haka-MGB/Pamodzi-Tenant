import { auth } from '@clerk/nextjs/server'
import { NextResponse } from 'next/server'

const landlordApi = 'https://pamodzi-pms.vercel.app'

export async function GET() {
  const { getToken } = await auth()
  const clerkToken = await getToken()
  if (!clerkToken) {
    return NextResponse.json({ error: 'Not signed in.' }, { status: 401 })
  }

  const response = await fetch(`${landlordApi}/api/tenant/clerk/exchange`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ clerkToken }),
  })
  const body = await response.json().catch(() => ({}))
  if (!response.ok) {
    return NextResponse.json(body, { status: response.status })
  }
  return NextResponse.json(body)
}

import { SignOutButton } from '@clerk/nextjs'

export default function SignOutPage() {
  return (
    <main style={{ minHeight: '100vh', display: 'grid', placeItems: 'center' }}>
      <SignOutButton redirectUrl="/">
        <button type="button">Sign out</button>
      </SignOutButton>
    </main>
  )
}

# Pamodzi tenant app: setup and test

Flutter app at the root. `backend/` proposed new files (no existing file is edited).
`docs/` API contract. `AGENT_PROMPT.md` hands the landlord side to your agent.

## 0. First
Check your secrets are up to date and not stored in any repository.

## 1. Backend and landlord screens
Give your agent this repo and `AGENT_PROMPT.md`. Review its work, then run the
SQL (a test project is best) and deploy. The draft has no landlord screens.

## 2. Build the app
No computer setup: use this repo,
open Actions > Build APK > Run workflow, enter your deployed https
URL, then download the APK to your phone.

With Flutter installed, in the repo root:

    flutter create . --platforms=android --org zm.pamodzi --project-name pamodzi_tenant
    flutter test
    flutter run --dart-define=API_URL=http://10.0.2.2:3000   # Android emulator

For a release APK, add the INTERNET permission to AndroidManifest.xml.

The server address is set in `app.env`. With Flutter installed you can use
`flutter run --dart-define-from-file=app.env`.

## 3. Test checklist
- Create a tenant account; enter the landlord's code; status is "Waiting".
- Approve on the landlord site, choosing a unit; refresh the app.
- Scan the QR with a second account and reject it: it sees nothing.
- Submit a part payment: pending. Confirm it: shows as confirmed.
- Submit the same transaction ID again: refused.
- Report a problem; change its status; refresh.
- Connect a second unit; switch views; records must not mix.
- End a connection: read-only, no pay or report buttons.

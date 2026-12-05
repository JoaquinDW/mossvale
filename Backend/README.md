# Mossvale backend (Neon)

The optional account and cloud save. The game never needs it: signed out or offline it plays exactly the same.

| Piece | What it is |
| --- | --- |
| **Neon Auth** (managed Better Auth) | Sign-in with a 6-digit code sent by email (`/email-otp/send-verification-otp`, `/sign-in/email-otp`). Users and sessions live in the `neon_auth` schema. |
| **Postgres** | `cloud_saves`: one row per player (`db/001_cloud_saves.sql`). The farm is stored as the exact JSON the app writes locally. |
| **Neon Function `cloud`** | `src/cloud.ts` (Hono). Every `/v1` route verifies the Neon Auth JWT against the branch JWKS; the user id comes only from the token. |

Project `lucky-tooth-46516159` (aws-us-east-2), branch `production`. Linked in `.neon`; secrets in `.env.local` (both git-ignored).

## API

| Route | |
| --- | --- |
| `GET /v1/save` | The player's cloud save, or 404. |
| `PUT /v1/save` | `{ playerId, totalActions, savedAt, appVersion, data, force? }`. A copy with less progress than the cloud one is refused with **409** and the cloud summary, so the app asks the player; `force: true` replaces it. Max 2 MB. |
| `GET /v1/me` | `{ userId, admin }`: admins (rows in `admins`) get the in-app developer tools in any build. |
| `DELETE /v1/account` | Deletes the cloud save and the Neon Auth user (sessions go with it). Apple requires in-app account deletion. |

## How the app signs in

1. `POST {auth}/email-otp/send-verification-otp` `{ email, type: "sign-in" }`
2. `POST {auth}/sign-in/email-otp` `{ email, otp }` → a `__Secure-neon-auth.session_token` cookie (7 days), kept in the Keychain.
3. `GET {auth}/token` with that cookie → a 15-minute JWT, sent to the function as `Authorization: Bearer`.

Auth calls send `Origin: <the cloud function's origin>`, registered as a trusted domain (`neon neon-auth domain list`).
The URLs reach the app through `MV_AUTH_URL` / `MV_CLOUD_URL` in `Config/Brand.xcconfig`; leave them empty to ship without accounts.

## Commands

```bash
npm install
npm run build     # typecheck
npm run migrate   # apply db/*.sql once each
npm run deploy    # neon deploy --env .env.local
npm run e2e       # two throwaway users against the deployed branch: auth, isolation, conflict, deletion
```

## Before launch

- **Custom SMTP** for the sign-in emails (the shared sender is for development): https://neon.com/docs/auth/production-checklist.md
- Turn off localhost as a trusted origin: `neon neon-auth domain allow-localhost disable`.
- Optionally a custom domain for the function (then add it as a trusted domain and update `MV_CLOUD_URL`).

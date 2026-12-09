# Deployment and credentials checklist

## Architecture

- Frontend: Cloudflare Pages (static site, repository root as build output).
- Auth/database: Supabase Auth + PostgreSQL + RLS.
- Server-side actions: Supabase Edge Functions.
- Payment adapter in this build: Flutterwave, UGX.

## Before deploying

1. Back up the existing Supabase database.
2. Check which migrations have already been applied. This repository previously had migrations 002–025 but did not include the original core migration 001. A reconstructed, idempotent foundation file is now included for fresh installations. **Do not blindly rerun migrations on an existing database.**
3. If the existing project already has the core `profiles`, `schools`, `school_memberships`, `school_settings`, `private.is_school_member`, `private.is_school_admin` and `create_school(text)` objects, do not rerun migration 001. Apply only migrations that are not already applied; migration 026 is the new feature expansion.
4. Apply missing migrations in numeric order, including 002a/002b between 002 and 003, through 026.
5. Review the SQL against the live schema before production execution. In particular, compare the reconstructed migration 001 with the actual existing core schema.

## Frontend configuration

`js/config.js` contains the Supabase project URL and a publishable key from the supplied project. A Supabase publishable/anon key is intended for browser use and must be protected by RLS. Never put a service-role key in this file.

Set the final Cloudflare Pages domain in Supabase Auth URL Configuration:

- Site URL: the production Cloudflare Pages domain.
- Redirect URLs: production domain and the exact preview/development URLs used.

## Deploy Edge Functions

Deploy these functions from the repository root using the Supabase CLI:

```bash
supabase functions deploy parent-invite
supabase functions deploy teacher-invite
supabase functions deploy marksheet-ocr
supabase functions deploy soma-ai
supabase functions deploy payment-checkout
supabase functions deploy payment-webhook --no-verify-jwt
```

Set server secrets only in Supabase:

```bash
supabase secrets set SUPABASE_URL="..."
supabase secrets set SUPABASE_ANON_KEY="..."
supabase secrets set SUPABASE_SERVICE_ROLE_KEY="..."
supabase secrets set GOOGLE_VISION_API_KEY="..."
supabase secrets set OPENAI_API_KEY="..."
supabase secrets set SOMA_AI_MODEL="gpt-4.1-mini"
supabase secrets set FLW_SECRET_KEY="..."
supabase secrets set FLW_SECRET_HASH="..."
supabase secrets set PAYMENT_REDIRECT_URL="https://YOUR-DOMAIN/payment-return"
supabase secrets set SOMA_PRO_PRICE_UGX="..."
supabase secrets set SOMA_ENTERPRISE_PRICE_UGX="..."
```

Use real values only in the Supabase secret store. Never commit them to GitHub. The amounts above are intentionally blank placeholders: decide and approve plan pricing before setting them.

## Flutterwave setup

1. Create a Flutterwave merchant account and obtain test credentials first.
2. Set the test secret key and webhook secret hash as Edge Function secrets.
3. Register the deployed `payment-webhook` URL in the Flutterwave dashboard.
4. Use the exact callback URL in `PAYMENT_REDIRECT_URL`.
5. Test successful, failed, cancelled, duplicate and mismatched-amount webhook events in test mode.
6. Only after those tests pass should live credentials be added.

The checkout function creates a pending payment record and returns Flutterwave's hosted checkout link. A successful verified payment activates a 30-day entitlement. Automatic recurring billing, proration, refunds and cancellation automation are not implemented in this adapter. The webhook independently verifies the transaction with Flutterwave before activating a subscription. This code is an integration adapter, not proof that merchant credentials or payment sandbox tests have been completed.

## AI and OCR setup

- Soma AI: set `OPENAI_API_KEY` and optionally `SOMA_AI_MODEL`. The function verifies the caller's school membership and sends aggregate marks only; it does not send names or admission numbers.
- OCR: set `GOOGLE_VISION_API_KEY`. OCR returns extracted text for review. It never imports marks automatically.

## Cloudflare Pages

- Connect the GitHub repository.
- Framework preset: None / Static HTML.
- Build command: leave empty.
- Build output directory: `/` (repository root).
- Ensure `index.html`, `css/`, `js/`, `assets/`, `manifest.webmanifest` and `sw.js` are published.

## Verification

Run `npm test` before each deployment. Then perform real device tests for registration, email confirmation, login, password reset, school creation, membership roles, CRUD, imports, attendance, assessment marks, report publication, parent access, Edge Function auth, payment sandbox and offline sync.

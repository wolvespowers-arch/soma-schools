# Security notes

- Browser code uses only the Supabase publishable/anon key.
- Service-role, payment, AI and OCR credentials are read only by Edge Functions from server environment variables.
- Sensitive operations (guardian invitations, teacher invitations, OCR, AI and paid checkout) require a valid Supabase user session and server-side school membership checks.
- Guardian links have no authenticated insert/delete policy. They are created by the verified server-side invitation function.
- Parent RPCs return only linked learner information and published report cards.
- Payment webhook validates the Flutterwave webhook hash and independently verifies the transaction with Flutterwave before updating subscription status.
- Attendance and mark entry use database RPCs that enforce school/class/teacher scope and status constraints.
- Static PWA caching is restricted to local shell assets. Authenticated API requests and dynamic data are not cached by the service worker.
- CSV/XLSX/DOCX imports remain subject to PostgreSQL constraints and RLS. Review imports before production use.

Security still requires live review of every RLS policy, function grant, storage policy (if storage is added), email invitation flow and webhook deployment before launch.

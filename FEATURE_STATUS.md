# Feature status and honest limitations

## Implemented in source

- School workspace dashboard with all modules linked from one feature centre.
- Academic calendar module retained from the original project.
- Student and teacher creation, listing and CSV export.
- Class and subject creation plus class-subject association.
- Teacher invitations and teacher membership linking through a server-side Edge Function.
- Teaching assignment creation.
- Assessment creation with subject selection and mark entry via `enter_assessment_mark`.
- Attendance session creation and attendance entry via protected database RPCs.
- Existing report-card review/publication UI connected to the workspace.
- Guardian invitations, secure guardian-to-student links and published report-card retrieval.
- Personal notices, school-wide notice records and mark-as-read.
- School profile and report branding update via the existing secure RPC.
- Audit event triggers for student, teacher, assessment, attendance and report-card changes.
- Student, teacher and marks imports from CSV, XLSX and DOCX tables; OCR text extraction for images.
- Offline attendance queue with server-side synchronisation and local notes.
- PWA install metadata and static shell caching.
- Subscription request records and a Flutterwave one-time checkout + verified webhook adapter (30-day entitlement, not recurring billing).
- Soma AI Edge Function that sends aggregate marks only, not student names or admission numbers.

## Requires configuration and live verification

- Parent/teacher invitation email delivery requires Supabase Auth email/SMTP settings.
- OCR requires `GOOGLE_VISION_API_KEY`.
- Soma AI requires `OPENAI_API_KEY` and `SOMA_AI_MODEL`.
- Flutterwave checkout requires its secret key, webhook hash, callback URL and plan prices.
- Payment webhook requires a public HTTPS endpoint registered in Flutterwave.
- Cloudflare Pages and Supabase redirect URLs must match the final production domain.
- RLS and all role combinations must be tested against the real Supabase project.

## Not claimed as complete

- Full offline mark entry and conflict-safe synchronisation. This build queues attendance only.
- Automatic conversion of OCR text into marks. OCR extracts text for human review; it does not save marks automatically.
- Native `.doc` import. DOCX tables are supported; use CSV/XLSX for other formats.
- Automated push/SMS/email notification delivery. The in-app notification records work; delivery providers are not configured.
- Multi-campus enterprise billing rules, refunds, proration, cancellation automation and tax handling.
- End-to-end browser testing against the live database and payment sandbox.

Do not describe the build as bug-free or production-certified until those live tests have been completed.

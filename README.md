# Soma Schools

Soma Schools is a school management and academic assessment platform for Ugandan nursery, primary and secondary schools. The web application is built as browser ES modules, hosted on Cloudflare Pages and backed by Supabase Auth + PostgreSQL + Row Level Security.

## Included in this build

- Supabase authentication and multi-school workspace foundation.
- Academic years, terms, classes, streams, subjects and class-subject mapping.
- Student and teacher records, staff invitations and teaching assignments.
- Assessment creation, subject selection, mark entry through protected database RPCs, and bulk mark imports.
- Attendance sessions and protected attendance entry RPCs.
- Report card review and publication UI from the existing report module.
- Guardian invitations, linked learner view and published report-card view.
- School notices, read status and school-level notification records.
- Free / Pro / Enterprise subscription records and Flutterwave checkout adapter.
- Soma AI Edge Function using aggregate marks only, with server-side provider credentials.
- Mark-sheet image OCR adapter using Google Cloud Vision, with manual review required.
- CSV, XLSX and DOCX table import, offline attendance queue, PWA shell caching and audit events.

## Important

The project cannot be considered production-ready until the SQL migrations are applied to the intended Supabase project, Edge Functions are deployed with secrets, email delivery and payment-provider callbacks are configured, and live end-to-end tests are completed. See `DEPLOYMENT.md` and `FEATURE_STATUS.md`.

Run local static verification with:

```bash
npm test
```

No Supabase service-role key, payment secret, AI key or OCR key belongs in browser code. Put those values in Supabase Edge Function secrets only.

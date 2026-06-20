# LAWNORA — FINAL DEPLOYMENT CHECKLIST
Build: **2026-06-12.2** · Stack: **Supabase (database + auth) + Netlify (hosting + SSL)**
Owner: Ruwan Weerasinghe · ABN 26 614 420 053 · lawnora.com.au

This is the condensed go-live guide. The full step-by-step walkthrough with screenshots-level detail is in `LAWNORA-SUPABASE-SETUP.md`.

---

## 1. DATABASE SETUP (one time)

**New Supabase project:** run `supabase-schema.sql` in SQL Editor → done (creates all 12 tables, security policies, photo storage, triggers).

**Existing project (built earlier):** run these in order — all are safe to re-run:
1. `supabase-fix.sql`
2. `supabase-fixes.sql`
3. `supabase-payroll-fixes.sql`  ← payroll columns (manual deductions, staff ABN, earnings adjustments, audit)
4. `supabase-hrm.sql`  ← Careers/HR module (vacancies, applications, interviews + applications storage bucket)
5. `supabase-cms.sql`  ← Website CMS (services, news, pricing, areas, whyUs, projects, contact + cms image bucket)
6. `supabase-booking-fields.sql`  ← adds size/condition/urgency/priority/quoteId etc. to bookings (fixes "Could not find the size column" error)
7. `supabase-quote-fields.sql`  ← adds adjustments/basePrice/discount/gst etc. to quotes (fixes "Could not find the adjustments column" error)

Then: Authentication → Providers → Email → turn **OFF** "Confirm email" (or customers must verify before first login).

## 2. ENVIRONMENT CONFIGURATION

Open `lawnora-supabase.js` (top of file) and paste your values from Supabase → Settings → API:
- `SUPABASE_URL` → your project URL
- `SUPABASE_ANON_KEY` → the anon/public key (safe for browsers; real security is enforced by Row Level Security in the database)

Never paste the `service_role` key into any website file.

## 3. DEPLOY TO NETLIFY (hosting + SSL)

1. Drag-drop the extracted `lawnora-deploy` folder onto https://app.netlify.com → instant deploy with free SSL.
2. Clean URLs are pre-configured in `netlify.toml`:
   `/` website · `/customer` · `/staff` · `/admin` · `/reset`
3. Custom domain: Netlify → Domain settings → add `lawnora.com.au` → follow the DNS instructions → SSL auto-provisions.
4. Back in Supabase → Authentication → URL Configuration:
   - Site URL: `https://lawnora.com.au` (or your netlify.app URL until the domain connects)
   - Redirect URLs: add `https://lawnora.com.au/reset`

## 4. CREATE YOUR ADMIN ACCOUNT

1. Register normally at `/customer` (signups are always created as customers, by design).
2. Supabase → Table Editor → `profiles` → your row → change `role` to `admin`.
3. Sign in at `/admin`. Create staff accounts from Admin → Staff (they get the `staff` role automatically).

## 5. GO-LIVE VERIFICATION (2 minutes)

- Sidebar bottom of every portal shows **BUILD 2026-06-12.2** (older = stale file/cache → Ctrl+F5).
- F12 → Console shows `sections: 13 · visible: 1` (admin) and **no red errors**.
- Make a test booking at `/customer` → approve at `/admin` → assign to staff → complete at `/staff` → invoice → mark paid → check Reports → Financial Summary updates.
- Print one invoice and one paysheet → confirm the "*Conditions apply" block and Staff ID/ABN appear.

## 6. DEMO PACKAGE (separate from production)

`lawnora-demo.zip` — three self-contained files, double-click to open, no server or login.
- Auto signed in: Demo Admin (Ruwan) / Demo Staff (Chamara Silva) / Demo Customer (Saman Perera)
- Includes sample customers, staff, bookings, quotes, invoices, payroll with deductions
- **Completely isolated:** runs on an in-memory database inside the file — it cannot touch live data, and a refresh resets it. Every screen carries the "DEMO MODE" badge.

## 7. BACKUP & RESTORE

**Backup (two layers):**
1. In-app: Admin → Backup → exports a complete JSON of every table. Do this weekly and before big changes.
2. Supabase: Dashboard → Database → Backups — daily automatic backups (paid plans add point-in-time recovery).

**Restore:**
- Catastrophic loss: create a fresh Supabase project → run `supabase-schema.sql` → re-import data from your JSON backup via Table Editor (CSV/JSON import per table) → paste the new URL/key into `lawnora-supabase.js` → redeploy.
- Single-table mistakes: Supabase SQL Editor lets you correct rows directly; the JSON backup is your reference.

## 8. SECURITY NOTES

- All data access is enforced by Postgres Row Level Security: customers see only their own records; staff see assigned work and their own payroll; only admins see everything.
- Signups can never self-assign elevated roles (server-side trigger forces `customer`).
- Security headers (X-Frame-Options, etc.) ship in `netlify.toml`.
- The job-photos bucket is private; images are served via short-lived signed URLs.

## 9. NOT INCLUDED (server-side phase — requires accounts)

Automatic email sending (invoices/receipts/quotes/paysheets), Stripe payments, SMS, Google Maps/Calendar. These need Supabase Edge Functions plus provider accounts (e.g. Resend, Stripe). Everything client-side is already staged for them. Ask Claude to walk you through this phase when ready — the email system is the recommended first step.

# LAWNORA — Complete Project Delivery & Deployment Guide

Production package for hosting on **Supabase** (database/auth) + **Netlify** (static hosting).

---

## 0. Honest status summary (read this first)

This is a **static front-end** (HTML + ES-module JavaScript) that talks directly to
Supabase from the browser. There is no separate Node/backend server to deploy — Supabase
*is* the backend (database, auth, storage, row-level security).

**What is verified and ready:**
- ✅ All HTML/JS files are syntax-clean (checked with Node's parser).
- ✅ Website, Customer/Staff/Admin portals, CMS, booking, quote, contact code all complete.
- ✅ All SQL migrations provided and idempotent (safe to re-run).
- ✅ Netlify config + redirects + docs included.

**What only YOU can complete (needs your private dashboards/credentials — no developer or AI can do these for you):**
- ⚙️ Running the SQL on YOUR Supabase project (creates the tables).
- ⚙️ Pasting YOUR Supabase URL + anon key into `lawnora-supabase.js`.
- ⚙️ Enabling Google OAuth (your Google Cloud credentials).
- ⚙️ Setting Site URL / redirect URLs in Supabase.

Until those four are done on your account, forms will show "setup needed" messages and
Google login will say "provider not enabled." That is expected and by design — the code
detects the missing setup and tells you what to do.

---

## 1. File manifest

### Website (deploy these to Netlify)
- `index.html` — public website (home, services, pricing, gallery, careers, news, contact + reviews)
- `lawnora-customer-portal.html` — customer portal (SPA)
- `lawnora-staff-portal.html` — staff portal (SPA)
- `lawnora-admin-portal.html` — admin portal + CMS (SPA)
- `lawnora-reset-password.html` — password reset page
- `lawnora-supabase.js` — shared data/auth module (PASTE YOUR KEYS HERE)
- `netlify.toml` — hosting config + clean-URL redirects
- icons/logos: `favicon-32.png`, `apple-touch-icon.png`, `icon-192.png`, `icon-512.png`, `lawnora-logo-icon.png`, `lawnora-logo-full.png`

### Database (run in Supabase SQL Editor)
- `supabase-schema.sql` — full fresh-install schema (tables, RLS, roles, the `my_role()` helper)
- `supabase-RUN-ALL-FIXES.sql` — **run this on existing databases**; creates request/contact tables + adds every column the app uses
- Individual migrations (already folded into RUN-ALL, kept for reference):
  `supabase-public-requests.sql`, `supabase-contact-messages.sql`, `supabase-booking-fields.sql`,
  `supabase-quote-fields.sql`, `supabase-service-fields.sql`, `supabase-size-pricing.sql`,
  `supabase-cms.sql`, `supabase-hrm.sql`, `supabase-payroll-fixes.sql`, `supabase-fix.sql`, `supabase-fixes.sql`

### Config & docs
- `.env.example` — environment/credential template
- `START-HERE-HOSTING-GUIDE.md` — simple 4-step quick start
- `LAWNORA-SUPABASE-SETUP.md` — Supabase setup detail
- `LAWNORA-DEPLOYMENT-CHECKLIST.md` — full checklist
- this file

### Demos (do NOT deploy — offline previews with fake data)
- `lawnora-customer-demo.html`, `lawnora-staff-demo.html`, `lawnora-admin-demo.html`

---

## 2. Deployment — 5 steps

### Step 1 — Database
Supabase → SQL Editor → New query → paste **all** of `supabase-RUN-ALL-FIXES.sql` → Run →
expect "Success. No rows returned."
(For a brand-new project with no tables at all, run `supabase-schema.sql` FIRST, then RUN-ALL-FIXES.)

### Step 2 — Keys
Supabase → Settings → API → copy **Project URL** + **anon public** key.
Open `lawnora-supabase.js`, replace `PASTE_SUPABASE_URL` and `PASTE_SUPABASE_ANON_KEY`.

⚠️ CRITICAL: the Project URL you paste here MUST be the same project where you ran the SQL
in Step 1. A mismatch is the #1 cause of "table missing" errors that persist after running SQL.

### Step 3 — Google OAuth (optional)
- Google Cloud Console → create OAuth Client ID (Web) → copy Client ID + Secret.
- Add authorized redirect: `https://YOUR-PROJECT-ID.supabase.co/auth/v1/callback`
- Supabase → Authentication → Providers → Google → toggle ON → paste Client ID + Secret → Save.

### Step 4 — Auth URLs
Supabase → Authentication → URL Configuration → set Site URL to your Netlify address;
add redirect URLs for your site + `/lawnora-reset-password.html`.

### Step 5 — Netlify
app.netlify.com → Add new site → Deploy manually → drag in the **Website** files from the
manifest above (NOT the .sql or -demo files). Netlify gives you a live URL. Put that URL
back into Supabase Site URL (Step 4).

---

## 3. Supabase configuration reference

- **Auth:** email/password built in; Google via provider toggle (Step 3).
- **Database:** PostgreSQL; schema in `supabase-schema.sql`.
- **Storage:** a `cms` bucket is referenced for image uploads. To enable direct file
  uploads: Supabase → Storage → New bucket → name `cms` → make it public. (Until then,
  CMS image fields accept image URLs.)
- **RLS:** enabled on all tables. Public can INSERT into `booking_requests` / `contact_messages`
  only; everything else is owner/admin-scoped via the `my_role()` function.
- **Roles:** stored in `profiles.role` = `customer` | `staff` | `admin`.
- **Make yourself admin:**
  ```sql
  update public.profiles set role='admin' where email='YOUR-EMAIL@example.com';
  ```

---

## 4. Testing checklist (run after Steps 1–5)

| Area | How to test |
|---|---|
| Website | Open site, navigate all sections |
| Contact/Quote form | Submit → admin → Bookings → "Website Quote Requests" + "Contact Info (Web)" |
| Customer portal | Register/login, request booking, view quotes/invoices |
| Admin portal | Login as admin, manage bookings/quotes/CMS |
| Google login | Click "Continue with Google" (after Step 3) |
| Pricing | Pricing page table + booking form live price |
| News/Careers | Learn More pages, careers listings |
| Mobile | Resize browser / open on phone |

---

## 5. Known limitations (server-side phase — not blockers for going live)

- **Automated email** (quote/booking confirmations): needs Supabase Edge Functions + email service.
- **Live Stripe card payments**: needs Stripe keys + Edge Functions. (Bank transfer works now.)
- **Direct image file upload**: needs the `cms` Storage bucket; URL entry works now.
- **Live Google reviews sync**: needs Google Places API key; manual entry works now.

These are clearly labelled in the UI and do not prevent deployment.

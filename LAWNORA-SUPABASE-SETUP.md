# Lawnora — Supabase Setup & Netlify Deployment

The system now runs on **Supabase** (Postgres database + Auth + Storage, with
Row Level Security) instead of Firebase. All portal functionality is unchanged.
This guide is self-contained — it replaces the old Firebase guides.

**Time:** ~30 minutes. **Cost:** free on Supabase's free tier + Netlify free tier.

---

## The files

**Pages**
- `lawnora-website.html` — public site (rename to `index.html` when deploying)
- `lawnora-customer-portal.html` — customer login + dashboard
- `lawnora-staff-portal.html` — crew app
- `lawnora-admin-portal.html` — owner dashboard (with Backup page)
- `lawnora-reset-password.html` — password reset portal
- `lawnora-auth-demo.html` — small backend test console

**Backend**
- `lawnora-supabase.js` — shared connection + all data functions (paste your keys here)
- `supabase-schema.sql` — tables, security (RLS), signup trigger, photo storage bucket

---

# STAGE 1 — Create the Supabase project

1. Go to https://supabase.com → **Start your project** → sign in (GitHub or email).
2. **New project** → name `lawnora` → set a strong database password (save it
   somewhere safe — you rarely need it, but don't lose it) → region
   **Sydney (ap-southeast-2)** → Create. Wait ~2 minutes while it provisions.

# STAGE 2 — Run the schema

1. Left menu → **SQL Editor** → **New query**.
2. Paste the ENTIRE contents of `supabase-schema.sql` → **Run**.
3. You should see "Success. No rows returned." This created all six tables,
   the security policies, the signup trigger, and the `job-photos` bucket.

# STAGE 3 — Auth settings

1. Left menu → **Authentication → Sign In / Up**. Email is enabled by default.
2. **Recommended for now:** turn OFF **"Confirm email"** so sign-ups work
   instantly. (Leave it on if you prefer — users then must click the
   confirmation email before they can sign in; the portals will tell them.)

# STAGE 4 — Paste your keys

1. Left menu → **Project Settings → API**.
2. Copy the **Project URL** and the **anon public** key.
3. Open `lawnora-supabase.js` and replace `PASTE_SUPABASE_URL` and
   `PASTE_SUPABASE_ANON_KEY` with your values. Save.

> The anon key is designed to be public — Row Level Security in the database
> is what protects the data, exactly like Firebase rules did. (If you later
> move to a build tool like Vite/Next.js, switch these to environment
> variables, e.g. `import.meta.env.VITE_SUPABASE_URL`, set in Netlify's
> dashboard. For plain HTML files there is no build step, so constants are
> the standard approach.)

# STAGE 5 — Verify locally

1. Put all the files in one folder. Terminal in that folder → `npx serve`
   (or VS Code Live Server). Open the printed `http://localhost...` URL —
   never open the files by double-clicking (`file://` blocks module imports).
2. Open `lawnora-auth-demo.html` → **Register** with a real email + 6+ char
   password → you should land signed-in → add a booking.
3. Supabase dashboard → **Table Editor**: you'll see rows in `profiles` and
   `bookings`. Backend confirmed working.

# STAGE 6 — Make yourself admin

1. Table Editor → **profiles** → find your row → edit the **role** cell:
   `customer` → `admin` → Save.
2. Sign out and back in. You can now use the admin portal. (Promote staff
   from inside the admin portal: Customers → the **→ Staff** button.)

# STAGE 7 — Deploy to Netlify

Easiest path (no terminal):
1. Rename `lawnora-website.html` to **`index.html`**.
2. Go to https://app.netlify.com → **Add new site → Deploy manually**.
3. Drag your whole project folder onto the page. Done — you get a live
   `https://....netlify.app` URL with HTTPS.

CLI path (repeatable):
```
npm install -g netlify-cli
netlify login
netlify deploy --prod --dir .
```

**After deploying:** Supabase → Authentication → **URL Configuration** → set
**Site URL** to your Netlify URL (this makes password-reset email links point
to your live site).

**Custom domain:** Netlify → Domain settings → add `lawnora.com.au` and follow
the DNS records. Free SSL included.

To update the live site later: drag the folder again (or `netlify deploy --prod --dir .`).

---

## How the pieces map (Firebase → Supabase)

| Before (Firebase) | Now (Supabase) |
|---|---|
| Firestore collections | Postgres tables (`profiles`, `bookings`, `invoices`, `expenses`, `timesheets`, `leave`) |
| `users` collection | `profiles` table (auto-created on signup by a trigger) |
| Security rules (`firestore.rules`) | Row Level Security policies (in `supabase-schema.sql`) |
| Firebase Auth | Supabase Auth (email/password + reset emails) |
| Firebase Storage | Supabase Storage (`job-photos` bucket, ready for the photo phase) |
| `lawnora-firebase.js` | `lawnora-supabase.js` (same function names — portals unchanged) |

## Roles

Three live roles: **customer**, **staff**, **admin** — enforced in the database
by RLS, not just the front end. Signups are always customers; the admin portal
promotes/demotes. (Your spec's six-role model — Super Admin, Office Manager,
Team Leader, etc. — layers on top of this later by extending the `role` check
and policies; the structure is ready for it.)

## Test the full loop

1. Register THREE accounts: you, a staff tester, a customer tester.
2. Make yourself `admin` (Stage 6). In the admin portal, promote the staff
   tester with **→ Staff**.
3. As the customer: book a service with extras.
4. As admin: **Approve** the booking → **Assign** it to the staff tester.
5. As staff: clock in → start the job → complete it with notes.
6. As admin/customer: see it completed; create an invoice; mark it paid;
   download a full backup from the Backup page.

## What's next (each its own phase, on top of this backend)
- Payments (Stripe), SMS (Twilio), email sending
- Photo upload (storage bucket + `uploadJobPhoto()` helper are already in place)
- Maps/GPS, Google Calendar, AI quoting — via Supabase Edge Functions
- PDF/Excel report exports

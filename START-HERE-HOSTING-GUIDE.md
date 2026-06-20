# Lawnora — Hosting Guide (Start Here)

This is everything you need to put Lawnora online. Follow the 4 steps in order.
Total time: about 15 minutes.

---

## STEP 1 — Fix your database (run ONE SQL file)

This clears every "Could not find the column…" error and creates the tables the
website needs (booking requests, contact messages, quotes, services).

1. Go to **https://supabase.com** and open your Lawnora project.
2. In the left menu, click **SQL Editor**.
3. Click **+ New query**.
4. Open the file **`supabase-RUN-ALL-FIXES.sql`** (in this package), copy ALL of it,
   paste it into the editor.
5. Click **Run** (bottom-right).
6. Wait for **"Success. No rows returned."**

✅ Done. Your database now has every table and column the app uses.
(This file is 100% safe to run again any time — it only adds what's missing.)

---

## STEP 2 — Put your Supabase keys into the app

The app needs your project's web address and public key to talk to the database.

1. In Supabase, go to **Settings → API**.
2. Copy the **Project URL** (looks like `https://abcdxyz.supabase.co`).
3. Copy the **anon public** key (a long string under "Project API keys").
4. Open the file **`lawnora-supabase.js`** in a text editor.
5. Near the top you'll see two placeholders:
   - `PASTE_SUPABASE_URL`  → replace with your Project URL
   - `PASTE_SUPABASE_ANON_KEY` → replace with your anon public key
6. Save the file.

⚠️ The anon public key is safe to put in the website — it's designed to be public.
Do NOT use the "service_role" key here.

---

## STEP 3 — Turn on Google login (optional, only if you want it)

Skip this if you don't need "Sign in with Google".

1. In Supabase: **Authentication → Providers → Google → enable it.**
2. You'll need a Google OAuth Client ID + Secret from Google Cloud Console
   (Google walks you through this).
3. Also under **Authentication → URL Configuration**, set your **Site URL** to your
   live website address (you'll get this in Step 4).

---

## STEP 4 — Put the website online (Netlify — free, drag & drop)

1. Go to **https://app.netlify.com** and sign up / log in (free).
2. On the dashboard, find the **"Add new site" → "Deploy manually"** area
   (a drag-and-drop box that says "Drag and drop your site folder here").
3. Select ALL the website files in this package and drag them in together:
   - `index.html`
   - `lawnora-customer-portal.html`
   - `lawnora-staff-portal.html`
   - `lawnora-admin-portal.html`
   - `lawnora-reset-password.html`
   - `lawnora-supabase.js`  ← the one you edited in Step 2
   - `netlify.toml`
   - all the `.png` icon/logo files
   (You do NOT need to upload the `.sql` files or the `-demo.html` files — those
    aren't part of the live website.)
4. Netlify gives you a live address like `https://your-site-name.netlify.app`.
5. Go back to Supabase → **Authentication → URL Configuration** and paste that
   address as your **Site URL** (and add `/lawnora-reset-password.html` as a
   redirect URL if you want password resets to work).

✅ Your site is now LIVE.

---

## Quick test (make sure it all works)

1. Open your live `index.html` → scroll to **Contact** → fill in name + phone →
   **Send My Request**. It should say "Request Sent ✓".
2. Open the **admin portal** (`/lawnora-admin-portal.html`) → log in →
   **Bookings** → your request appears under "Website Quote Requests", and
   **Contact Info (Web)** shows the message.
3. If the admin shows nothing, your admin account may not be tagged as admin.
   In Supabase SQL Editor run (use your real email):
   ```sql
   update public.profiles set role = 'admin' where email = 'YOUR-EMAIL@example.com';
   ```

---

## What still needs extra setup later (not required to go live)

These work as on-screen features but need a paid/extra service to fully activate:
- **Automatic emails** (quote/booking confirmations) → needs Supabase Edge Functions + an email service (Resend/SendGrid).
- **Live Stripe card payments** → needs Stripe keys + Edge Functions. (Bank transfer works now.)
- **Direct image file uploads** in the CMS → needs a Supabase Storage bucket.
  (For now, image fields take an image URL.)
- **Live Google reviews sync** → needs the Google Places API key.

Everything else — bookings, quotes, the website, all 4 portals — works once Steps 1–4 are done.

---

Questions? The full technical checklist is in `LAWNORA-DEPLOYMENT-CHECKLIST.md`.

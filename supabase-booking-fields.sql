-- ============================================================
-- LAWNORA — add missing booking columns (fixes:
-- "Could not find the 'size' column of 'bookings' in the schema cache")
-- Safe to re-run. Run this in Supabase → SQL Editor.
-- ============================================================

alter table public.bookings add column if not exists size text;                 -- Small | Medium | Large
alter table public.bookings add column if not exists condition text;            -- Easy | Medium | Hard
alter table public.bookings add column if not exists urgency text;              -- Normal | Urgent
alter table public.bookings add column if not exists priority text;             -- Low | Medium | High (from Create Job)
alter table public.bookings add column if not exists "quoteId" uuid;            -- links a job back to its quote
alter table public.bookings add column if not exists "jobId" uuid;              -- optional cross-link
alter table public.bookings add column if not exists "isQuoteRequest" boolean default false; -- customer "Request a Quote"
alter table public.bookings add column if not exists phone text;                -- staff-entered booking phone
alter table public.bookings add column if not exists "requestedByStaff" text;   -- who logged a walk-up booking

-- Tell PostgREST to refresh its schema cache so the new columns are visible immediately
notify pgrst, 'reload schema';

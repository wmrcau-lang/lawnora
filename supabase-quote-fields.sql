-- ============================================================
-- LAWNORA — add missing quote columns (fixes:
-- "Could not find the 'adjustments' column of 'quotes' in the schema cache")
-- Safe to re-run. Run this in Supabase → SQL Editor.
-- ============================================================

alter table public.quotes add column if not exists "bookingId"  uuid;        -- links a quote to its source booking
alter table public.quotes add column if not exists "basePrice"  numeric;      -- pricing engine base
alter table public.quotes add column if not exists adjustments  jsonb default '[]'::jsonb;  -- itemised breakdown
alter table public.quotes add column if not exists "autoTotal"  numeric;      -- auto-calculated total before override
alter table public.quotes add column if not exists discount     numeric default 0;
alter table public.quotes add column if not exists gst          numeric default 0;
alter table public.quotes add column if not exists "lastSentAt" timestamptz;  -- resend tracking
alter table public.quotes add column if not exists "resendCount" int default 0;
alter table public.quotes add column if not exists "jobId"      uuid;         -- job created from accepted quote

-- Refresh PostgREST schema cache so the new columns are visible immediately
notify pgrst, 'reload schema';

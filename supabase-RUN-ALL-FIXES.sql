-- ============================================================
-- LAWNORA — RUN-ALL FIXES (one file, run once in Supabase SQL Editor)
-- Creates the website-requests table and adds every missing column.
-- 100% safe to re-run: only adds what's missing, never deletes data.
-- ============================================================

-- ---------- 1. Website booking/quote requests table ----------
create table if not exists public.booking_requests (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  phone       text,
  email       text,
  service     text,
  frequency   text,
  notes       text,
  address     text,
  "preferredDate" date,
  "preferredTime" text,
  status      text default 'new',     -- new | contacted | converted | archived
  source      text default 'website',
  created_at  timestamptz default now()
);
alter table public.booking_requests enable row level security;

drop policy if exists breq_insert on public.booking_requests;
create policy breq_insert on public.booking_requests for insert with check (true);      -- anyone can submit
drop policy if exists breq_admin_read on public.booking_requests;
create policy breq_admin_read on public.booking_requests for select using (public.my_role() = 'admin');
drop policy if exists breq_admin_write on public.booking_requests;
create policy breq_admin_write on public.booking_requests for update using (public.my_role() = 'admin');
drop policy if exists breq_admin_del on public.booking_requests;
create policy breq_admin_del on public.booking_requests for delete using (public.my_role() = 'admin');

-- ---------- 2. Missing booking columns (fixes "size column" error) ----------
alter table public.bookings add column if not exists size text;
alter table public.bookings add column if not exists condition text;
alter table public.bookings add column if not exists urgency text;
alter table public.bookings add column if not exists priority text;
alter table public.bookings add column if not exists "quoteId" uuid;
alter table public.bookings add column if not exists "jobId" uuid;
alter table public.bookings add column if not exists "isQuoteRequest" boolean default false;
alter table public.bookings add column if not exists phone text;
alter table public.bookings add column if not exists "requestedByStaff" text;

-- ---------- 3. Missing quote columns (fixes "adjustments column" error) ----------
alter table public.quotes add column if not exists "bookingId" uuid;
alter table public.quotes add column if not exists "basePrice" numeric;
alter table public.quotes add column if not exists adjustments jsonb default '[]'::jsonb;
alter table public.quotes add column if not exists "autoTotal" numeric;
alter table public.quotes add column if not exists discount numeric default 0;
alter table public.quotes add column if not exists gst numeric default 0;
alter table public.quotes add column if not exists "lastSentAt" timestamptz;
alter table public.quotes add column if not exists "resendCount" int default 0;
alter table public.quotes add column if not exists "jobId" uuid;


-- ---------- 5. Service detail / CMS columns ----------
alter table public.services add column if not exists image text;
alter table public.services add column if not exists benefits jsonb default '[]'::jsonb;
alter table public.services add column if not exists features jsonb default '[]'::jsonb;
alter table public.services add column if not exists gallery jsonb default '[]'::jsonb;
alter table public.services add column if not exists slug text;
alter table public.services add column if not exists "seoTitle" text;
alter table public.services add column if not exists "seoDesc" text;
alter table public.services add column if not exists sort int default 0;

-- ---------- 6. Contact form messages ----------

create table if not exists public.contact_messages (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  email       text,
  phone       text,
  subject     text,
  message     text,
  status      text default 'new',        -- new | in_progress | completed
  notes       text,                       -- internal admin notes
  replies     jsonb default '[]'::jsonb,  -- [{at, body}] reply history
  source      text default 'website',
  created_at  timestamptz default now()
);
alter table public.contact_messages enable row level security;

drop policy if exists cmsg_insert on public.contact_messages;
create policy cmsg_insert on public.contact_messages for insert with check (true);
drop policy if exists cmsg_admin_read on public.contact_messages;
create policy cmsg_admin_read on public.contact_messages for select using (public.my_role() = 'admin');
drop policy if exists cmsg_admin_write on public.contact_messages;
create policy cmsg_admin_write on public.contact_messages for update using (public.my_role() = 'admin');
drop policy if exists cmsg_admin_del on public.contact_messages;
create policy cmsg_admin_del on public.contact_messages for delete using (public.my_role() = 'admin');

notify pgrst, 'reload schema';


-- ---------- Refresh the API schema cache so everything works immediately ----------
notify pgrst, 'reload schema';

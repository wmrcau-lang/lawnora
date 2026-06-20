-- ============================================================
-- LAWNORA — public website booking/quote requests
-- Lets anonymous website visitors submit a request that the
-- admin can review and convert into a real booking.
-- Safe to re-run. Run in Supabase → SQL Editor.
-- ============================================================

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

-- Anyone (even anonymous visitors) may submit a request…
drop policy if exists breq_insert on public.booking_requests;
create policy breq_insert on public.booking_requests
  for insert with check (true);

-- …but only admins can read / update / delete them.
drop policy if exists breq_admin_read on public.booking_requests;
create policy breq_admin_read on public.booking_requests
  for select using (public.my_role() = 'admin');

drop policy if exists breq_admin_write on public.booking_requests;
create policy breq_admin_write on public.booking_requests
  for update using (public.my_role() = 'admin');

drop policy if exists breq_admin_del on public.booking_requests;
create policy breq_admin_del on public.booking_requests
  for delete using (public.my_role() = 'admin');

notify pgrst, 'reload schema';

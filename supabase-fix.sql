-- =============================================================
--  LAWNORA — catch-up fix (safe to run on ANY existing project)
--  Run this in Supabase → SQL Editor if your project was created
--  from an older schema. Everything is idempotent: it only adds
--  what is missing and never deletes data.
--  (New projects: just run the full supabase-schema.sql instead.)
-- =============================================================

-- Missing column fix: booking photos
alter table public.bookings add column if not exists photos jsonb default '[]'::jsonb;

-- Missing table fix: QUOTES
create table if not exists public.quotes (
  id            uuid primary key default gen_random_uuid(),
  "customerId"  uuid not null,
  "customerName" text,
  service       text,
  description   text,
  amount        numeric not null default 0,
  "validUntil"  text,
  status        text not null default 'draft',
  created_at    timestamptz default now()
);
create index if not exists quotes_customer_idx on public.quotes ("customerId");
alter table public.quotes enable row level security;
drop policy if exists quotes_select on public.quotes;
create policy quotes_select on public.quotes for select
  using (public.my_role() = 'admin' or ("customerId" = auth.uid() and status <> 'draft'));
drop policy if exists quotes_write on public.quotes;
create policy quotes_write on public.quotes for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

create or replace function public.respond_quote(qid uuid, resp text)
returns void language plpgsql security definer set search_path = public as
$$
begin
  if resp not in ('accepted','declined') then raise exception 'invalid response'; end if;
  update public.quotes set status = resp
   where id = qid and "customerId" = auth.uid() and status = 'sent';
  if not found then raise exception 'quote not available'; end if;
end
$$;
grant execute on function public.respond_quote(uuid, text) to authenticated;

-- Missing table fix: NOTIFICATIONS
create table if not exists public.notifications (
  id         uuid primary key default gen_random_uuid(),
  "userId"   uuid not null,
  title      text,
  body       text,
  type       text default 'info',
  read       boolean default false,
  created_at timestamptz default now()
);
create index if not exists notifications_user_idx on public.notifications ("userId", read);
alter table public.notifications enable row level security;
drop policy if exists notifications_select on public.notifications;
create policy notifications_select on public.notifications for select using ("userId" = auth.uid());
drop policy if exists notifications_insert on public.notifications;
create policy notifications_insert on public.notifications for insert with check (auth.uid() is not null);
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications for update using ("userId" = auth.uid());
drop policy if exists notifications_delete on public.notifications;
create policy notifications_delete on public.notifications for delete
  using ("userId" = auth.uid() or public.my_role() = 'admin');

create or replace function public.notify_admins(t text, b text, ty text default 'info')
returns void language sql security definer set search_path = public as
$$ insert into public.notifications ("userId", title, body, type)
   select id, t, b, ty from public.profiles where role = 'admin'; $$;
grant execute on function public.notify_admins(text, text, text) to authenticated;

-- Missing table fix: SETTINGS
create table if not exists public.settings (
  key        text primary key,
  value      jsonb,
  updated_at timestamptz default now()
);
alter table public.settings enable row level security;
drop policy if exists settings_select on public.settings;
create policy settings_select on public.settings for select using (auth.uid() is not null);
drop policy if exists settings_write on public.settings;
create policy settings_write on public.settings for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');
insert into public.settings (key, value) values ('payments', '{"enabled": false}'::jsonb)
on conflict (key) do nothing;

-- Storage bucket for job photos (if missing)
insert into storage.buckets (id, name, public)
values ('job-photos', 'job-photos', false)
on conflict (id) do nothing;
drop policy if exists job_photos_rw on storage.objects;
create policy job_photos_rw on storage.objects for all
  using (bucket_id = 'job-photos' and auth.role() = 'authenticated')
  with check (bucket_id = 'job-photos' and auth.role() = 'authenticated');

-- Done. Refresh the admin portal and the tabs will load.

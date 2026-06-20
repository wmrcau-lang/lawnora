-- ============================================================
-- LAWNORA WEBSITE CMS — run in Supabase SQL Editor (idempotent)
-- ============================================================

create table if not exists public.services (
  id uuid primary key default gen_random_uuid(),
  title text not null, description text, icon text,
  active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public.news (
  id uuid primary key default gen_random_uuid(),
  title text not null, content text, image text,
  "newsDate" date default now(), active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public.pricing (
  id uuid primary key default gen_random_uuid(),
  "planName" text not null, price text, features jsonb default '[]'::jsonb,
  active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public.areas (
  id uuid primary key default gen_random_uuid(),
  name text not null, description text,
  active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public."whyUs" (
  id uuid primary key default gen_random_uuid(),
  title text not null, description text, icon text,
  active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  title text not null, description text, area text,
  "beforeImage" text, "afterImage" text,
  active boolean default true, sort int default 0,
  created_at timestamptz default now()
);
create table if not exists public.contact_settings (
  id text primary key default 'main',
  phone text, email text, address text,
  facebook text, whatsapp text, website text,
  created_at timestamptz default now()
);

-- Public image bucket for CMS (news + before/after photos)
insert into storage.buckets (id, name, public) values ('cms','cms',true)
on conflict (id) do nothing;

-- ---------- RLS: public reads active content, admins manage ----------
do $$
declare t text;
begin
  foreach t in array array['services','news','pricing','areas','whyUs','projects','contact_settings']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists %I_public_read on public.%I', t, t);
    execute format('drop policy if exists %I_admin_all on public.%I', t, t);
  end loop;
end $$;

-- public read (active where the column exists; contact_settings always readable)
create policy services_public_read on public.services for select using (active = true);
create policy news_public_read     on public.news     for select using (active = true);
create policy pricing_public_read  on public.pricing  for select using (active = true);
create policy areas_public_read    on public.areas    for select using (active = true);
create policy "whyUs_public_read"  on public."whyUs"  for select using (active = true);
create policy projects_public_read on public.projects for select using (active = true);
create policy contact_public_read  on public.contact_settings for select using (true);

-- admin full control on every CMS table
create policy services_admin_all on public.services for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy news_admin_all      on public.news     for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy pricing_admin_all   on public.pricing  for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy areas_admin_all     on public.areas    for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy "whyUs_admin_all"   on public."whyUs"  for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy projects_admin_all  on public.projects for all using (public.my_role()='admin') with check (public.my_role()='admin');
create policy contact_admin_all   on public.contact_settings for all using (public.my_role()='admin') with check (public.my_role()='admin');

-- CMS bucket: public read, admin write
drop policy if exists cms_public_read on storage.objects;
create policy cms_public_read on storage.objects for select using (bucket_id='cms');
drop policy if exists cms_admin_write on storage.objects;
create policy cms_admin_write on storage.objects for insert with check (bucket_id='cms' and public.my_role()='admin');

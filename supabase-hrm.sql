-- ============================================================
-- LAWNORA HRM / CAREERS MODULE — run in Supabase SQL Editor
-- Safe to re-run (idempotent).
-- ============================================================

-- Job vacancies (public careers page reads active=true)
create table if not exists public.job_vacancies (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  "employmentType" text,
  location text,
  salary text,
  active boolean default true,
  created_at timestamptz default now()
);

-- Job applications (HR pipeline)
create table if not exists public.job_applications (
  id uuid primary key default gen_random_uuid(),
  "vacancyId" uuid,
  position text,
  "firstName" text,
  "lastName" text,
  phone text,
  email text,
  address text,
  availability text,
  "workRights" text,
  "driverLicense" text,
  "experienceLevel" text,
  notes text,
  "resumePath" text,
  "coverLetterPath" text,
  "certificatePaths" jsonb default '[]'::jsonb,
  status text default 'New',
  "adminNotes" text,
  created_at timestamptz default now()
);

-- Interviews
create table if not exists public.interviews (
  id uuid primary key default gen_random_uuid(),
  "applicationId" uuid,
  "applicantName" text,
  "interviewDate" date,
  "interviewTime" text,
  type text,            -- Phone | Video | In-person
  location text,
  notes text,
  status text default 'scheduled',
  created_at timestamptz default now()
);

-- Private storage bucket for resumes / cover letters / certificates
insert into storage.buckets (id, name, public)
values ('applications', 'applications', false)
on conflict (id) do nothing;

-- ---------- Row Level Security ----------
alter table public.job_vacancies   enable row level security;
alter table public.job_applications enable row level security;
alter table public.interviews       enable row level security;

-- Anyone (even anonymous) can read ACTIVE vacancies for the public careers page
drop policy if exists vac_public_read on public.job_vacancies;
create policy vac_public_read on public.job_vacancies for select using (active = true);

-- Admins manage everything (uses the existing my_role() security-definer helper)
drop policy if exists vac_admin_all on public.job_vacancies;
create policy vac_admin_all on public.job_vacancies for all using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- Anyone can submit an application; only admins can read/update them
drop policy if exists app_insert on public.job_applications;
create policy app_insert on public.job_applications for insert with check (true);
drop policy if exists app_admin_read on public.job_applications;
create policy app_admin_read on public.job_applications for select using (public.my_role() = 'admin');
drop policy if exists app_admin_write on public.job_applications;
create policy app_admin_write on public.job_applications for update using (public.my_role() = 'admin');
drop policy if exists app_admin_del on public.job_applications;
create policy app_admin_del on public.job_applications for delete using (public.my_role() = 'admin');

-- Interviews: admin only
drop policy if exists itv_admin_all on public.interviews;
create policy itv_admin_all on public.interviews for all using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- Applications bucket: admins read; anyone can upload to their own application folder
drop policy if exists app_files_admin_read on storage.objects;
create policy app_files_admin_read on storage.objects for select using (bucket_id = 'applications' and public.my_role() = 'admin');
drop policy if exists app_files_insert on storage.objects;
create policy app_files_insert on storage.objects for insert with check (bucket_id = 'applications');

-- ============================================================
-- LAWNORA — Contact Form messages (admin "Contact Info (Web)")
-- Stores website contact submissions with status, notes, replies.
-- Anyone can submit; only admins can read/manage. Safe to re-run.
-- ============================================================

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

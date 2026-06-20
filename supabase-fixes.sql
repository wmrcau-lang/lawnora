-- =============================================================
--  LAWNORA — fixes pack (safe to run on ANY existing project)
--  Adds: messages table, notification click-targets, signup/message
--  notification support. Idempotent — never deletes data.
-- =============================================================

-- Notification click-routing fields
alter table public.notifications add column if not exists target text;
alter table public.notifications add column if not exists "refId" uuid;

-- MESSAGES (customer <-> Lawnora chat)
create table if not exists public.messages (
  id          uuid primary key default gen_random_uuid(),
  "fromId"    uuid not null,
  "fromName"  text,
  "fromEmail" text,
  "fromRole"  text default 'customer',
  "toId"      uuid,                      -- null = to the Lawnora team
  body        text not null,
  read        boolean default false,
  created_at  timestamptz default now()
);
create index if not exists messages_from_idx on public.messages ("fromId");
create index if not exists messages_to_idx   on public.messages ("toId");
alter table public.messages enable row level security;

drop policy if exists messages_select on public.messages;
create policy messages_select on public.messages for select
  using (public.my_role() = 'admin' or "fromId" = auth.uid() or "toId" = auth.uid());
drop policy if exists messages_insert on public.messages;
create policy messages_insert on public.messages for insert
  with check ("fromId" = auth.uid());
drop policy if exists messages_update on public.messages;
create policy messages_update on public.messages for update
  using (public.my_role() = 'admin' or "toId" = auth.uid());

-- notify_admins now carries target + record id for click-through.
-- (drop the old 3-argument version so there is exactly one function)
drop function if exists public.notify_admins(text, text, text);
create or replace function public.notify_admins(t text, b text, ty text default 'info', tg text default null, rid uuid default null)
returns void language sql security definer set search_path = public as
$$ insert into public.notifications ("userId", title, body, type, target, "refId")
   select id, t, b, ty, tg, rid from public.profiles where role = 'admin'; $$;
grant execute on function public.notify_admins(text, text, text, text, uuid) to authenticated;

-- Done. Refresh the portals after running.

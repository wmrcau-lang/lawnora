-- =============================================================
--  LAWNORA — Supabase schema  (run once in SQL Editor)
--  Dashboard → SQL Editor → New query → paste ALL of this → Run
--  Creates: tables, Row Level Security, signup trigger, storage.
--  Column names are quoted camelCase to match the portal code.
-- =============================================================

-- ---------- TABLES ----------

create table if not exists public.profiles (
  id            uuid primary key default gen_random_uuid(),
  role          text not null default 'customer' check (role in ('customer','staff','admin')),
  name          text,
  email         text,
  phone         text,
  address       text,
  plan          text,
  "propertyNotes" text,
  "noLogin"     boolean default false,
  created_at    timestamptz default now()
);

create table if not exists public.bookings (
  id                  uuid primary key default gen_random_uuid(),
  "customerId"        uuid not null,
  "customerName"      text,
  service             text,
  frequency           text,
  date                text,            -- YYYY-MM-DD
  "timePref"          text,
  address             text,
  notes               text,            -- customer's notes
  "staffNotes"        text,            -- crew's completion notes
  extras              jsonb default '[]'::jsonb,
  "extrasTotal"       numeric default 0,
  size                text,
  condition           text,
  urgency             text,
  priority            text,
  "quoteId"           uuid,
  "jobId"             uuid,
  "isQuoteRequest"    boolean default false,
  phone               text,
  "requestedByStaff"  text,
  status              text not null default 'pending',
  "assignedStaffId"   uuid,
  "assignedStaffName" text,
  "startedAt"         text,
  "completedAt"       text,
  "durationMinutes"   integer,
  photos              jsonb default '[]'::jsonb,
  created_at          timestamptz default now()
);

create table if not exists public.invoices (
  id             uuid primary key default gen_random_uuid(),
  "customerId"   uuid not null,
  "customerName" text,
  number         text,
  service        text,
  amount         numeric not null default 0,
  status         text not null default 'sent',
  "dueDate"      text,
  "paidAt"       text,
  created_at     timestamptz default now()
);

create table if not exists public.expenses (
  id          uuid primary key default gen_random_uuid(),
  category    text,
  description text,
  amount      numeric not null default 0,
  date        text,
  created_at  timestamptz default now()
);

create table if not exists public.timesheets (
  id         uuid primary key default gen_random_uuid(),
  "staffId"  uuid not null,
  "clockIn"  text,
  "clockOut" text,
  hours      numeric,
  date       text,
  created_at timestamptz default now()
);

create table if not exists public.leave (
  id          uuid primary key default gen_random_uuid(),
  "staffId"   uuid not null,
  "staffName" text,
  type        text,
  "fromDate"  text,
  "toDate"    text,
  reason      text,
  status      text not null default 'pending',
  created_at  timestamptz default now()
);

-- helpful indexes
create index if not exists bookings_customer_idx on public.bookings ("customerId");
create index if not exists bookings_staff_idx    on public.bookings ("assignedStaffId");
create index if not exists invoices_customer_idx on public.invoices ("customerId");
create index if not exists timesheets_staff_idx  on public.timesheets ("staffId");
create index if not exists leave_staff_idx       on public.leave ("staffId");

-- ---------- ROLE HELPER ----------
-- SECURITY DEFINER lets policies look up the caller's role without
-- recursing into the profiles RLS policy.
create or replace function public.my_role()
returns text language sql stable security definer set search_path = public as
$$ select role from public.profiles where id = auth.uid() $$;

-- ---------- ROW LEVEL SECURITY ----------

alter table public.profiles   enable row level security;
alter table public.bookings   enable row level security;
alter table public.invoices   enable row level security;
alter table public.expenses   enable row level security;
alter table public.timesheets enable row level security;
alter table public.leave      enable row level security;

-- profiles: read own; staff/admin can read all. Self-create as customer
-- only (the trigger handles signups); admin may create records & change roles.
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select
  using (auth.uid() = id or public.my_role() in ('admin','staff'));

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles for insert
  with check ((auth.uid() = id and role = 'customer') or public.my_role() = 'admin');

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles for update
  using (auth.uid() = id or public.my_role() = 'admin')
  with check (
    public.my_role() = 'admin'
    or (auth.uid() = id and role = (select p.role from public.profiles p where p.id = auth.uid()))
  ); -- users can edit their own details but NOT change their own role

drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles for delete
  using (public.my_role() = 'admin');

-- bookings: customer sees own; staff sees assigned; admin sees all.
drop policy if exists bookings_select on public.bookings;
create policy bookings_select on public.bookings for select
  using (
    public.my_role() = 'admin'
    or "customerId" = auth.uid()
    or (public.my_role() = 'staff' and "assignedStaffId" = auth.uid())
  );

drop policy if exists bookings_insert on public.bookings;
create policy bookings_insert on public.bookings for insert
  with check ("customerId" = auth.uid() or public.my_role() = 'admin');

drop policy if exists bookings_update on public.bookings;
create policy bookings_update on public.bookings for update
  using (
    public.my_role() = 'admin'
    or (public.my_role() = 'staff' and "assignedStaffId" = auth.uid())
  );

drop policy if exists bookings_delete on public.bookings;
create policy bookings_delete on public.bookings for delete
  using (public.my_role() = 'admin');

-- invoices: customer reads own; admin does everything.
drop policy if exists invoices_select on public.invoices;
create policy invoices_select on public.invoices for select
  using (public.my_role() = 'admin' or "customerId" = auth.uid());

drop policy if exists invoices_write on public.invoices;
create policy invoices_write on public.invoices for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- expenses: admin only.
drop policy if exists expenses_all on public.expenses;
create policy expenses_all on public.expenses for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- timesheets: staff manage their own; admin reads all.
drop policy if exists timesheets_select on public.timesheets;
create policy timesheets_select on public.timesheets for select
  using (public.my_role() = 'admin' or ("staffId" = auth.uid() and public.my_role() = 'staff'));

drop policy if exists timesheets_insert on public.timesheets;
create policy timesheets_insert on public.timesheets for insert
  with check ("staffId" = auth.uid() and public.my_role() = 'staff');

drop policy if exists timesheets_update on public.timesheets;
create policy timesheets_update on public.timesheets for update
  using (public.my_role() = 'admin' or ("staffId" = auth.uid() and public.my_role() = 'staff'));

drop policy if exists timesheets_delete on public.timesheets;
create policy timesheets_delete on public.timesheets for delete
  using (public.my_role() = 'admin');

-- leave: staff create/read own; admin approves.
drop policy if exists leave_select on public.leave;
create policy leave_select on public.leave for select
  using (public.my_role() = 'admin' or ("staffId" = auth.uid() and public.my_role() = 'staff'));

drop policy if exists leave_insert on public.leave;
create policy leave_insert on public.leave for insert
  with check ("staffId" = auth.uid() and public.my_role() = 'staff');

drop policy if exists leave_modify on public.leave;
create policy leave_modify on public.leave for update
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

drop policy if exists leave_delete on public.leave;
create policy leave_delete on public.leave for delete
  using (public.my_role() = 'admin');

-- ---------- SIGNUP TRIGGER ----------
-- Creates a profile row automatically whenever someone registers,
-- always as role 'customer'. Promote to staff/admin from the admin
-- portal or the Table Editor.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as
$$
begin
  insert into public.profiles (id, role, name, email, phone, address)
  values (
    new.id, 'customer',
    coalesce(new.raw_user_meta_data->>'name', 'Customer'),
    new.email,
    coalesce(new.raw_user_meta_data->>'phone', ''),
    coalesce(new.raw_user_meta_data->>'address', '')
  )
  on conflict (id) do nothing;
  return new;
end
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- QUOTES ----------
create table if not exists public.quotes (
  id            uuid primary key default gen_random_uuid(),
  "customerId"  uuid not null,
  "customerName" text,
  service       text,
  description   text,
  amount        numeric not null default 0,
  "validUntil"  text,
    "bookingId"   uuid,
  "basePrice"   numeric,
  adjustments   jsonb default '[]'::jsonb,
  "autoTotal"   numeric,
  discount      numeric default 0,
  gst           numeric default 0,
  "lastSentAt"  timestamptz,
  "resendCount" int default 0,
  "jobId"       uuid,
  status        text not null default 'draft',  -- draft | sent | accepted | declined | invoiced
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

-- Customers respond via this function only — they can accept/decline a quote
-- that was sent to them, but can never edit its amount or details.
create or replace function public.respond_quote(qid uuid, resp text)
returns void language plpgsql security definer set search_path = public as
$$
begin
  if resp not in ('accepted','declined') then
    raise exception 'invalid response';
  end if;
  update public.quotes set status = resp
   where id = qid and "customerId" = auth.uid() and status = 'sent';
  if not found then
    raise exception 'quote not available';
  end if;
end
$$;
grant execute on function public.respond_quote(uuid, text) to authenticated;

-- ---------- NOTIFICATIONS ----------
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
create policy notifications_select on public.notifications for select
  using ("userId" = auth.uid());
drop policy if exists notifications_insert on public.notifications;
create policy notifications_insert on public.notifications for insert
  with check (auth.uid() is not null);   -- any signed-in user may notify another (booking → admin, etc.)
drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications for update
  using ("userId" = auth.uid());          -- mark own as read
drop policy if exists notifications_delete on public.notifications;
create policy notifications_delete on public.notifications for delete
  using ("userId" = auth.uid() or public.my_role() = 'admin');

-- notify every admin without exposing admin ids to customers
create or replace function public.notify_admins(t text, b text, ty text default 'info')
returns void language sql security definer set search_path = public as
$$ insert into public.notifications ("userId", title, body, type)
   select id, t, b, ty from public.profiles where role = 'admin'; $$;
grant execute on function public.notify_admins(text, text, text) to authenticated;

-- ---------- SETTINGS (admin-controlled app switches) ----------
create table if not exists public.settings (
  key        text primary key,
  value      jsonb,
  updated_at timestamptz default now()
);
alter table public.settings enable row level security;
drop policy if exists settings_select on public.settings;
create policy settings_select on public.settings for select
  using (auth.uid() is not null);
drop policy if exists settings_write on public.settings;
create policy settings_write on public.settings for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

insert into public.settings (key, value) values ('payments', '{"enabled": false}'::jsonb)
on conflict (key) do nothing;

-- ---------- MIGRATION (safe to run on existing projects) ----------
alter table public.bookings add column if not exists photos jsonb default '[]'::jsonb;

-- ---------- STORAGE (job photos) ----------
insert into storage.buckets (id, name, public)
values ('job-photos', 'job-photos', false)
on conflict (id) do nothing;

drop policy if exists job_photos_rw on storage.objects;
create policy job_photos_rw on storage.objects for all
  using (bucket_id = 'job-photos' and auth.role() = 'authenticated')
  with check (bucket_id = 'job-photos' and auth.role() = 'authenticated');

-- =============================================================
--  Done. Next: paste your URL + anon key into lawnora-supabase.js
--  and register your first account, then set its role to 'admin'
--  in Table Editor → profiles.
-- =============================================================

-- ---------- FIXES PACK (messages + notification targets) ----------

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

-- ---------- PAYROLL SYSTEM ----------

create table if not exists public.payrolls (
  id                uuid primary key default gen_random_uuid(),
  "staffId"         uuid not null,
  "staffName"       text,
  "staffEmail"      text,
  "periodStart"     text,
  "periodEnd"       text,
  "grossPay"        numeric not null default 0,
  "gstDeduction"    numeric not null default 0,
  "adminCommission" numeric not null default 0,
  "finalPayable"    numeric not null default 0,
  status            text not null default 'pending',   -- pending | paid
  "paidAt"          text,
  created_at        timestamptz default now()
);
create index if not exists payrolls_staff_idx on public.payrolls ("staffId");

create table if not exists public.payroll_items (
  id           uuid primary key default gen_random_uuid(),
  "payrollId"  uuid not null,
  "staffId"    uuid not null,
  "bookingId"  uuid,
  "jobDate"    text,
  "serviceName" text,
  amount       numeric not null default 0,
  notes        text,
  created_at   timestamptz default now()
);
create index if not exists payroll_items_payroll_idx on public.payroll_items ("payrollId");
create index if not exists payroll_items_staff_idx   on public.payroll_items ("staffId");

alter table public.payrolls      enable row level security;
alter table public.payroll_items enable row level security;

-- Admin: full control. Staff: read their own only (no edits).
drop policy if exists payrolls_select on public.payrolls;
create policy payrolls_select on public.payrolls for select
  using (public.my_role() = 'admin' or "staffId" = auth.uid());
drop policy if exists payrolls_write on public.payrolls;
create policy payrolls_write on public.payrolls for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

drop policy if exists payroll_items_select on public.payroll_items;
create policy payroll_items_select on public.payroll_items for select
  using (public.my_role() = 'admin' or "staffId" = auth.uid());
drop policy if exists payroll_items_write on public.payroll_items;
create policy payroll_items_write on public.payroll_items for all
  using (public.my_role() = 'admin') with check (public.my_role() = 'admin');

-- Done. Refresh the portals after running.

-- Manual deductions (replaces automatic GST/commission)
alter table public.payrolls add column if not exists deductions jsonb default '[]'::jsonb;
alter table public.payrolls add column if not exists "totalDeductions" numeric default 0;

-- Staff ABN (shown on paysheets)
alter table public.profiles add column if not exists abn text;

-- Earnings adjustments (added to gross before deductions) + audit fields
alter table public.payrolls add column if not exists earnings jsonb default '[]'::jsonb;
alter table public.payrolls add column if not exists "earningsTotal" numeric default 0;
alter table public.payrolls add column if not exists "baseSalary" numeric default 0;
alter table public.payrolls add column if not exists "createdBy" text;
alter table public.payrolls add column if not exists "updatedBy" text;
alter table public.payrolls add column if not exists "updatedAt" timestamptz;

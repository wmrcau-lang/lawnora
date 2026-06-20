-- =============================================================
--  LAWNORA — Payroll system (safe to run on ANY existing project)
--  Adds payrolls + payroll_items with role-based security.
--  Idempotent: never deletes data.
-- =============================================================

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

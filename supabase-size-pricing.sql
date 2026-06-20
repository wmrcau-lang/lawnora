-- ============================================================
-- LAWNORA — per-size pricing storage (settings-based, no new table)
-- The Small/Medium/Large price table is stored as a single settings row
-- so it syncs across website, booking form, quote form and admin.
-- Run in Supabase → SQL Editor (only needed once; safe to re-run).
-- ============================================================

-- The 'settings' table already exists. Seed the size-pricing row if missing:
insert into public.settings (key, value)
values ('sizePricing', '{
  "Lawn Mowing":[45,65,85],
  "Garden Maintenance":[65,95,135],
  "Hedge Trimming":[90,140,190],
  "Garden Clean-Ups":[120,180,280],
  "Weed Control":[60,90,130],
  "Green Waste Removal":[50,80,120],
  "Lawn Edging":[20,30,40],
  "Leaf Removal":[45,70,100],
  "Property Maintenance":[80,120,180],
  "Driveway & Pathway Cleaning":[99,149,249],
  "Residential Garden Care":[65,95,145],
  "Seasonal Garden Maintenance":[150,250,400]
}'::jsonb)
on conflict (key) do nothing;

notify pgrst, 'reload schema';

-- ============================================================
-- LAWNORA — add Service Detail / CMS columns to the services table
-- Enables: featured image, benefits, features, gallery, SEO, ordering.
-- Safe to re-run. Run in Supabase → SQL Editor.
-- ============================================================

alter table public.services add column if not exists image     text;                       -- featured image URL
alter table public.services add column if not exists benefits  jsonb default '[]'::jsonb;   -- bullet list
alter table public.services add column if not exists features  jsonb default '[]'::jsonb;   -- bullet list
alter table public.services add column if not exists gallery   jsonb default '[]'::jsonb;   -- image URLs
alter table public.services add column if not exists slug      text;                        -- URL slug
alter table public.services add column if not exists "seoTitle" text;                       -- SEO title
alter table public.services add column if not exists "seoDesc"  text;                       -- meta description
alter table public.services add column if not exists sort      int default 0;               -- display order

notify pgrst, 'reload schema';

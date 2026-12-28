-- Pinchly Web/PWA — Supabase PostgreSQL Schema
-- Mirrors Drift schema in lib/data/db/notes_table.dart (schemaVersion 2)
-- Run this in Supabase Dashboard → SQL Editor → New query → Run

-- 1. Notes Table
create table if not exists public.notes (
  id text primary key,
  title text not null,
  category text not null default 'General',
  summary text not null default '',
  content_json jsonb not null default '{}'::jsonb,
  content_markdown text not null default '',
  source_url text not null default '',
  source_platform text not null default 'Web',
  extraction_status text not null default 'completed',
  ai_provider text not null default 'none',
  thumbnail_url text not null default '',
  is_favourite boolean not null default false,
  tags jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_notes_source_url on public.notes (source_url);
create index if not exists idx_notes_title on public.notes (title);
create index if not exists idx_notes_updated_at on public.notes (updated_at desc);
create index if not exists idx_notes_category on public.notes (category);

-- 2. Source Contents Table (raw extracted / OCR / user-provided text)
create table if not exists public.source_contents (
  id text primary key,
  note_id text not null references public.notes (id) on delete cascade,
  content_type text not null,
  content_text text not null,
  language text not null default 'en',
  origin text not null default 'extracted',
  created_at timestamptz not null default now()
);

create index if not exists idx_source_contents_note_id on public.source_contents (note_id);

-- 3. Auto-update updated_at trigger
create or replace function public.handle_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

drop trigger if exists set_notes_updated_at on public.notes;
create trigger set_notes_updated_at
  before update on public.notes
  for each row execute function public.handle_updated_at();

-- 4. Row Level Security (RLS)
-- NOTE: For Phase 1 personal single-user use without login, these policies allow access via anon key.
-- When you enable Supabase Auth later, tighten policies to `auth.uid() = user_id`.
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on table public.notes to anon, authenticated;
grant select, insert, update, delete on table public.source_contents to anon, authenticated;

alter table public.notes enable row level security;
alter table public.source_contents enable row level security;

drop policy if exists "Allow all access to notes (personal phase 1)" on public.notes;
create policy "Allow all access to notes (personal phase 1)"
  on public.notes
  for all
  using (true)
  with check (true);

drop policy if exists "Allow all access to source_contents (personal phase 1)" on public.source_contents;
create policy "Allow all access to source_contents (personal phase 1)"
  on public.source_contents
  for all
  using (true)
  with check (true);

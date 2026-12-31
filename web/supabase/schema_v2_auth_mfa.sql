-- Pinchly Web/PWA — Security Upgrade (Auth + Strict RLS)
-- Run this in Supabase Dashboard → SQL Editor → New query → Run

-- 1. Add user_id column linked to auth.users
alter table public.notes
  add column if not exists user_id uuid references auth.users (id) on delete cascade;

create index if not exists idx_notes_user_id on public.notes (user_id);

-- 2. Revoke public/anon access completely
revoke all on table public.notes from anon;
revoke all on table public.source_contents from anon;

-- Grant only to authenticated users and service_role (for background workers)
grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on table public.notes to authenticated, service_role;
grant select, insert, update, delete on table public.source_contents to authenticated, service_role;

-- 3. Drop old open Phase-1 policies
drop policy if exists "Allow all access to notes (personal phase 1)" on public.notes;
drop policy if exists "Allow all access to source_contents (personal phase 1)" on public.source_contents;

-- 4. Strict per-user Row Level Security (RLS)
alter table public.notes enable row level security;
alter table public.source_contents enable row level security;

create policy "Users can view own notes"
  on public.notes for select
  using (auth.uid() = user_id);

create policy "Users can insert own notes"
  on public.notes for insert
  with check (auth.uid() = user_id);

create policy "Users can update own notes"
  on public.notes for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

create policy "Users can delete own notes"
  on public.notes for delete
  using (auth.uid() = user_id);

create policy "Users can manage own source_contents"
  on public.source_contents for all
  using (
    exists (
      select 1 from public.notes n
      where n.id = source_contents.note_id
        and n.user_id = auth.uid()
    )
  )
  with check (
    exists (
      select 1 from public.notes n
      where n.id = source_contents.note_id
        and n.user_id = auth.uid()
    )
  );

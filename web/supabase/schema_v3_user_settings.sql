-- Pinchly Web/PWA — Cross-Device Synced User Settings (Strict RLS)
-- Stores your BYOK API keys, model IDs, Notion, Meta oEmbed, and preferences
-- strictly per authenticated user so Desktop, Laptop, and iPhone stay in sync.
-- Run this in Supabase Dashboard → SQL Editor → New query → Run

create table if not exists public.user_settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

drop trigger if exists set_user_settings_updated_at on public.user_settings;
create trigger set_user_settings_updated_at
  before update on public.user_settings
  for each row execute function public.handle_updated_at();

-- Strict security: ZERO anon access, ONLY authenticated owner can read/write
revoke all on table public.user_settings from anon;
grant usage on schema public to authenticated;
grant select, insert, update, delete on table public.user_settings to authenticated;

alter table public.user_settings enable row level security;

drop policy if exists "Users can view own settings" on public.user_settings;
create policy "Users can view own settings"
  on public.user_settings for select
  using (auth.uid() = user_id);

drop policy if exists "Users can insert own settings" on public.user_settings;
create policy "Users can insert own settings"
  on public.user_settings for insert
  with check (auth.uid() = user_id);

drop policy if exists "Users can update own settings" on public.user_settings;
create policy "Users can update own settings"
  on public.user_settings for update
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete own settings" on public.user_settings;
create policy "Users can delete own settings"
  on public.user_settings for delete
  using (auth.uid() = user_id);

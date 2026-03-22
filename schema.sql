-- ─────────────────────────────────────────────────────────
-- NIXON CAPITAL — COMPLETE DATABASE SCHEMA
-- ─────────────────────────────────────────────────────────
-- Run this ENTIRE file in Supabase SQL Editor:
-- Dashboard → SQL Editor → New Query → Paste → Run
-- ─────────────────────────────────────────────────────────

create extension if not exists "uuid-ossp";

-- ─────────────────────────────────────────────────────────
-- 1. PROFILES
-- ─────────────────────────────────────────────────────────
create table if not exists public.profiles (
  id         uuid references auth.users on delete cascade primary key,
  full_name  text not null,
  email      text not null,
  role       text default 'investor' check (role in ('investor', 'admin')),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- ─────────────────────────────────────────────────────────
-- 2. INVESTMENTS
-- ─────────────────────────────────────────────────────────
create table if not exists public.investments (
  id                    uuid default uuid_generate_v4() primary key,
  user_id               uuid references public.profiles(id) on delete cascade,
  tier                  text not null check (tier in ('Starter','Growth','Premium')),
  initial_amount        numeric(15,2) not null default 0,
  total_deposited       numeric(15,2) not null default 0,
  current_value         numeric(15,2) not null default 0,
  profit                numeric(15,2) not null default 0,
  duration_days         integer not null default 14 check (duration_days in (14,30,60,90)),
  lock_end_date         timestamptz,
  withdrawal_window_end timestamptz,
  last_deposit_at       timestamptz default now(),
  status                text default 'pending' check (status in ('pending','active','closed')),
  started_at            timestamptz,
  created_at            timestamptz default now(),
  updated_at            timestamptz default now()
);

-- ─────────────────────────────────────────────────────────
-- 3. TRANSACTIONS
-- ─────────────────────────────────────────────────────────
create table if not exists public.transactions (
  id           uuid default uuid_generate_v4() primary key,
  user_id      uuid references public.profiles(id) on delete cascade,
  investment_id uuid references public.investments(id),
  type         text not null check (type in ('deposit','withdrawal','profit','fee')),
  amount       numeric(15,2) not null,
  duration_days integer check (duration_days in (14,30,60,90)),
  status       text default 'pending' check (status in ('pending','confirmed','rejected','completed')),
  notes        text,
  requested_at timestamptz default now(),
  processed_at timestamptz,
  processed_by uuid references public.profiles(id)
);

-- ─────────────────────────────────────────────────────────
-- 4. WITHDRAWAL REQUESTS
-- ─────────────────────────────────────────────────────────
create table if not exists public.withdrawal_requests (
  id            uuid default uuid_generate_v4() primary key,
  user_id       uuid references public.profiles(id) on delete cascade,
  investment_id uuid references public.investments(id),
  amount        numeric(15,2) not null,
  payment_details text,           -- user provides their payment info
  type          text default 'all' check (type in ('capital','profit','all')),
  status        text default 'pending' check (status in ('pending','approved','rejected','paid')),
  requested_at  timestamptz default now(),
  processed_at  timestamptz,
  processed_by  uuid references public.profiles(id),
  admin_notes   text
);

-- ─────────────────────────────────────────────────────────
-- 5. PERFORMANCE RECORDS
-- ─────────────────────────────────────────────────────────
create table if not exists public.performance_records (
  id                uuid default uuid_generate_v4() primary key,
  month             integer not null check (month between 1 and 12),
  year              integer not null,
  return_percentage numeric(6,2) not null,
  notes             text,
  created_at        timestamptz default now(),
  unique(month, year)
);

-- ─────────────────────────────────────────────────────────
-- 6. PROFIT ENTRIES (admin records profit per investor)
-- ─────────────────────────────────────────────────────────
create table if not exists public.profit_entries (
  id            uuid default uuid_generate_v4() primary key,
  investment_id uuid references public.investments(id) on delete cascade,
  user_id       uuid references public.profiles(id),
  amount        numeric(15,2) not null,
  period_label  text,
  notes         text,
  created_by    uuid references public.profiles(id),
  created_at    timestamptz default now()
);

-- ─────────────────────────────────────────────────────────
-- 7. MESSAGES (user ↔ admin chat)
-- ─────────────────────────────────────────────────────────
create table if not exists public.messages (
  id         uuid default uuid_generate_v4() primary key,
  user_id    uuid references public.profiles(id) on delete cascade,
  sender     text not null check (sender in ('user','admin')),
  content    text not null,
  read       boolean default false,
  created_at timestamptz default now()
);

-- ─────────────────────────────────────────────────────────
-- 8. NOTIFICATIONS
-- ─────────────────────────────────────────────────────────
create table if not exists public.notifications (
  id         uuid default uuid_generate_v4() primary key,
  user_id    uuid references public.profiles(id) on delete cascade,
  title      text not null,
  message    text not null,
  type       text default 'info' check (type in ('info','success','warning','alert')),
  read       boolean default false,
  created_at timestamptz default now()
);

-- ─────────────────────────────────────────────────────────
-- ROW LEVEL SECURITY
-- ─────────────────────────────────────────────────────────
alter table public.profiles            enable row level security;
alter table public.investments         enable row level security;
alter table public.transactions        enable row level security;
alter table public.withdrawal_requests enable row level security;
alter table public.performance_records enable row level security;
alter table public.profit_entries      enable row level security;
alter table public.messages            enable row level security;
alter table public.notifications       enable row level security;

-- Drop existing to avoid conflicts
do $$ declare r record; begin
  for r in select policyname, tablename from pg_policies where schemaname='public' loop
    execute 'drop policy if exists "' || r.policyname || '" on public.' || r.tablename;
  end loop;
end $$;

-- profiles
create policy "users_own_profile"    on public.profiles for select using (auth.uid() = id);
create policy "users_insert_profile" on public.profiles for insert with check (auth.uid() = id);
create policy "users_update_profile" on public.profiles for update using (auth.uid() = id);
create policy "admin_all_profiles"   on public.profiles for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- investments
create policy "users_own_investments" on public.investments for select using (auth.uid() = user_id);
create policy "admin_all_investments" on public.investments for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- transactions
create policy "users_own_transactions"    on public.transactions for select using (auth.uid() = user_id);
create policy "users_insert_transactions" on public.transactions for insert with check (auth.uid() = user_id);
create policy "admin_all_transactions"    on public.transactions for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- withdrawals
create policy "users_own_withdrawals"    on public.withdrawal_requests for select using (auth.uid() = user_id);
create policy "users_insert_withdrawals" on public.withdrawal_requests for insert with check (auth.uid() = user_id);
create policy "admin_all_withdrawals"    on public.withdrawal_requests for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- performance (public read)
create policy "public_performance"       on public.performance_records for select using (true);
create policy "admin_manage_performance" on public.performance_records for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- profit entries
create policy "users_own_profits" on public.profit_entries for select using (auth.uid() = user_id);
create policy "admin_all_profits" on public.profit_entries for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- messages
create policy "users_own_messages"    on public.messages for select using (auth.uid() = user_id);
create policy "users_send_messages"   on public.messages for insert with check (auth.uid() = user_id and sender = 'user');
create policy "users_mark_read"       on public.messages for update using (auth.uid() = user_id);
create policy "admin_all_messages"    on public.messages for all using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);

-- notifications
create policy "users_own_notifs"  on public.notifications for select using (auth.uid() = user_id);
create policy "admin_send_notifs" on public.notifications for insert using (
  exists (select 1 from public.profiles where id = auth.uid() and role = 'admin')
);
create policy "users_update_notifs" on public.notifications for update using (auth.uid() = user_id);

-- ─────────────────────────────────────────────────────────
-- AUTO-CREATE PROFILE ON SIGNUP
-- ─────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', 'Investor')
  );
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ─────────────────────────────────────────────────────────
-- SEED PERFORMANCE DATA
-- ─────────────────────────────────────────────────────────
insert into public.performance_records (month, year, return_percentage, notes) values
  (9,  2024, 18.4, 'Strong uptrend on Gold and Oil'),
  (10, 2024, 12.1, 'Conservative month — BTC consolidation'),
  (11, 2024, 24.7, 'Exceptional — USD/JPY breakout + Gold rally'),
  (12, 2024, 9.3,  'End of year positioning'),
  (1,  2025, 21.5, 'New year momentum across all assets'),
  (2,  2025, 15.8, 'Steady returns — disciplined execution'),
  (3,  2025, 19.2, 'Oil surge driven by supply constraints')
on conflict (month, year) do nothing;

-- Okey: Supabase foundation. Coin mutations are server-only.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  display_name text not null default 'Oyuncu',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.wallets (
  user_id uuid primary key references auth.users(id) on delete cascade,
  coins bigint not null default 1000 check (coins >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.wallet_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  delta bigint not null,
  balance_after bigint not null check (balance_after >= 0),
  reason text not null,
  reference_id text,
  created_at timestamptz not null default now()
);
create index if not exists wallet_ledger_user_created_idx on public.wallet_ledger(user_id, created_at desc);

create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  mode text not null check (mode in ('classic','101')),
  status text not null default 'waiting' check (status in ('waiting','playing','finished','cancelled')),
  winner_user_id uuid references auth.users(id) on delete set null,
  result jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  completed_at timestamptz
);

create table if not exists public.match_players (
  match_id uuid not null references public.matches(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  seat smallint not null check (seat between 0 and 3),
  score integer not null default 0,
  primary key (match_id,user_id),
  unique (match_id,seat)
);

create table if not exists public.friendships (
  requester_id uuid not null references auth.users(id) on delete cascade,
  addressee_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted','blocked')),
  created_at timestamptz not null default now(),
  primary key (requester_id,addressee_id),
  check (requester_id <> addressee_id)
);

create or replace function public.handle_new_okey_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(user_id, username, display_name)
  values (new.id, null, coalesce(nullif(new.raw_user_meta_data->>'display_name',''), 'Oyuncu'))
  on conflict (user_id) do nothing;
  insert into public.wallets(user_id, coins) values (new.id, 1000)
  on conflict (user_id) do nothing;
  insert into public.wallet_ledger(user_id, delta, balance_after, reason)
  values (new.id, 1000, 1000, 'welcome_bonus');
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_okey on auth.users;
create trigger on_auth_user_created_okey
after insert on auth.users
for each row execute procedure public.handle_new_okey_user();

create or replace function public.apply_coin_delta(
  p_user_id uuid, p_delta bigint, p_reason text, p_reference_id text default null
) returns bigint
language plpgsql security definer set search_path = public
as $$
declare new_balance bigint;
begin
  if p_delta = 0 or length(trim(coalesce(p_reason,''))) = 0 then
    raise exception 'Invalid coin transaction';
  end if;
  update public.wallets
  set coins = coins + p_delta, updated_at = now()
  where user_id = p_user_id and coins + p_delta >= 0
  returning coins into new_balance;
  if new_balance is null then raise exception 'Wallet missing or insufficient coins'; end if;
  insert into public.wallet_ledger(user_id, delta, balance_after, reason, reference_id)
  values (p_user_id, p_delta, new_balance, p_reason, p_reference_id);
  return new_balance;
end;
$$;

alter table public.profiles enable row level security;
alter table public.wallets enable row level security;
alter table public.wallet_ledger enable row level security;
alter table public.matches enable row level security;
alter table public.match_players enable row level security;
alter table public.friendships enable row level security;

drop policy if exists "profiles readable by authenticated" on public.profiles;
create policy "profiles readable by authenticated" on public.profiles for select to authenticated using (true);
drop policy if exists "profile owner updates own profile" on public.profiles;
create policy "profile owner updates own profile" on public.profiles for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);

drop policy if exists "wallet owner reads own wallet" on public.wallets;
create policy "wallet owner reads own wallet" on public.wallets for select to authenticated using (auth.uid() = user_id);
drop policy if exists "ledger owner reads own history" on public.wallet_ledger;
create policy "ledger owner reads own history" on public.wallet_ledger for select to authenticated using (auth.uid() = user_id);

drop policy if exists "matches visible to authenticated" on public.matches;
create policy "matches visible to authenticated" on public.matches for select to authenticated using (true);
drop policy if exists "players visible to authenticated" on public.match_players;
create policy "players visible to authenticated" on public.match_players for select to authenticated using (true);

drop policy if exists "friendship participants read" on public.friendships;
create policy "friendship participants read" on public.friendships for select to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id);
drop policy if exists "friendship requester creates" on public.friendships;
create policy "friendship requester creates" on public.friendships for insert to authenticated with check (auth.uid() = requester_id);
drop policy if exists "friendship participants update" on public.friendships;
create policy "friendship participants update" on public.friendships for update to authenticated using (auth.uid() = requester_id or auth.uid() = addressee_id) with check (auth.uid() = requester_id or auth.uid() = addressee_id);

revoke all on function public.apply_coin_delta(uuid,bigint,text,text) from public, anon, authenticated;
grant execute on function public.apply_coin_delta(uuid,bigint,text,text) to service_role;

-- Royal Casino: social entertainment prototype.
-- Credits are non-transferable, non-purchasable and have no cash/redemption value.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  is_admin boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.wallets (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  balance integer not null default 500 check (balance >= 0),
  updated_at timestamptz not null default now()
);
create table if not exists public.game_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  game_type text not null check (game_type in ('roulette','slots','cards')),
  stake integer not null check (stake between 1 and 100),
  payout integer not null check (payout >= 0),
  net_change integer not null,
  display_result text not null,
  outcome text not null,
  created_at timestamptz not null default now()
);
create table if not exists public.credit_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount integer not null,
  reason text not null check (reason in ('welcome_bonus','game_round')),
  created_at timestamptz not null default now()
);
create table if not exists public.admin_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid references public.profiles(id),
  action text not null,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id,email) values(new.id,new.email)
  on conflict(id) do nothing;
  insert into public.wallets(user_id,balance) values(new.id,500)
  on conflict(user_id) do nothing;
  insert into public.credit_transactions(user_id,amount,reason)
  values(new.id,500,'welcome_bonus');
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.wallets enable row level security;
alter table public.game_history enable row level security;
alter table public.credit_transactions enable row level security;
alter table public.admin_logs enable row level security;

create policy "Users read own profile; admins read all"
on public.profiles for select to authenticated
using (id = auth.uid() or exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));
create policy "Users update own basic profile"
on public.profiles for update to authenticated
using (id=auth.uid()) with check (id=auth.uid() and is_admin = (select p.is_admin from public.profiles p where p.id=auth.uid()));
create policy "Users read own wallet; admins read all"
on public.wallets for select to authenticated
using (user_id=auth.uid() or exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));
create policy "Users read own game history; admins read all"
on public.game_history for select to authenticated
using (user_id=auth.uid() or exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));
create policy "Users read own credit ledger; admins read all"
on public.credit_transactions for select to authenticated
using (user_id=auth.uid() or exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));
create policy "Admins read admin logs"
on public.admin_logs for select to authenticated
using (exists(select 1 from public.profiles p where p.id=auth.uid() and p.is_admin));

create or replace function public.play_social_game(p_game_type text,p_stake integer)
returns jsonb language plpgsql security definer set search_path = public
as $$
declare
  v_user uuid := auth.uid();
  v_roll numeric;
  v_payout integer := 0;
  v_display text;
  v_outcome text;
  v_balance integer;
begin
  if v_user is null then raise exception 'You must be logged in.'; end if;
  if p_game_type not in ('roulette','slots','cards') then raise exception 'Invalid game.'; end if;
  if p_stake is null or p_stake < 1 or p_stake > 100 then raise exception 'Stake must be 1–100 virtual credits.'; end if;
  select balance into v_balance from public.wallets where user_id=v_user for update;
  if v_balance is null then raise exception 'Virtual wallet not found.'; end if;
  if v_balance < p_stake then raise exception 'Not enough virtual credits.'; end if;
  v_roll := random();
  if p_game_type='roulette' then
    if v_roll < 0.08 then v_payout := p_stake*5; v_display := '✦ JACKPOT ✦'; v_outcome := 'Big wheel result'; 
    elsif v_roll < 0.48 then v_payout := p_stake*2; v_display := '● WIN'; v_outcome := 'Winning wheel result';
    else v_payout := 0; v_display := '○ NO MATCH'; v_outcome := 'Try another round';
    end if;
  elsif p_game_type='slots' then
    if v_roll < 0.06 then v_payout := p_stake*8; v_display := '🍒 🍒 🍒'; v_outcome := 'Triple match';
    elsif v_roll < 0.30 then v_payout := p_stake*2; v_display := '★ ★ ★'; v_outcome := 'Matching symbols';
    else v_payout := 0; v_display := '🍋 🍇 🔔'; v_outcome := 'No match';
    end if;
  else
    if v_roll < 0.45 then v_payout := p_stake*2; v_display := 'ACE HIGH'; v_outcome := 'High card';
    else v_payout := 0; v_display := 'LOW CARD'; v_outcome := 'Draw complete';
    end if;
  end if;
  update public.wallets set balance=balance-p_stake+v_payout,updated_at=now() where user_id=v_user returning balance into v_balance;
  insert into public.game_history(user_id,game_type,stake,payout,net_change,display_result,outcome)
  values(v_user,p_game_type,p_stake,v_payout,v_payout-p_stake,v_display,v_outcome);
  insert into public.credit_transactions(user_id,amount,reason)
  values(v_user,v_payout-p_stake,'game_round');
  return jsonb_build_object('display_result',v_display,'outcome',v_outcome,'payout',v_payout,'net_change',v_payout-p_stake,'balance',v_balance);
end;
$$;
revoke all on function public.play_social_game(text,integer) from public;
grant execute on function public.play_social_game(text,integer) to authenticated;

grant select,update on public.profiles to authenticated;
grant select on public.wallets,public.game_history,public.credit_transactions,public.admin_logs to authenticated;
-- Do not grant client-side insert/update/delete access to wallet or game records.
-- To grant admin access, run manually in SQL Editor after verifying your own auth user:
-- update public.profiles set is_admin=true where id='YOUR_AUTH_USER_UUID';
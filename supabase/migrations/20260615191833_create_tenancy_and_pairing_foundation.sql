create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  avatar_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.couples (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references auth.users (id) on delete restrict,
  status text not null default 'forming',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  activated_at timestamptz,
  disconnected_at timestamptz,
  constraint couples_status_check
    check (status in ('forming', 'active', 'disconnected')),
  constraint couples_activated_at_check
    check (
      (status = 'active' and activated_at is not null)
      or status <> 'active'
    ),
  constraint couples_disconnected_at_check
    check (
      (status = 'disconnected' and disconnected_at is not null)
      or status <> 'disconnected'
    ),
  constraint couples_status_timestamps_check
    check (
      (
        status = 'forming'
        and activated_at is null
        and disconnected_at is null
      )
      or (
        status = 'active'
        and activated_at is not null
        and disconnected_at is null
      )
      or (
        status = 'disconnected'
        and disconnected_at is not null
      )
    )
);

create table public.couple_members (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null,
  joined_at timestamptz not null default now(),
  left_at timestamptz,
  constraint couple_members_role_check check (role in ('owner', 'partner')),
  constraint couple_members_left_after_joined_check
    check (left_at is null or left_at >= joined_at)
);

create table public.couple_invites (
  id uuid primary key default gen_random_uuid(),
  couple_id uuid not null references public.couples (id) on delete cascade,
  created_by uuid not null references auth.users (id) on delete cascade,
  token_hash bytea not null,
  status text not null default 'pending',
  expires_at timestamptz not null default (now() + interval '7 days'),
  accepted_by uuid references auth.users (id) on delete set null,
  accepted_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint couple_invites_status_check
    check (status in ('pending', 'accepted', 'revoked', 'expired')),
  constraint couple_invites_accepted_state_check
    check (
      (status = 'accepted' and accepted_by is not null and accepted_at is not null)
      or status <> 'accepted'
    ),
  constraint couple_invites_revoked_state_check
    check (
      (status = 'revoked' and revoked_at is not null)
      or status <> 'revoked'
    ),
  constraint couple_invites_status_timestamps_check
    check (
      (
        status = 'pending'
        and accepted_by is null
        and accepted_at is null
        and revoked_at is null
      )
      or (
        status = 'accepted'
        and accepted_by is not null
        and accepted_at is not null
        and revoked_at is null
      )
      or (
        status = 'revoked'
        and accepted_by is null
        and accepted_at is null
        and revoked_at is not null
      )
      or (
        status = 'expired'
        and accepted_by is null
        and accepted_at is null
        and revoked_at is null
      )
    ),
  constraint couple_invites_expires_after_created_check
    check (expires_at > created_at)
);

create unique index couple_members_one_active_membership_per_user_idx
on public.couple_members (user_id)
where left_at is null;

create unique index couple_members_one_active_user_per_couple_idx
on public.couple_members (couple_id, user_id)
where left_at is null;

create index couple_members_active_by_couple_idx
on public.couple_members (couple_id)
where left_at is null;

create index couple_members_couple_user_idx
on public.couple_members (couple_id, user_id);

create index couples_created_by_idx
on public.couples (created_by);

create unique index couple_invites_token_hash_idx
on public.couple_invites (token_hash);

create unique index couple_invites_one_pending_per_couple_idx
on public.couple_invites (couple_id)
where status = 'pending';

create index couple_invites_couple_status_expires_idx
on public.couple_invites (couple_id, status, expires_at);

create index couple_invites_created_by_idx
on public.couple_invites (created_by);

create index couple_invites_accepted_by_idx
on public.couple_invites (accepted_by);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create or replace function public.handle_new_auth_user_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  initial_display_name text;
begin
  initial_display_name := case
    when jsonb_typeof(new.raw_user_meta_data) = 'object'
      and jsonb_typeof(new.raw_user_meta_data->'display_name') = 'string'
      then nullif(trim(new.raw_user_meta_data->>'display_name'), '')
    else null
  end;

  insert into public.profiles (id, display_name)
  values (new.id, initial_display_name)
  on conflict (id) do nothing;

  return new;
end;
$$;

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

create trigger couples_set_updated_at
before update on public.couples
for each row execute function public.set_updated_at();

create trigger couple_invites_set_updated_at
before update on public.couple_invites
for each row execute function public.set_updated_at();

create trigger on_auth_user_created_create_profile
after insert on auth.users
for each row execute function public.handle_new_auth_user_profile();

create or replace function public.current_couple_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select public.couple_members.couple_id
  from public.couple_members
  where public.couple_members.user_id = auth.uid()
    and public.couple_members.left_at is null
  limit 1
$$;

create or replace function public.is_couple_member(target_couple_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.couple_members
    where public.couple_members.couple_id = target_couple_id
      and public.couple_members.user_id = auth.uid()
      and public.couple_members.left_at is null
  )
$$;

create or replace function public.shares_active_couple(target_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.couple_members mine
    join public.couple_members theirs
      on theirs.couple_id = mine.couple_id
     and theirs.left_at is null
    where mine.user_id = auth.uid()
      and mine.left_at is null
      and theirs.user_id = target_user_id
  )
$$;

create or replace function public.enforce_couple_member_invariants()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_couple public.couples%rowtype;
  active_member_count integer;
begin
  if new.left_at is not null then
    return new;
  end if;

  select *
  into target_couple
  from public.couples
  where public.couples.id = new.couple_id
  for update;

  if not found then
    raise exception 'Couple not found';
  end if;

  select count(*)::integer
  into active_member_count
  from public.couple_members
  where public.couple_members.couple_id = new.couple_id
    and public.couple_members.left_at is null
    and public.couple_members.id <> coalesce(new.id, '00000000-0000-0000-0000-000000000000'::uuid);

  if active_member_count >= 2 then
    raise exception 'A couple cannot have more than two active members';
  end if;

  if active_member_count = 0 then
    if new.role <> 'owner' or new.user_id <> target_couple.created_by then
      raise exception 'The first active couple member must be the creator owner';
    end if;
  elsif active_member_count = 1 then
    if new.role <> 'partner' then
      raise exception 'The second active couple member must be partner';
    end if;

    if not exists (
      select 1
      from public.couple_members
      where public.couple_members.couple_id = new.couple_id
        and public.couple_members.left_at is null
        and public.couple_members.id <> new.id
        and public.couple_members.role = 'owner'
    ) then
      raise exception 'An active couple must keep exactly one owner';
    end if;
  end if;

  return new;
end;
$$;

create trigger couple_members_enforce_invariants
before insert or update on public.couple_members
for each row execute function public.enforce_couple_member_invariants();

create or replace function public.require_active_owner(target_couple_id uuid, target_user_id uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not exists (
    select 1
    from public.couple_members
    where public.couple_members.couple_id = target_couple_id
      and public.couple_members.user_id = target_user_id
      and public.couple_members.role = 'owner'
      and public.couple_members.left_at is null
  ) then
    raise exception 'Only an active owner can perform this operation';
  end if;
end;
$$;

create or replace function public.create_couple()
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  new_couple_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  if exists (
    select 1
    from public.couple_members
    where public.couple_members.user_id = current_user_id
      and public.couple_members.left_at is null
  ) then
    raise exception 'User already has an active couple';
  end if;

  insert into public.couples (created_by, status)
  values (current_user_id, 'forming')
  returning id into new_couple_id;

  insert into public.couple_members (couple_id, user_id, role)
  values (new_couple_id, current_user_id, 'owner');

  return new_couple_id;
end;
$$;

create or replace function public.create_couple_invite(invite_duration interval default interval '7 days')
returns table (invite_id uuid, token text, expires_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  current_couple uuid;
  active_member_count integer;
  plain_token text;
  invite_expires_at timestamptz;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  if invite_duration is null
    or extract(year from invite_duration) <> 0
    or extract(month from invite_duration) <> 0
    or invite_duration < interval '1 hour'
    or invite_duration > interval '30 days'
  then
    raise exception 'Invite duration must be between 1 hour and 30 days without month or year components';
  end if;

  select public.couple_members.couple_id
  into current_couple
  from public.couple_members
  where public.couple_members.user_id = current_user_id
    and public.couple_members.role = 'owner'
    and public.couple_members.left_at is null;

  if current_couple is null then
    raise exception 'Only an active owner can create an invite';
  end if;

  perform 1
  from public.couples
  where public.couples.id = current_couple
  for update;

  select count(*)::integer
  into active_member_count
  from public.couple_members
  where public.couple_members.couple_id = current_couple
    and public.couple_members.left_at is null;

  if active_member_count >= 2 then
    raise exception 'Couple already has two active members';
  end if;

  update public.couple_invites
  set status = 'expired'
  where public.couple_invites.couple_id = current_couple
    and public.couple_invites.status = 'pending'
    and public.couple_invites.expires_at <= now();

  update public.couple_invites
  set status = 'revoked',
      revoked_at = now()
  where public.couple_invites.couple_id = current_couple
    and public.couple_invites.status = 'pending';

  plain_token := rtrim(translate(encode(extensions.gen_random_bytes(32), 'base64'), '+/', '-_'), '=');
  invite_expires_at := now() + invite_duration;

  insert into public.couple_invites (
    couple_id,
    created_by,
    token_hash,
    expires_at
  )
  values (
    current_couple,
    current_user_id,
    extensions.digest(plain_token, 'sha256'),
    invite_expires_at
  )
  returning public.couple_invites.id into invite_id;

  token := plain_token;
  expires_at := invite_expires_at;
  return next;
end;
$$;

create or replace function public.accept_couple_invite(invite_token text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  invite_record public.couple_invites%rowtype;
  active_member_count integer;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  if invite_token is null or length(trim(invite_token)) = 0 then
    raise exception 'Invalid invite token';
  end if;

  select *
  into invite_record
  from public.couple_invites
  where public.couple_invites.token_hash = extensions.digest(invite_token, 'sha256')
  for update;

  if not found then
    raise exception 'Invalid invite token';
  end if;

  perform 1
  from public.couples
  where public.couples.id = invite_record.couple_id
  for update;

  if invite_record.status <> 'pending' then
    raise exception 'Invalid invite token';
  end if;

  if invite_record.expires_at <= now() then
    update public.couple_invites
    set status = 'expired'
    where public.couple_invites.id = invite_record.id;

    raise exception 'Invalid invite token';
  end if;

  if invite_record.created_by = current_user_id then
    raise exception 'Invite creators cannot accept their own invite';
  end if;

  if exists (
    select 1
    from public.couple_members
    where public.couple_members.user_id = current_user_id
      and public.couple_members.left_at is null
  ) then
    raise exception 'User already has an active couple';
  end if;

  select count(*)::integer
  into active_member_count
  from public.couple_members
  where public.couple_members.couple_id = invite_record.couple_id
    and public.couple_members.left_at is null;

  if active_member_count >= 2 then
    raise exception 'Couple already has two active members';
  end if;

  insert into public.couple_members (couple_id, user_id, role)
  values (invite_record.couple_id, current_user_id, 'partner');

  update public.couple_invites
  set status = 'accepted',
      accepted_by = current_user_id,
      accepted_at = now()
  where public.couple_invites.id = invite_record.id;

  update public.couples
  set status = 'active',
      activated_at = coalesce(public.couples.activated_at, now())
  where public.couples.id = invite_record.couple_id;

  return invite_record.couple_id;
end;
$$;

create or replace function public.revoke_couple_invite(invite_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_user_id uuid := auth.uid();
  invite_record public.couple_invites%rowtype;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  select *
  into invite_record
  from public.couple_invites
  where public.couple_invites.id = invite_id
  for update;

  if not found then
    raise exception 'Invite not found';
  end if;

  perform public.require_active_owner(invite_record.couple_id, current_user_id);

  if invite_record.status = 'pending' then
    update public.couple_invites
    set status = 'revoked',
        revoked_at = now()
    where public.couple_invites.id = invite_record.id;
  end if;
end;
$$;

alter table public.profiles enable row level security;
alter table public.couples enable row level security;
alter table public.couple_members enable row level security;
alter table public.couple_invites enable row level security;

create policy "Users can read own and active partner profiles"
on public.profiles
for select
to authenticated
using (
  id = auth.uid()
  or public.shares_active_couple(id)
);

create policy "Users can update only their own profile"
on public.profiles
for update
to authenticated
using (id = auth.uid())
with check (id = auth.uid());

create policy "Active members can read their couple"
on public.couples
for select
to authenticated
using (public.is_couple_member(id));

create policy "Active members can read couple memberships"
on public.couple_members
for select
to authenticated
using (public.is_couple_member(couple_id));

create policy "Owners can read their couple invites"
on public.couple_invites
for select
to authenticated
using (
  exists (
    select 1
    from public.couple_members
    where public.couple_members.couple_id = public.couple_invites.couple_id
      and public.couple_members.user_id = auth.uid()
      and public.couple_members.role = 'owner'
      and public.couple_members.left_at is null
  )
);

revoke all on table public.profiles from anon, authenticated;
revoke all on table public.couples from anon, authenticated;
revoke all on table public.couple_members from anon, authenticated;
revoke all on table public.couple_invites from anon, authenticated;

grant select on table public.profiles to authenticated;
grant update (display_name, avatar_path) on table public.profiles to authenticated;
grant select on table public.couples to authenticated;
grant select on table public.couple_members to authenticated;
grant select (
  id,
  couple_id,
  created_by,
  status,
  expires_at,
  accepted_by,
  accepted_at,
  revoked_at,
  created_at,
  updated_at
) on table public.couple_invites to authenticated;

grant all on table public.profiles to service_role;
grant all on table public.couples to service_role;
grant all on table public.couple_members to service_role;
grant all on table public.couple_invites to service_role;

revoke execute on function public.set_updated_at() from public;
revoke execute on function public.handle_new_auth_user_profile() from public;
revoke execute on function public.current_couple_id() from public;
revoke execute on function public.is_couple_member(uuid) from public;
revoke execute on function public.shares_active_couple(uuid) from public;
revoke execute on function public.enforce_couple_member_invariants() from public;
revoke execute on function public.require_active_owner(uuid, uuid) from public;
revoke execute on function public.create_couple() from public;
revoke execute on function public.create_couple_invite(interval) from public;
revoke execute on function public.accept_couple_invite(text) from public;
revoke execute on function public.revoke_couple_invite(uuid) from public;

grant execute on function public.current_couple_id() to authenticated;
grant execute on function public.is_couple_member(uuid) to authenticated;
grant execute on function public.shares_active_couple(uuid) to authenticated;
grant execute on function public.create_couple() to authenticated;
grant execute on function public.create_couple_invite(interval) to authenticated;
grant execute on function public.accept_couple_invite(text) to authenticated;
grant execute on function public.revoke_couple_invite(uuid) to authenticated;

grant execute on function public.set_updated_at() to service_role;
grant execute on function public.handle_new_auth_user_profile() to service_role;
grant execute on function public.current_couple_id() to service_role;
grant execute on function public.is_couple_member(uuid) to service_role;
grant execute on function public.shares_active_couple(uuid) to service_role;
grant execute on function public.enforce_couple_member_invariants() to service_role;
grant execute on function public.require_active_owner(uuid, uuid) to service_role;
grant execute on function public.create_couple() to service_role;
grant execute on function public.create_couple_invite(interval) to service_role;
grant execute on function public.accept_couple_invite(text) to service_role;
grant execute on function public.revoke_couple_invite(uuid) to service_role;

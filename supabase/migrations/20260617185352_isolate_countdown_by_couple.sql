do $$
begin
  if exists (select 1 from public.shared_countdowns limit 1) then
    raise exception using
      message = 'Legacy Countdown data detected in shared_countdowns. A specific data migration is required; this migration must not be applied directly to the private application backend; rows will not be reassigned or deleted automatically.';
  end if;
end $$;

alter table public.shared_countdowns
  add column if not exists couple_id uuid,
  add column if not exists created_by uuid;

alter table public.shared_countdowns
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid(),
  alter column updated_by set default auth.uid(),
  alter column couple_id set not null,
  alter column created_by set not null;

alter table public.shared_countdowns
  drop constraint if exists shared_countdowns_pkey;

do $$
begin
  alter table public.shared_countdowns
    add constraint shared_countdowns_pkey
    primary key (couple_id, id);
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.shared_countdowns
    add constraint shared_countdowns_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.shared_countdowns
    add constraint shared_countdowns_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

create index if not exists shared_countdowns_couple_order_idx
on public.shared_countdowns (couple_id, display_order, target_at);

create index if not exists shared_countdowns_created_by_idx
on public.shared_countdowns (created_by);

create or replace function public.countdown_couple_allows_client_access(
  target_couple_id uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.couple_members
    join public.couples
      on public.couples.id = public.couple_members.couple_id
    where public.couple_members.couple_id = target_couple_id
      and public.couple_members.user_id = auth.uid()
      and public.couple_members.left_at is null
      and public.couples.status <> 'disconnected'
  )
$$;

create or replace function public.prevent_shared_countdowns_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'shared_countdowns.id is immutable';
  end if;

  if new.couple_id is distinct from old.couple_id then
    raise exception 'shared_countdowns.couple_id is immutable';
  end if;

  if new.created_by is distinct from old.created_by then
    raise exception 'shared_countdowns.created_by is immutable';
  end if;

  if new.created_at is distinct from old.created_at then
    raise exception 'shared_countdowns.created_at is immutable';
  end if;

  return new;
end;
$$;

drop trigger if exists shared_countdowns_prevent_immutable_update
on public.shared_countdowns;

create trigger shared_countdowns_prevent_immutable_update
before update on public.shared_countdowns
for each row execute function public.prevent_shared_countdowns_immutable_update();

alter table public.shared_countdowns enable row level security;

drop policy if exists "Authenticated users can read shared countdowns"
on public.shared_countdowns;
drop policy if exists "Users can insert shared countdowns"
on public.shared_countdowns;
drop policy if exists "Users can update shared countdowns"
on public.shared_countdowns;

create policy "Couple members can read shared countdowns"
on public.shared_countdowns
for select
to authenticated
using (public.countdown_couple_allows_client_access(couple_id));

create policy "Couple members can insert shared countdowns"
on public.shared_countdowns
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and updated_by = auth.uid()
  and public.countdown_couple_allows_client_access(couple_id)
);

create policy "Couple members can update shared countdowns"
on public.shared_countdowns
for update
to authenticated
using (public.countdown_couple_allows_client_access(couple_id))
with check (
  public.countdown_couple_allows_client_access(couple_id)
  and couple_id = public.current_couple_id()
  and updated_by = auth.uid()
);

revoke all on table public.shared_countdowns from anon, authenticated;

grant select (
  id,
  couple_id,
  created_by,
  title,
  target_at,
  countdown_type,
  icon_name,
  is_pinned,
  display_order,
  updated_by,
  created_at,
  updated_at
) on table public.shared_countdowns to authenticated;

grant insert (
  id,
  title,
  target_at,
  countdown_type,
  icon_name,
  is_pinned,
  display_order,
  updated_by,
  updated_at
) on table public.shared_countdowns to authenticated;

grant update (
  title,
  target_at,
  countdown_type,
  icon_name,
  is_pinned,
  display_order,
  updated_by,
  updated_at
) on table public.shared_countdowns to authenticated;

grant all on table public.shared_countdowns to service_role;

revoke execute on function public.countdown_couple_allows_client_access(uuid)
from public;
revoke execute on function public.countdown_couple_allows_client_access(uuid)
from anon;
revoke execute on function public.prevent_shared_countdowns_immutable_update()
from public;
revoke execute on function public.prevent_shared_countdowns_immutable_update()
from anon;

grant execute on function public.countdown_couple_allows_client_access(uuid)
to authenticated;
grant execute on function public.countdown_couple_allows_client_access(uuid)
to service_role;
grant execute on function public.prevent_shared_countdowns_immutable_update()
to service_role;

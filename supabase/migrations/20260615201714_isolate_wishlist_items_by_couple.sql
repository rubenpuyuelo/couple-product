do $$
begin
  if exists (select 1 from public.wishlist_items limit 1) then
    raise exception using
      message = 'Legacy wishlist_items data detected. A specific data migration is required; do not apply this migration directly to the private application backend.';
  end if;
end $$;

alter table public.wishlist_items
  add column if not exists couple_id uuid;

alter table public.wishlist_items
  add column if not exists created_by uuid;

alter table public.wishlist_items
  alter column user_id set default auth.uid(),
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid();

alter table public.wishlist_items
  alter column couple_id set not null,
  alter column created_by set not null;

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

create or replace function public.wishlist_couple_allows_client_access(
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

create or replace function public.prevent_wishlist_items_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'wishlist_items.id is immutable';
  end if;

  if new.user_id is distinct from old.user_id then
    raise exception 'wishlist_items.user_id is immutable';
  end if;

  if new.couple_id is distinct from old.couple_id then
    raise exception 'wishlist_items.couple_id is immutable';
  end if;

  if new.created_by is distinct from old.created_by then
    raise exception 'wishlist_items.created_by is immutable';
  end if;

  if new.created_at is distinct from old.created_at then
    raise exception 'wishlist_items.created_at is immutable';
  end if;

  return new;
end;
$$;

drop trigger if exists wishlist_items_prevent_immutable_update
on public.wishlist_items;

create trigger wishlist_items_prevent_immutable_update
before update on public.wishlist_items
for each row execute function public.prevent_wishlist_items_immutable_update();

create index if not exists wishlist_items_couple_id_idx
on public.wishlist_items (couple_id);

create index if not exists wishlist_items_couple_created_at_idx
on public.wishlist_items (couple_id, created_at desc);

create index if not exists wishlist_items_created_by_idx
on public.wishlist_items (created_by);

alter table public.wishlist_items enable row level security;

drop policy if exists "Authenticated users can read wishlist items"
on public.wishlist_items;
drop policy if exists "Users can insert their own wishlist items"
on public.wishlist_items;
drop policy if exists "Authenticated users can update wishlist items"
on public.wishlist_items;
drop policy if exists "Authenticated users can delete wishlist items"
on public.wishlist_items;

create policy "Couple members can read wishlist items"
on public.wishlist_items
for select
to authenticated
using (public.wishlist_couple_allows_client_access(couple_id));

create policy "Couple members can insert wishlist items"
on public.wishlist_items
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and user_id = auth.uid()
  and user_id = created_by
  and public.wishlist_couple_allows_client_access(couple_id)
);

create policy "Couple members can update wishlist items"
on public.wishlist_items
for update
to authenticated
using (public.wishlist_couple_allows_client_access(couple_id))
with check (
  public.wishlist_couple_allows_client_access(couple_id)
  and couple_id = public.current_couple_id()
);

create policy "Couple members can delete wishlist items"
on public.wishlist_items
for delete
to authenticated
using (public.wishlist_couple_allows_client_access(couple_id));

revoke all on table public.wishlist_items from anon, authenticated;

grant select (
  id,
  user_id,
  couple_id,
  created_by,
  category,
  title,
  notes,
  planned_event_id,
  planned_for,
  created_at,
  updated_at
) on table public.wishlist_items to authenticated;

grant insert (
  user_id,
  category,
  title,
  notes,
  planned_event_id,
  planned_for
) on table public.wishlist_items to authenticated;

grant update (
  category,
  title,
  notes,
  planned_event_id,
  planned_for,
  updated_at
) on table public.wishlist_items to authenticated;

grant delete on table public.wishlist_items to authenticated;

grant all on table public.wishlist_items to service_role;

revoke execute on function public.wishlist_couple_allows_client_access(uuid)
from public;
revoke execute on function public.wishlist_couple_allows_client_access(uuid)
from anon;
revoke execute on function public.prevent_wishlist_items_immutable_update()
from public;
revoke execute on function public.prevent_wishlist_items_immutable_update()
from anon;

grant execute on function public.wishlist_couple_allows_client_access(uuid)
to authenticated;
grant execute on function public.wishlist_couple_allows_client_access(uuid)
to service_role;
grant execute on function public.prevent_wishlist_items_immutable_update()
to service_role;

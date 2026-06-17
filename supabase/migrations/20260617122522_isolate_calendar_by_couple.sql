do $$
begin
  if exists (select 1 from public.calendar_events limit 1)
    or exists (select 1 from public.calendar_interactions limit 1)
    or exists (select 1 from public.calendar_event_photos limit 1)
    or exists (select 1 from public.calendar_day_memories limit 1)
  then
    raise exception using
      message = 'Legacy Calendar data detected in calendar_events, calendar_interactions, calendar_event_photos, or calendar_day_memories. A specific data migration is required; this migration must not be applied directly to the private application backend; rows will not be reassigned or deleted automatically.';
  end if;
end $$;

alter table public.calendar_events
  add column if not exists couple_id uuid,
  add column if not exists created_by uuid;

alter table public.calendar_interactions
  add column if not exists couple_id uuid,
  add column if not exists created_by uuid;

alter table public.calendar_event_photos
  add column if not exists couple_id uuid,
  add column if not exists created_by uuid;

alter table public.calendar_day_memories
  add column if not exists couple_id uuid,
  add column if not exists created_by uuid;

alter table public.calendar_events
  alter column user_id set default auth.uid(),
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid(),
  alter column couple_id set not null,
  alter column created_by set not null;

alter table public.calendar_interactions
  alter column user_id set default auth.uid(),
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid(),
  alter column couple_id set not null,
  alter column created_by set not null;

alter table public.calendar_event_photos
  alter column user_id set default auth.uid(),
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid(),
  alter column couple_id set not null,
  alter column created_by set not null;

alter table public.calendar_day_memories
  alter column user_id set default auth.uid(),
  alter column couple_id set default public.current_couple_id(),
  alter column created_by set default auth.uid(),
  alter column couple_id set not null,
  alter column created_by set not null;

drop index if exists public.calendar_events_source_key_unique;
drop index if exists public.calendar_events_user_source_key_unique;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_id_couple_id_unique
    unique (id, couple_id);
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_interactions
    add constraint calendar_interactions_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_interactions
    add constraint calendar_interactions_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_event_photos
    add constraint calendar_event_photos_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_event_photos
    add constraint calendar_event_photos_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_event_photos
    add constraint calendar_event_photos_event_couple_fkey
    foreign key (event_id, couple_id)
    references public.calendar_events (id, couple_id)
    on delete cascade;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_couple_id_fkey
    foreign key (couple_id)
    references public.couples (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_created_by_fkey
    foreign key (created_by)
    references auth.users (id)
    on delete restrict;
exception
  when duplicate_object then null;
end $$;

alter table public.wishlist_items
  drop constraint if exists wishlist_items_planned_event_id_fkey;

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_planned_event_couple_fkey
    foreign key (planned_event_id, couple_id)
    references public.calendar_events (id, couple_id)
    on delete set null (planned_event_id);
exception
  when duplicate_object then null;
end $$;

create unique index if not exists calendar_events_couple_source_key_unique
on public.calendar_events (couple_id, source_key)
where source_key is not null;

create index if not exists calendar_events_couple_date_idx
on public.calendar_events (couple_id, event_date, created_at desc);

create index if not exists calendar_events_created_by_idx
on public.calendar_events (created_by);

create index if not exists calendar_interactions_couple_target_idx
on public.calendar_interactions (couple_id, target_type, target_id);

create index if not exists calendar_interactions_created_by_idx
on public.calendar_interactions (created_by);

create index if not exists calendar_event_photos_couple_event_idx
on public.calendar_event_photos (couple_id, event_id, created_at);

create index if not exists calendar_event_photos_created_by_idx
on public.calendar_event_photos (created_by);

create index if not exists calendar_day_memories_couple_date_idx
on public.calendar_day_memories (couple_id, memory_date);

create index if not exists calendar_day_memories_created_by_idx
on public.calendar_day_memories (created_by);

create index if not exists wishlist_items_planned_event_couple_idx
on public.wishlist_items (planned_event_id, couple_id)
where planned_event_id is not null;

create or replace function public.calendar_couple_allows_client_access(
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

create or replace function public.prevent_calendar_events_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'calendar_events.id is immutable';
  end if;
  if new.user_id is distinct from old.user_id then
    raise exception 'calendar_events.user_id is immutable';
  end if;
  if new.couple_id is distinct from old.couple_id then
    raise exception 'calendar_events.couple_id is immutable';
  end if;
  if new.created_by is distinct from old.created_by then
    raise exception 'calendar_events.created_by is immutable';
  end if;
  if new.created_at is distinct from old.created_at then
    raise exception 'calendar_events.created_at is immutable';
  end if;
  return new;
end;
$$;

create or replace function public.prevent_calendar_interactions_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'calendar_interactions.id is immutable';
  end if;
  if new.user_id is distinct from old.user_id then
    raise exception 'calendar_interactions.user_id is immutable';
  end if;
  if new.couple_id is distinct from old.couple_id then
    raise exception 'calendar_interactions.couple_id is immutable';
  end if;
  if new.created_by is distinct from old.created_by then
    raise exception 'calendar_interactions.created_by is immutable';
  end if;
  if new.created_at is distinct from old.created_at then
    raise exception 'calendar_interactions.created_at is immutable';
  end if;
  return new;
end;
$$;

create or replace function public.validate_calendar_interaction_target()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  target_event_id uuid;
begin
  if new.target_type <> 'plan_detail' then
    return new;
  end if;

  begin
    target_event_id := new.target_id::uuid;
  exception
    when invalid_text_representation then
      raise exception 'calendar_interactions.target_id must be a Calendar event id for plan_detail targets';
  end;

  if not exists (
    select 1
    from public.calendar_events
    where public.calendar_events.id = target_event_id
      and public.calendar_events.couple_id = new.couple_id
  ) then
    raise exception 'calendar_interactions target event must belong to the same couple';
  end if;

  return new;
end;
$$;

create or replace function public.prevent_calendar_event_photos_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'calendar_event_photos.id is immutable';
  end if;
  if new.event_id is distinct from old.event_id then
    raise exception 'calendar_event_photos.event_id is immutable';
  end if;
  if new.user_id is distinct from old.user_id then
    raise exception 'calendar_event_photos.user_id is immutable';
  end if;
  if new.couple_id is distinct from old.couple_id then
    raise exception 'calendar_event_photos.couple_id is immutable';
  end if;
  if new.created_by is distinct from old.created_by then
    raise exception 'calendar_event_photos.created_by is immutable';
  end if;
  if new.created_at is distinct from old.created_at then
    raise exception 'calendar_event_photos.created_at is immutable';
  end if;
  return new;
end;
$$;

create or replace function public.prevent_calendar_day_memories_immutable_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.id is distinct from old.id then
    raise exception 'calendar_day_memories.id is immutable';
  end if;
  if new.user_id is distinct from old.user_id then
    raise exception 'calendar_day_memories.user_id is immutable';
  end if;
  if new.couple_id is distinct from old.couple_id then
    raise exception 'calendar_day_memories.couple_id is immutable';
  end if;
  if new.created_by is distinct from old.created_by then
    raise exception 'calendar_day_memories.created_by is immutable';
  end if;
  if new.created_at is distinct from old.created_at then
    raise exception 'calendar_day_memories.created_at is immutable';
  end if;
  return new;
end;
$$;

drop trigger if exists calendar_events_prevent_immutable_update
on public.calendar_events;
create trigger calendar_events_prevent_immutable_update
before update on public.calendar_events
for each row execute function public.prevent_calendar_events_immutable_update();

drop trigger if exists calendar_interactions_prevent_immutable_update
on public.calendar_interactions;
create trigger calendar_interactions_prevent_immutable_update
before update on public.calendar_interactions
for each row execute function public.prevent_calendar_interactions_immutable_update();

drop trigger if exists calendar_interactions_validate_target
on public.calendar_interactions;
create trigger calendar_interactions_validate_target
before insert or update on public.calendar_interactions
for each row execute function public.validate_calendar_interaction_target();

drop trigger if exists calendar_event_photos_prevent_immutable_update
on public.calendar_event_photos;
create trigger calendar_event_photos_prevent_immutable_update
before update on public.calendar_event_photos
for each row execute function public.prevent_calendar_event_photos_immutable_update();

drop trigger if exists calendar_day_memories_prevent_immutable_update
on public.calendar_day_memories;
create trigger calendar_day_memories_prevent_immutable_update
before update on public.calendar_day_memories
for each row execute function public.prevent_calendar_day_memories_immutable_update();

drop policy if exists "Authenticated users can read calendar events"
on public.calendar_events;
drop policy if exists "Users can insert their own calendar events"
on public.calendar_events;
drop policy if exists "Authenticated users can update calendar events"
on public.calendar_events;
drop policy if exists "Authenticated users can delete calendar events"
on public.calendar_events;

create policy "Couple members can read calendar events"
on public.calendar_events
for select
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

create policy "Couple members can insert calendar events"
on public.calendar_events
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and user_id = auth.uid()
  and user_id = created_by
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can update calendar events"
on public.calendar_events
for update
to authenticated
using (public.calendar_couple_allows_client_access(couple_id))
with check (
  public.calendar_couple_allows_client_access(couple_id)
  and couple_id = public.current_couple_id()
);

create policy "Couple members can delete calendar events"
on public.calendar_events
for delete
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

drop policy if exists "Authenticated users can read calendar interactions"
on public.calendar_interactions;
drop policy if exists "Users can insert their own calendar interactions"
on public.calendar_interactions;
drop policy if exists "Users can update their own calendar interactions"
on public.calendar_interactions;

create policy "Couple members can read calendar interactions"
on public.calendar_interactions
for select
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

create policy "Couple members can insert calendar interactions"
on public.calendar_interactions
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and user_id = auth.uid()
  and user_id = created_by
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can update calendar interactions"
on public.calendar_interactions
for update
to authenticated
using (
  user_id = auth.uid()
  and public.calendar_couple_allows_client_access(couple_id)
)
with check (
  user_id = auth.uid()
  and couple_id = public.current_couple_id()
  and public.calendar_couple_allows_client_access(couple_id)
);

drop policy if exists "Authenticated users can read calendar event photos"
on public.calendar_event_photos;
drop policy if exists "Users can insert their own calendar event photos"
on public.calendar_event_photos;
drop policy if exists "Authenticated users can update calendar event photos"
on public.calendar_event_photos;
drop policy if exists "Authenticated users can delete calendar event photos"
on public.calendar_event_photos;

create policy "Couple members can read calendar event photos"
on public.calendar_event_photos
for select
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

create policy "Couple members can insert calendar event photos"
on public.calendar_event_photos
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and user_id = auth.uid()
  and user_id = created_by
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can update calendar event photos"
on public.calendar_event_photos
for update
to authenticated
using (public.calendar_couple_allows_client_access(couple_id))
with check (
  couple_id = public.current_couple_id()
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can delete calendar event photos"
on public.calendar_event_photos
for delete
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

drop policy if exists "Authenticated users can read calendar day memories"
on public.calendar_day_memories;
drop policy if exists "Users can insert their own calendar day memories"
on public.calendar_day_memories;
drop policy if exists "Authenticated users can update calendar day memories"
on public.calendar_day_memories;
drop policy if exists "Authenticated users can delete calendar day memories"
on public.calendar_day_memories;

create policy "Couple members can read calendar day memories"
on public.calendar_day_memories
for select
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

create policy "Couple members can insert calendar day memories"
on public.calendar_day_memories
for insert
to authenticated
with check (
  public.current_couple_id() is not null
  and couple_id = public.current_couple_id()
  and created_by = auth.uid()
  and user_id = auth.uid()
  and user_id = created_by
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can update calendar day memories"
on public.calendar_day_memories
for update
to authenticated
using (public.calendar_couple_allows_client_access(couple_id))
with check (
  couple_id = public.current_couple_id()
  and public.calendar_couple_allows_client_access(couple_id)
);

create policy "Couple members can delete calendar day memories"
on public.calendar_day_memories
for delete
to authenticated
using (public.calendar_couple_allows_client_access(couple_id));

revoke all on table public.calendar_events from anon, authenticated;
revoke all on table public.calendar_interactions from anon, authenticated;
revoke all on table public.calendar_event_photos from anon, authenticated;
revoke all on table public.calendar_day_memories from anon, authenticated;

grant select (
  id, user_id, couple_id, created_by, title, notes, source_key, plan_status,
  event_date, end_date, event_time, location, latitude, longitude, created_at,
  updated_at
) on table public.calendar_events to authenticated;
grant insert (
  user_id, title, notes, source_key, plan_status, event_date, end_date,
  event_time, location, latitude, longitude, updated_at
) on table public.calendar_events to authenticated;
grant update (
  title, notes, source_key, plan_status, event_date, end_date, event_time,
  location, latitude, longitude, updated_at
) on table public.calendar_events to authenticated;
grant delete on table public.calendar_events to authenticated;

grant select (
  id, user_id, couple_id, created_by, target_type, target_id,
  interaction_count, created_at, updated_at
) on table public.calendar_interactions to authenticated;
grant insert (
  user_id, target_type, target_id, interaction_count, updated_at
) on table public.calendar_interactions to authenticated;
grant update (
  interaction_count, updated_at
) on table public.calendar_interactions to authenticated;

grant select (
  id, event_id, user_id, couple_id, created_by, photo_path, photo_date,
  created_at, updated_at
) on table public.calendar_event_photos to authenticated;
grant insert (
  event_id, user_id, photo_path, photo_date, updated_at
) on table public.calendar_event_photos to authenticated;
grant update (
  photo_path, photo_date, updated_at
) on table public.calendar_event_photos to authenticated;
grant delete on table public.calendar_event_photos to authenticated;

grant select (
  id, user_id, couple_id, created_by, memory_date, photo_path, memory_note,
  song_title, song_artist, song_url, song_preview_url, song_cover_url,
  song_clip_start_ms, song_clip_end_ms, created_at, updated_at
) on table public.calendar_day_memories to authenticated;
grant insert (
  user_id, memory_date, photo_path, memory_note, song_title, song_artist,
  song_url, song_preview_url, song_cover_url, song_clip_start_ms,
  song_clip_end_ms, updated_at
) on table public.calendar_day_memories to authenticated;
grant update (
  photo_path, memory_note, song_title, song_artist, song_url,
  song_preview_url, song_cover_url, song_clip_start_ms, song_clip_end_ms,
  updated_at
) on table public.calendar_day_memories to authenticated;
grant delete on table public.calendar_day_memories to authenticated;

grant all on table public.calendar_events to service_role;
grant all on table public.calendar_interactions to service_role;
grant all on table public.calendar_event_photos to service_role;
grant all on table public.calendar_day_memories to service_role;

revoke execute on function public.calendar_couple_allows_client_access(uuid)
from public;
revoke execute on function public.calendar_couple_allows_client_access(uuid)
from anon;
revoke execute on function public.prevent_calendar_events_immutable_update()
from public;
revoke execute on function public.prevent_calendar_events_immutable_update()
from anon;
revoke execute on function public.prevent_calendar_interactions_immutable_update()
from public;
revoke execute on function public.prevent_calendar_interactions_immutable_update()
from anon;
revoke execute on function public.validate_calendar_interaction_target()
from public;
revoke execute on function public.validate_calendar_interaction_target()
from anon;
revoke execute on function public.prevent_calendar_event_photos_immutable_update()
from public;
revoke execute on function public.prevent_calendar_event_photos_immutable_update()
from anon;
revoke execute on function public.prevent_calendar_day_memories_immutable_update()
from public;
revoke execute on function public.prevent_calendar_day_memories_immutable_update()
from anon;

grant execute on function public.calendar_couple_allows_client_access(uuid)
to authenticated;
grant execute on function public.calendar_couple_allows_client_access(uuid)
to service_role;
grant execute on function public.prevent_calendar_events_immutable_update()
to service_role;
grant execute on function public.prevent_calendar_interactions_immutable_update()
to service_role;
grant execute on function public.validate_calendar_interaction_target()
to service_role;
grant execute on function public.prevent_calendar_event_photos_immutable_update()
to service_role;
grant execute on function public.prevent_calendar_day_memories_immutable_update()
to service_role;

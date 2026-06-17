do $$
begin
  if exists (
    select 1
    from storage.objects
    where bucket_id in ('calendar-day-photos', 'calendar-event-photos')
    limit 1
  ) then
    raise exception using
      message = 'Legacy Calendar Storage objects detected in calendar-day-photos or calendar-event-photos. A specific object migration is required; this migration must not be applied directly to the private application backend; objects will not be deleted, renamed, or assigned ownership automatically.';
  end if;

  if exists (
    select 1
    from public.calendar_event_photos
    where photo_path is not null
    limit 1
  ) or exists (
    select 1
    from public.calendar_day_memories
    where photo_path is not null
    limit 1
  ) then
    raise exception using
      message = 'Legacy Calendar photo references detected in PostgreSQL. A specific data migration is required; this migration must not infer couple ownership from legacy paths or public URLs.';
  end if;
end $$;

alter table public.calendar_event_photos
  add column if not exists photo_bucket_id text;

alter table public.calendar_day_memories
  add column if not exists photo_bucket_id text;

alter table public.calendar_event_photos
  alter column photo_bucket_id set default 'calendar-event-photos',
  alter column photo_bucket_id set not null;

comment on column public.calendar_event_photos.photo_bucket_id
is 'Private Supabase Storage bucket for the event photo object. The object path is stored in photo_path.';

comment on column public.calendar_day_memories.photo_bucket_id
is 'Private Supabase Storage bucket for the day photo object. Null when the memory has no photo.';

do $$
begin
  alter table public.calendar_event_photos
    add constraint calendar_event_photos_storage_bucket_check
    check (photo_bucket_id = 'calendar-event-photos');
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_storage_reference_check
    check (
      (photo_path is null and photo_bucket_id is null)
      or (
        photo_path is not null
        and photo_bucket_id = 'calendar-day-photos'
      )
    );
exception
  when duplicate_object then null;
end $$;

insert into storage.buckets (id, name, public, file_size_limit)
values
  ('calendar-day-photos', 'calendar-day-photos', false, 262144),
  ('calendar-event-photos', 'calendar-event-photos', false, 262144)
on conflict (id) do update
set public = false,
    file_size_limit = coalesce(storage.buckets.file_size_limit, excluded.file_size_limit);

create or replace function public.calendar_storage_object_is_accessible(
  target_bucket_id text,
  object_name text
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  parts text[];
  path_couple_id uuid;
  resource_id uuid;
begin
  if auth.uid() is null then
    return false;
  end if;

  if target_bucket_id not in ('calendar-day-photos', 'calendar-event-photos') then
    return false;
  end if;

  if object_name is null
    or object_name = ''
    or object_name like '%//%'
    or object_name like '/%'
    or object_name like '%/'
    or object_name like 'http://%'
    or object_name like 'https://%'
  then
    return false;
  end if;

  parts := string_to_array(object_name, '/');
  if array_length(parts, 1) <> 4 then
    return false;
  end if;

  if parts[1] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    or parts[3] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    or parts[4] is null
    or length(trim(parts[4])) = 0
    or length(parts[4]) > 180
  then
    return false;
  end if;

  path_couple_id := parts[1]::uuid;
  resource_id := parts[3]::uuid;

  if path_couple_id <> public.current_couple_id() then
    return false;
  end if;

  if not public.calendar_couple_allows_client_access(path_couple_id) then
    return false;
  end if;

  if target_bucket_id = 'calendar-event-photos' then
    if parts[2] <> 'events' then
      return false;
    end if;

    return exists (
      select 1
      from public.calendar_events
      where public.calendar_events.id = resource_id
        and public.calendar_events.couple_id = path_couple_id
    );
  end if;

  if parts[2] <> 'days' then
    return false;
  end if;

  return exists (
    select 1
    from public.calendar_day_memories
    where public.calendar_day_memories.id = resource_id
      and public.calendar_day_memories.couple_id = path_couple_id
  );
end;
$$;

create or replace function public.calendar_storage_path_matches_resource(
  target_bucket_id text,
  object_name text,
  target_couple_id uuid,
  expected_resource_type text,
  expected_resource_id uuid
)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  parts text[];
begin
  if target_bucket_id not in ('calendar-day-photos', 'calendar-event-photos') then
    return false;
  end if;

  if object_name is null
    or object_name = ''
    or object_name like '%//%'
    or object_name like '/%'
    or object_name like '%/'
    or object_name like 'http://%'
    or object_name like 'https://%'
  then
    return false;
  end if;

  parts := string_to_array(object_name, '/');
  if array_length(parts, 1) <> 4 then
    return false;
  end if;

  if parts[1] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    or parts[3] !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    or parts[4] is null
    or length(trim(parts[4])) = 0
    or length(parts[4]) > 180
  then
    return false;
  end if;

  return parts[1]::uuid = target_couple_id
    and parts[2] = expected_resource_type
    and parts[3]::uuid = expected_resource_id
    and exists (
      select 1
      from storage.objects
      where storage.objects.bucket_id = target_bucket_id
        and storage.objects.name = object_name
    );
end;
$$;

create or replace function public.calendar_event_photo_storage_reference_valid()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.photo_bucket_id <> 'calendar-event-photos' then
    raise exception 'calendar_event_photos.photo_bucket_id must be calendar-event-photos';
  end if;

  if not public.calendar_storage_path_matches_resource(
    new.photo_bucket_id,
    new.photo_path,
    new.couple_id,
    'events',
    new.event_id
  ) then
    raise exception 'calendar_event_photos.photo_path must match row couple_id and event_id and reference an existing private Storage object';
  end if;

  return new;
end;
$$;

create or replace function public.calendar_day_memory_storage_reference_valid()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.photo_path is null then
    if new.photo_bucket_id is not null then
      raise exception 'calendar_day_memories.photo_bucket_id must be null without photo_path';
    end if;
    return new;
  end if;

  if new.photo_bucket_id <> 'calendar-day-photos' then
    raise exception 'calendar_day_memories.photo_bucket_id must be calendar-day-photos when photo_path is present';
  end if;

  if not public.calendar_storage_path_matches_resource(
    new.photo_bucket_id,
    new.photo_path,
    new.couple_id,
    'days',
    new.id
  ) then
    raise exception 'calendar_day_memories.photo_path must match row couple_id and memory id and reference an existing private Storage object';
  end if;

  return new;
end;
$$;

drop trigger if exists calendar_event_photos_validate_storage_reference
on public.calendar_event_photos;
create trigger calendar_event_photos_validate_storage_reference
before insert or update of photo_bucket_id, photo_path, event_id, couple_id
on public.calendar_event_photos
for each row execute function public.calendar_event_photo_storage_reference_valid();

drop trigger if exists calendar_day_memories_validate_storage_reference
on public.calendar_day_memories;
create trigger calendar_day_memories_validate_storage_reference
before insert or update of photo_bucket_id, photo_path, id, couple_id
on public.calendar_day_memories
for each row execute function public.calendar_day_memory_storage_reference_valid();

drop policy if exists "Authenticated users can read calendar day photos"
on storage.objects;
drop policy if exists "Users can insert their own calendar day photos"
on storage.objects;
drop policy if exists "Users can update their own calendar day photos"
on storage.objects;
drop policy if exists "Authenticated users can update calendar day photos"
on storage.objects;
drop policy if exists "Users can delete their own calendar day photos"
on storage.objects;
drop policy if exists "Authenticated users can delete calendar day photos"
on storage.objects;
drop policy if exists "Authenticated users can read calendar event photos"
on storage.objects;
drop policy if exists "Users can insert their own calendar event photos"
on storage.objects;
drop policy if exists "Authenticated users can update calendar event photos"
on storage.objects;
drop policy if exists "Authenticated users can delete calendar event photos"
on storage.objects;

create policy "Calendar day photos are readable by active couple members"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'calendar-day-photos'
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

create policy "Calendar event photos are readable by active couple members"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'calendar-event-photos'
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

create policy "Calendar day photos can be inserted by active couple members"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'calendar-day-photos'
  and owner = auth.uid()
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

create policy "Calendar event photos can be inserted by active couple members"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'calendar-event-photos'
  and owner = auth.uid()
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

create policy "Calendar day photos cannot be renamed or overwritten"
on storage.objects
for update
to authenticated
using (false)
with check (false);

create policy "Calendar event photos cannot be renamed or overwritten"
on storage.objects
for update
to authenticated
using (false)
with check (false);

create policy "Calendar day photos can be deleted by active couple members"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'calendar-day-photos'
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

create policy "Calendar event photos can be deleted by active couple members"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'calendar-event-photos'
  and public.calendar_storage_object_is_accessible(bucket_id, name)
);

grant select (photo_bucket_id) on table public.calendar_event_photos to authenticated;
grant insert (photo_bucket_id) on table public.calendar_event_photos to authenticated;
grant update (photo_bucket_id) on table public.calendar_event_photos to authenticated;

grant select (photo_bucket_id) on table public.calendar_day_memories to authenticated;
grant insert (photo_bucket_id) on table public.calendar_day_memories to authenticated;
grant update (photo_bucket_id) on table public.calendar_day_memories to authenticated;

revoke execute on function public.calendar_storage_object_is_accessible(text, text)
from public;
revoke execute on function public.calendar_storage_object_is_accessible(text, text)
from anon;
revoke execute on function public.calendar_storage_path_matches_resource(text, text, uuid, text, uuid)
from public;
revoke execute on function public.calendar_storage_path_matches_resource(text, text, uuid, text, uuid)
from anon;
revoke execute on function public.calendar_event_photo_storage_reference_valid()
from public;
revoke execute on function public.calendar_event_photo_storage_reference_valid()
from anon;
revoke execute on function public.calendar_day_memory_storage_reference_valid()
from public;
revoke execute on function public.calendar_day_memory_storage_reference_valid()
from anon;

grant execute on function public.calendar_storage_object_is_accessible(text, text)
to authenticated;
grant execute on function public.calendar_storage_object_is_accessible(text, text)
to service_role;
grant execute on function public.calendar_storage_path_matches_resource(text, text, uuid, text, uuid)
to authenticated;
grant execute on function public.calendar_storage_path_matches_resource(text, text, uuid, text, uuid)
to service_role;
grant execute on function public.calendar_event_photo_storage_reference_valid()
to service_role;
grant execute on function public.calendar_day_memory_storage_reference_valid()
to service_role;

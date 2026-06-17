begin;

select plan(80);

insert into auth.users (
  id,
  instance_id,
  aud,
  role,
  email,
  encrypted_password,
  email_confirmed_at,
  raw_app_meta_data,
  raw_user_meta_data,
  created_at,
  updated_at
)
values
  (
    '20000000-0000-0000-0000-00000000000a',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'calendar-a@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Calendar A"}'::jsonb,
    now(),
    now()
  ),
  (
    '20000000-0000-0000-0000-00000000000b',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'calendar-b@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Calendar B"}'::jsonb,
    now(),
    now()
  ),
  (
    '20000000-0000-0000-0000-00000000000c',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'calendar-c@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Calendar C"}'::jsonb,
    now(),
    now()
  ),
  (
    '20000000-0000-0000-0000-00000000000d',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'calendar-d@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Calendar D"}'::jsonb,
    now(),
    now()
  ),
  (
    '20000000-0000-0000-0000-00000000000e',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'calendar-e@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Calendar E"}'::jsonb,
    now(),
    now()
  );

select has_column('public', 'calendar_events', 'couple_id', 'calendar_events.couple_id exists');
select has_column('public', 'calendar_events', 'created_by', 'calendar_events.created_by exists');
select has_column('public', 'calendar_interactions', 'couple_id', 'calendar_interactions.couple_id exists');
select has_column('public', 'calendar_event_photos', 'couple_id', 'calendar_event_photos.couple_id exists');
select has_column('public', 'calendar_day_memories', 'couple_id', 'calendar_day_memories.couple_id exists');
select col_not_null('public', 'calendar_events', 'couple_id', 'calendar_events.couple_id is not null');
select col_not_null('public', 'calendar_events', 'created_by', 'calendar_events.created_by is not null');
select col_not_null('public', 'calendar_event_photos', 'couple_id', 'calendar_event_photos.couple_id is not null');
select col_not_null('public', 'calendar_day_memories', 'created_by', 'calendar_day_memories.created_by is not null');

select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.calendar_events'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.calendar_events'::regclass
          and attname = 'couple_id'
      )
  ), '') like '%current_couple_id%',
  'calendar_events.couple_id defaults from current_couple_id()'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.calendar_events'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.calendar_events'::regclass
          and attname = 'created_by'
      )
  ), '') like '%auth.uid%',
  'calendar_events.created_by defaults from auth.uid()'
);

select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'calendar_events_id_couple_id_unique'
      and conrelid = 'public.calendar_events'::regclass
  ),
  'calendar_events has unique key for composite references'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'calendar_event_photos_event_couple_fkey'
      and confrelid = 'public.calendar_events'::regclass
      and confdeltype = 'c'
  ),
  'calendar_event_photos references event and couple together'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'wishlist_items_planned_event_couple_fkey'
      and conrelid = 'public.wishlist_items'::regclass
      and confrelid = 'public.calendar_events'::regclass
      and confdeltype = 'n'
  ),
  'wishlist planned_event_id is protected by composite FK'
);
select ok(
  not exists (
    select 1
    from pg_constraint
    where conname = 'wishlist_items_planned_event_id_fkey'
      and conrelid = 'public.wishlist_items'::regclass
  ),
  'legacy wishlist planned_event_id-only FK was removed'
);

select ok(to_regclass('public.calendar_events_couple_source_key_unique') is not null, 'calendar couple source_key unique index exists');
select ok(to_regclass('public.calendar_events_couple_date_idx') is not null, 'calendar couple date index exists');
select ok(to_regclass('public.calendar_event_photos_couple_event_idx') is not null, 'event photos couple event index exists');
select ok(to_regclass('public.wishlist_items_planned_event_couple_idx') is not null, 'wishlist planned event couple index exists');
select ok((select relrowsecurity from pg_class where oid = 'public.calendar_events'::regclass), 'calendar_events RLS is enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.calendar_event_photos'::regclass), 'calendar_event_photos RLS is enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.calendar_day_memories'::regclass), 'calendar_day_memories RLS is enabled');

select ok(
  exists (
    select 1
    from pg_trigger
    where tgname = 'calendar_events_prevent_immutable_update'
      and tgrelid = 'public.calendar_events'::regclass
      and not tgisinternal
  ),
  'calendar event immutability trigger exists'
);
select ok(
  exists (
    select 1
    from pg_trigger
    where tgname = 'calendar_interactions_validate_target'
      and tgrelid = 'public.calendar_interactions'::regclass
      and not tgisinternal
  ),
  'calendar interaction target validation trigger exists'
);
select is(
  (
    select count(*)::integer
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename in (
        'calendar_events',
        'calendar_interactions',
        'calendar_event_photos',
        'calendar_day_memories'
      )
  ),
  4,
  'calendar Realtime publications are preserved once per table'
);

select ok(not has_table_privilege('anon', 'public.calendar_events', 'select'), 'anon has no calendar event table privileges');
select ok(has_table_privilege('authenticated', 'public.calendar_events', 'select, insert, update, delete'), 'authenticated has expected calendar event table privileges');
select ok(
  not has_column_privilege('authenticated', 'public.calendar_events', 'couple_id', 'update')
  and not has_column_privilege('authenticated', 'public.calendar_events', 'created_by', 'update')
  and not has_column_privilege('authenticated', 'public.calendar_events', 'user_id', 'update')
  and has_column_privilege('authenticated', 'public.calendar_events', 'title', 'update'),
  'authenticated can update event content but not ownership'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_ab', public.create_couple()::text, true);
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date)
     values ('forming event', '2026-07-01', '2026-07-01') $$,
  'forming owner can insert calendar event without ownership columns'
);
select set_config('test.event_ab', id::text, true)
from public.calendar_events
where title = 'forming event';
select is(
  (
    select couple_id
    from public.calendar_events
    where id = current_setting('test.event_ab')::uuid
  ),
  current_setting('test.couple_ab')::uuid,
  'calendar event receives current couple automatically'
);
select ok(
  exists (
    select 1
    from public.calendar_events
    where id = current_setting('test.event_ab')::uuid
      and user_id = created_by
      and created_by = '20000000-0000-0000-0000-00000000000a'::uuid
  ),
  'calendar event user_id and created_by default to auth.uid()'
);
select is((select count(*)::integer from public.calendar_events), 1, 'forming owner can read own event');
select set_config('test.token_ab', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_ab')), current_setting('test.couple_ab')::uuid, 'B accepts AB invite');
select is(
  (
    select count(*)::integer
    from public.calendar_events
    where id = current_setting('test.event_ab')::uuid
  ),
  1,
  'partner can read event created during forming'
);
select lives_ok(
  $$ insert into public.calendar_events (user_id, title, event_date, end_date)
     values ('20000000-0000-0000-0000-00000000000b', 'partner event', '2026-07-02', '2026-07-02') $$,
  'partner can insert into active couple'
);
select set_config('test.event_b', id::text, true)
from public.calendar_events
where title = 'partner event';

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select set_config('test.token_cd', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_cd')), current_setting('test.couple_cd')::uuid, 'D accepts CD invite');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('other couple event', '2026-08-01', '2026-08-01', 'shared-source') $$,
  'C can insert event into couple CD'
);
select set_config('test.event_cd', id::text, true)
from public.calendar_events
where title = 'other couple event';
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('same source in same couple blocked seed', '2026-08-02', '2026-08-02', 'unique-in-cd') $$,
  'C can insert unique source in CD'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('same source other couple', '2026-08-03', '2026-08-03', 'shared-source') $$,
  'same source_key can exist in another couple'
);
select is(
  (
    select count(*)::integer
    from public.calendar_events
    where couple_id = current_setting('test.couple_cd')::uuid
  ),
  0,
  'A cannot read CD events'
);
select throws_like(
  format(
    $$ insert into public.calendar_events (user_id, couple_id, title, event_date)
       values ('20000000-0000-0000-0000-00000000000a', %L, 'spoof couple', '2026-09-01') $$,
    current_setting('test.couple_cd')
  ),
  '%permission denied%',
  'A cannot insert with foreign couple_id because column is not granted'
);
select throws_like(
  $$ insert into public.calendar_events (user_id, created_by, title, event_date)
     values ('20000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000b', 'spoof author', '2026-09-01') $$,
  '%permission denied%',
  'A cannot insert with foreign created_by because column is not granted'
);
select throws_like(
  $$ insert into public.calendar_events (user_id, title, event_date)
     values ('20000000-0000-0000-0000-00000000000b', 'spoof legacy user', '2026-09-01') $$,
  '%violates row-level security%',
  'A cannot spoof legacy user_id'
);

select lives_ok(
  format($$ update public.calendar_events set notes = 'updated by A' where id = %L $$, current_setting('test.event_ab')),
  'A can update mutable event content'
);
select throws_like(
  format($$ update public.calendar_events set couple_id = %L where id = %L $$, current_setting('test.couple_cd'), current_setting('test.event_ab')),
  '%permission denied%',
  'authenticated cannot update event couple_id'
);

reset role;
select throws_like(
  format($$ update public.calendar_events set created_by = '20000000-0000-0000-0000-00000000000b' where id = %L $$, current_setting('test.event_ab')),
  '%calendar_events.created_by is immutable%',
  'administrative update cannot change event created_by'
);
select throws_like(
  format($$ update public.calendar_events set user_id = '20000000-0000-0000-0000-00000000000b' where id = %L $$, current_setting('test.event_ab')),
  '%calendar_events.user_id is immutable%',
  'administrative update cannot change legacy event user_id'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  format($$ update public.calendar_events set title = 'updated by B' where id = %L $$, current_setting('test.event_ab')),
  'B can update shared AB event'
);
with deleted as (
  delete from public.calendar_events
  where id = current_setting('test.event_b')::uuid
  returning 1
)
select is(count(*)::integer, 1, 'B can delete shared AB event')
from deleted;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with updated as (
  update public.calendar_events
  set title = 'bad cross update'
  where id = current_setting('test.event_ab')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'C cross-couple update affects zero rows')
from updated;
with deleted as (
  delete from public.calendar_events
  where id = current_setting('test.event_ab')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'C cross-couple delete affects zero rows')
from deleted;

select set_config('test.photo_path_cd', current_setting('test.couple_cd') || '/events/' || current_setting('test.event_cd') || '/photo.jpg', true);
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.photo_path_cd')),
  'C can upload storage object for own event photo'
);
select lives_ok(
  format($$ insert into public.calendar_event_photos (event_id, photo_path, photo_date) values (%L, %L, '2026-08-01') $$, current_setting('test.event_cd'), current_setting('test.photo_path_cd')),
  'C can insert photo for own event'
);
select set_config('test.photo_cd', id::text, true)
from public.calendar_event_photos
where event_id = current_setting('test.event_cd')::uuid;
select throws_like(
  format(
    $$ insert into public.calendar_event_photos (event_id, photo_path, photo_date)
       values (%L, %L, '2026-07-01') $$,
    current_setting('test.event_ab'),
    current_setting('test.couple_cd') || '/events/' || current_setting('test.event_ab') || '/photo.jpg'
  ),
  '%photo_path must match row couple_id and event_id and reference an existing private Storage object%',
  'photo cannot point to event from another couple'
);
select throws_like(
  format(
    $$ insert into public.calendar_event_photos (event_id, photo_path)
       values ('99999999-9999-9999-9999-999999999999', %L) $$,
    current_setting('test.couple_cd') || '/events/99999999-9999-9999-9999-999999999999/photo.jpg'
  ),
  '%photo_path must match row couple_id and event_id and reference an existing private Storage object%',
  'photo cannot point to missing event'
);
select lives_ok(
  format($$ insert into public.calendar_interactions (target_type, target_id) values ('plan_detail', %L) $$, current_setting('test.event_cd')),
  'C can insert interaction for own event target'
);
select throws_like(
  format($$ insert into public.calendar_interactions (target_type, target_id) values ('plan_detail', %L) $$, current_setting('test.event_ab')),
  '%target event must belong to the same couple%',
  'interaction cannot target another couple event'
);
select throws_like(
  $$ insert into public.calendar_interactions (target_type, target_id) values ('plan_detail', 'not-a-uuid') $$,
  '%must be a Calendar event id%',
  'plan_detail interaction requires uuid target'
);
select lives_ok(
  $$ insert into public.calendar_day_memories (memory_date)
     values ('2026-08-01') $$,
  'C can insert day memory in own couple'
);
select set_config('test.memory_cd', id::text, true)
from public.calendar_day_memories
where memory_date = '2026-08-01';
select set_config('test.day_photo_path_cd', current_setting('test.couple_cd') || '/days/' || current_setting('test.memory_cd') || '/photo.jpg', true);
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-day-photos', %L, auth.uid()) $$, current_setting('test.day_photo_path_cd')),
  'C can upload storage object for own day memory'
);
select lives_ok(
  format(
    $$ update public.calendar_day_memories
       set photo_bucket_id = 'calendar-day-photos',
           photo_path = %L
       where id = %L $$,
    current_setting('test.day_photo_path_cd'),
    current_setting('test.memory_cd')
  ),
  'C can attach valid private day photo reference'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_event_photos), 0, 'A cannot read CD event photos');
select is((select count(*)::integer from public.calendar_day_memories), 0, 'A cannot read CD day memories');
select throws_like(
  format($$ insert into public.calendar_interactions (target_type, target_id) values ('plan_detail', %L) $$, current_setting('test.event_cd')),
  '%target event must belong to the same couple%',
  'A cannot create interaction for CD event'
);

select lives_ok(
  $$ insert into public.wishlist_items (category, title, planned_event_id)
     values ('planes', 'wish AB', current_setting('test.event_ab')::uuid) $$,
  'Wishlist AB can point to event AB'
);
select set_config('test.wish_ab', id::text, true)
from public.wishlist_items
where title = 'wish AB';
select lives_ok(
  $$ insert into public.wishlist_items (category, title, planned_event_id)
     values ('planes', 'wish null', null) $$,
  'Wishlist can keep planned_event_id null'
);
select throws_like(
  format(
    $$ insert into public.wishlist_items (category, title, planned_event_id)
       values ('planes', 'cross wish insert', %L) $$,
    current_setting('test.event_cd')
  ),
  '%violates foreign key constraint "wishlist_items_planned_event_couple_fkey"%',
  'Wishlist AB cannot point to event CD on insert'
);
select throws_like(
  format(
    $$ update public.wishlist_items set planned_event_id = %L where id = %L $$,
    current_setting('test.event_cd'),
    current_setting('test.wish_ab')
  ),
  '%violates foreign key constraint "wishlist_items_planned_event_couple_fkey"%',
  'Wishlist AB cannot point to event CD on update'
);

reset role;
select throws_like(
  format(
    $$ insert into public.wishlist_items (user_id, couple_id, created_by, category, title, planned_event_id)
       values ('20000000-0000-0000-0000-00000000000a', %L, '20000000-0000-0000-0000-00000000000a', 'planes', 'admin cross wish', %L) $$,
    current_setting('test.couple_ab'),
    current_setting('test.event_cd')
  ),
  '%violates foreign key constraint "wishlist_items_planned_event_couple_fkey"%',
  'Wishlist/Event couple constraint works when RLS is bypassed'
);
delete from public.calendar_events
where id = current_setting('test.event_ab')::uuid;
select is(
  (
    select planned_event_id
    from public.wishlist_items
    where id = current_setting('test.wish_ab')::uuid
  ),
  null,
  'deleting event sets only wishlist planned_event_id to null'
);
select is(
  (
    select couple_id
    from public.wishlist_items
    where id = current_setting('test.wish_ab')::uuid
  ),
  current_setting('test.couple_ab')::uuid,
  'deleting event preserves wishlist couple_id'
);

update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_cd')::uuid
  and user_id = '20000000-0000-0000-0000-00000000000d';

set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_events), 0, 'historical member cannot read calendar events');

reset role;
update public.couples
set status = 'disconnected',
    disconnected_at = now()
where id = current_setting('test.couple_cd')::uuid;

set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_events), 0, 'disconnected couple cannot read events');
select throws_like(
  $$ insert into public.calendar_events (title, event_date)
     values ('disconnected insert', '2026-10-01') $$,
  '%violates row-level security%',
  'disconnected couple cannot insert events'
);
with updated as (
  update public.calendar_day_memories
  set memory_note = 'disconnected update'
  where id = current_setting('test.memory_cd')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'disconnected couple cannot update day memories')
from updated;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '20000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_events), 0, 'unpaired user cannot read calendar events');
select throws_like(
  $$ insert into public.calendar_events (title, event_date)
     values ('unpaired insert', '2026-11-01') $$,
  '%violates row-level security%',
  'unpaired user cannot insert calendar events'
);

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ select count(*) from public.calendar_events $$, '%permission denied%', 'anon cannot read calendar events');
select throws_like(
  $$ insert into public.calendar_events (title, event_date)
     values ('anon insert', '2026-12-01') $$,
  '%permission denied%',
  'anon cannot insert calendar events'
);

reset role;
select throws_like(
  $$
  do $guard$
  begin
    if exists (select 1 from public.calendar_events limit 1)
      or exists (select 1 from public.calendar_interactions limit 1)
      or exists (select 1 from public.calendar_event_photos limit 1)
      or exists (select 1 from public.calendar_day_memories limit 1)
    then
      raise exception using
        message = 'Legacy Calendar data detected in calendar_events, calendar_interactions, calendar_event_photos, or calendar_day_memories. A specific data migration is required; this migration must not be applied directly to the private application backend; rows will not be reassigned or deleted automatically.';
    end if;
  end
  $guard$
  $$,
  '%Legacy Calendar data detected%A specific data migration is required%must not be applied directly%will not be reassigned or deleted%',
  'legacy guard clause message rejects pre-existing Calendar rows'
);

select * from finish();
rollback;

begin;

select plan(47);

insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('30000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'storage-a@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'storage-b@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-00000000000c', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'storage-c@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-00000000000d', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'storage-d@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('30000000-0000-0000-0000-00000000000e', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'storage-e@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());

select ok(exists (select 1 from storage.buckets where id = 'calendar-day-photos'), 'calendar day photo bucket exists');
select ok(exists (select 1 from storage.buckets where id = 'calendar-event-photos'), 'calendar event photo bucket exists');
select is((select public from storage.buckets where id = 'calendar-day-photos'), false, 'calendar day photo bucket is private');
select is((select public from storage.buckets where id = 'calendar-event-photos'), false, 'calendar event photo bucket is private');
select is((select file_size_limit from storage.buckets where id = 'calendar-day-photos'), 262144::bigint, 'day bucket file size limit is preserved');
select is((select file_size_limit from storage.buckets where id = 'calendar-event-photos'), 262144::bigint, 'event bucket file size limit is preserved');
select is((select count(*)::integer from storage.buckets where id in ('calendar-day-photos', 'calendar-event-photos') and public), 0, 'no Calendar bucket is public');
select has_column('public', 'calendar_event_photos', 'photo_bucket_id', 'event photo rows store bucket id');
select has_column('public', 'calendar_day_memories', 'photo_bucket_id', 'day memory rows store bucket id');

select is(
  (
    select count(*)::integer
    from pg_policies
    where schemaname = 'storage'
      and tablename = 'objects'
      and policyname like 'Calendar %'
  ),
  8,
  'Calendar storage has explicit operation policies'
);
select ok(not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Authenticated users can read calendar day photos'), 'legacy day read policy was removed');
select ok(not exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and policyname = 'Authenticated users can update calendar event photos'), 'legacy event update policy was removed');
select ok(not has_table_privilege('anon', 'public.calendar_event_photos', 'select'), 'anon has no relational event photo privileges');

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_ab', public.create_couple()::text, true);
select lives_ok($$ insert into public.calendar_events (title, event_date) values ('AB event', '2026-07-01') $$, 'owner forming can create parent event');
select set_config('test.event_ab', id::text, true) from public.calendar_events where title = 'AB event';
select lives_ok($$ insert into public.calendar_day_memories (memory_date) values ('2026-07-01') $$, 'owner forming can create day memory parent');
select set_config('test.memory_ab', id::text, true) from public.calendar_day_memories where memory_date = '2026-07-01';
select set_config('test.event_path_ab', current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/photo-a.jpg', true);
select set_config('test.day_path_ab', current_setting('test.couple_ab') || '/days/' || current_setting('test.memory_ab') || '/photo-a.jpg', true);

select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.event_path_ab')),
  'owner forming can upload valid event object'
);
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-day-photos', %L, auth.uid()) $$, current_setting('test.day_path_ab')),
  'owner forming can upload valid day object'
);
select is((select count(*)::integer from storage.objects where bucket_id in ('calendar-event-photos', 'calendar-day-photos')), 2, 'owner can read own Calendar objects');
select lives_ok(
  format($$ insert into public.calendar_event_photos (event_id, photo_bucket_id, photo_path, photo_date) values (%L, 'calendar-event-photos', %L, '2026-07-01') $$, current_setting('test.event_ab'), current_setting('test.event_path_ab')),
  'event SQL reference accepts matching private object path'
);
select lives_ok(
  format($$ update public.calendar_day_memories set photo_bucket_id = 'calendar-day-photos', photo_path = %L where id = %L $$, current_setting('test.day_path_ab'), current_setting('test.memory_ab')),
  'day SQL reference accepts matching private object path'
);
select throws_like(
  format($$ insert into public.calendar_event_photos (event_id, photo_bucket_id, photo_path) values (%L, 'calendar-event-photos', %L) $$, current_setting('test.event_ab'), current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/missing.jpg'),
  '%reference an existing private Storage object%',
  'event SQL reference rejects missing Storage object'
);
select throws_like(
  format($$ update public.calendar_day_memories set photo_bucket_id = 'calendar-day-photos', photo_path = %L where id = %L $$, current_setting('test.couple_ab') || '/days/' || current_setting('test.memory_ab') || '/missing.jpg', current_setting('test.memory_ab')),
  '%reference an existing private Storage object%',
  'day SQL reference rejects missing Storage object'
);

select throws_like(
  $$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', 'bad/path.jpg', auth.uid()) $$,
  '%violates row-level security%',
  'malformed path is rejected'
);
select throws_like(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/events/not-a-uuid/photo.jpg'),
  '%violates row-level security%',
  'invalid resource uuid is rejected'
);
select throws_like(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/events/99999999-9999-9999-9999-999999999999/photo.jpg'),
  '%violates row-level security%',
  'missing parent event is rejected'
);
select throws_like(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/days/' || current_setting('test.memory_ab') || '/photo.jpg'),
  '%violates row-level security%',
  'crossed bucket resource type is rejected'
);
select throws_like(
  format($$ update public.calendar_day_memories set photo_bucket_id = 'calendar-day-photos', photo_path = %L where id = %L $$, 'https://example.test/signed-url', current_setting('test.memory_ab')),
  '%photo_path must match row couple_id and memory id and reference an existing private Storage object%',
  'signed or public URLs are not accepted in PostgreSQL'
);

select set_config('test.token_ab', token, true) from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_ab')), current_setting('test.couple_ab')::uuid, 'B joins active couple AB');
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 1, 'active partner can read event object');
select lives_ok(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/photo-b.jpg'),
  'active partner can upload event object'
);
select is(
  public.calendar_storage_object_is_accessible(
    'calendar-event-photos',
    current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/photo-b.jpg'
  ),
  true,
  'active partner passes delete policy predicate for shared event object'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select lives_ok($$ insert into public.calendar_events (title, event_date) values ('CD event', '2026-08-01') $$, 'C creates second couple event');
select set_config('test.event_cd', id::text, true) from public.calendar_events where title = 'CD event';
select throws_like(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/photo-c.jpg'),
  '%violates row-level security%',
  'other couple cannot upload into AB path'
);
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 0, 'other couple cannot read AB object');
select is(
  public.calendar_storage_object_is_accessible('calendar-event-photos', current_setting('test.event_path_ab')),
  false,
  'other couple fails delete policy predicate for AB object'
);
select throws_like(
  format($$ insert into public.calendar_event_photos (event_id, photo_bucket_id, photo_path) values (%L, 'calendar-event-photos', %L) $$, current_setting('test.event_cd'), current_setting('test.event_path_ab')),
  '%photo_path must match row couple_id and event_id and reference an existing private Storage object%',
  'SQL event row cannot store another couple path'
);

reset role;
select throws_like(
  format(
    $$ insert into public.calendar_event_photos (user_id, couple_id, created_by, event_id, photo_bucket_id, photo_path)
       values ('30000000-0000-0000-0000-00000000000c', %L, '30000000-0000-0000-0000-00000000000c', %L, 'calendar-event-photos', %L) $$,
    current_setting('test.couple_cd'),
    current_setting('test.event_cd'),
    current_setting('test.event_path_ab')
  ),
  '%photo_path must match row couple_id and event_id and reference an existing private Storage object%',
  'storage reference integrity holds when RLS is bypassed'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with renamed as (
  update storage.objects
  set name = current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/renamed.jpg'
  where name = current_setting('test.event_path_ab')
  returning 1
)
select is(count(*)::integer, 0, 'Calendar object rename/update is rejected') from renamed;

reset role;
update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_ab')::uuid
  and user_id = '30000000-0000-0000-0000-00000000000b';
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 0, 'historical member cannot read object');
select is(
  public.calendar_storage_object_is_accessible('calendar-event-photos', current_setting('test.event_path_ab')),
  false,
  'historical member fails delete policy predicate'
);

reset role;
update public.couples
set status = 'disconnected',
    disconnected_at = now()
where id = current_setting('test.couple_ab')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 0, 'disconnected couple cannot read object');
select is(
  public.calendar_storage_object_is_accessible('calendar-event-photos', current_setting('test.event_path_ab')),
  false,
  'disconnected couple fails delete policy predicate'
);
select throws_like(
  format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/after-disconnect.jpg'),
  '%violates row-level security%',
  'disconnected couple cannot upload object'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from storage.objects where bucket_id like 'calendar-%'), 0, 'unpaired user cannot read Calendar objects');

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select is((select count(*)::integer from storage.objects where bucket_id = 'calendar-event-photos'), 0, 'anon cannot read Calendar storage objects');

reset role;
select throws_like(
  $$
  do $guard$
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
  end
  $guard$
  $$,
  '%Legacy Calendar Storage objects detected%A specific object migration is required%will not be deleted, renamed, or assigned ownership automatically%',
  'legacy storage guard rejects pre-existing objects'
);
select throws_like(
  $$
  do $guard$
  begin
    if exists (
      select 1
      from public.calendar_event_photos
      where photo_path is not null
      limit 1
    ) then
      raise exception using
        message = 'Legacy Calendar photo references detected in PostgreSQL. A specific data migration is required; this migration must not infer couple ownership from legacy paths or public URLs.';
    end if;
  end
  $guard$
  $$,
  '%Legacy Calendar photo references detected%A specific data migration is required%must not infer couple ownership%',
  'legacy SQL reference guard rejects pre-existing paths'
);

select * from finish();
rollback;

begin;

select plan(32);

insert into auth.users (
  id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  ('40000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'timeline-a@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('40000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'timeline-b@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('40000000-0000-0000-0000-00000000000c', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'timeline-c@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('40000000-0000-0000-0000-00000000000d', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'timeline-d@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now()),
  ('40000000-0000-0000-0000-00000000000e', '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'timeline-e@example.test', 'test', now(), '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now());

select is(
  (
    select count(*)::integer
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename in ('calendar_events', 'calendar_event_photos', 'calendar_day_memories')
  ),
  3,
  'Timeline source tables are published once for Realtime consumption'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_ab', public.create_couple()::text, true);
select lives_ok($$ insert into public.calendar_events (title, event_date) values ('AB timeline event', '2026-07-01') $$, 'Timeline can create an event source row');
select set_config('test.event_ab', id::text, true) from public.calendar_events where title = 'AB timeline event';
select lives_ok($$ insert into public.calendar_day_memories (memory_date, memory_note) values ('2026-07-01', 'AB note') $$, 'Timeline can create a day memory source row');
select set_config('test.memory_ab', id::text, true) from public.calendar_day_memories where memory_date = '2026-07-01';
select is((select count(*)::integer from public.calendar_events), 1, 'Timeline event stream returns the current couple event');
select is((select count(*)::integer from public.calendar_day_memories), 1, 'Timeline memory stream returns the current couple memory');
select set_config('test.event_path_ab', current_setting('test.couple_ab') || '/events/' || current_setting('test.event_ab') || '/timeline.jpg', true);
select set_config('test.day_path_ab', current_setting('test.couple_ab') || '/days/' || current_setting('test.memory_ab') || '/timeline.jpg', true);
select lives_ok(format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-event-photos', %L, auth.uid()) $$, current_setting('test.event_path_ab')), 'Timeline can upload a private event photo object');
select lives_ok(format($$ insert into public.calendar_event_photos (event_id, photo_bucket_id, photo_path, photo_date) values (%L, 'calendar-event-photos', %L, '2026-07-01') $$, current_setting('test.event_ab'), current_setting('test.event_path_ab')), 'Timeline can create an event photo source row');
select is((select count(*)::integer from public.calendar_event_photos where photo_bucket_id = 'calendar-event-photos' and photo_path = current_setting('test.event_path_ab')), 1, 'Timeline event photo stream exposes private bucket and path');
select lives_ok(format($$ insert into storage.objects (bucket_id, name, owner) values ('calendar-day-photos', %L, auth.uid()) $$, current_setting('test.day_path_ab')), 'Timeline can upload a private day photo object');
select lives_ok(format($$ update public.calendar_day_memories set photo_bucket_id = 'calendar-day-photos', photo_path = %L where id = %L $$, current_setting('test.day_path_ab'), current_setting('test.memory_ab')), 'Timeline can attach a private day photo reference');
select is((select count(*)::integer from public.calendar_day_memories where photo_bucket_id = 'calendar-day-photos' and photo_path = current_setting('test.day_path_ab')), 1, 'Timeline memory stream exposes private bucket and path');
select set_config('test.token_ab', token, true) from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_ab')), current_setting('test.couple_ab')::uuid, 'B accepts AB invite');
select is((select count(*)::integer from public.calendar_events where id = current_setting('test.event_ab')::uuid), 1, 'active partner sees Timeline event');
select is((select count(*)::integer from public.calendar_day_memories where id = current_setting('test.memory_ab')::uuid), 1, 'active partner sees Timeline memory');
select is((select count(*)::integer from public.calendar_event_photos where event_id = current_setting('test.event_ab')::uuid), 1, 'active partner sees Timeline event photo row');
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 1, 'active partner can read private Timeline event object');
select is((select count(*)::integer from storage.objects where name = current_setting('test.day_path_ab')), 1, 'active partner can read private Timeline day object');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select set_config('test.token_cd', token, true) from public.create_couple_invite();
select lives_ok($$ insert into public.calendar_events (title, event_date) values ('CD timeline event', '2026-07-01') $$, 'second couple can create same-date Timeline event');
select is((select count(*)::integer from public.calendar_events where event_date = '2026-07-01'), 1, 'second couple stream returns only its own same-date event');
select is((select count(*)::integer from public.calendar_events where id = current_setting('test.event_ab')::uuid), 0, 'second couple cannot read AB Timeline event');
select throws_like(format($$ insert into public.calendar_events (user_id, couple_id, title, event_date) values ('40000000-0000-0000-0000-00000000000c', %L, 'spoof timeline couple', '2026-07-02') $$, current_setting('test.couple_ab')), '%permission denied%', 'Timeline insert cannot spoof couple_id');
select throws_like($$ insert into public.calendar_day_memories (user_id, memory_date) values ('40000000-0000-0000-0000-00000000000a', '2026-07-02') $$, '%violates row-level security%', 'Timeline memory insert cannot spoof legacy user_id');
select throws_like(format($$ insert into public.calendar_event_photos (event_id, photo_bucket_id, photo_path) values (%L, 'calendar-event-photos', %L) $$, current_setting('test.event_ab'), current_setting('test.event_path_ab')), '%photo_path must match row couple_id and event_id and reference an existing private Storage object%', 'Timeline child cannot point to another couple parent');
select is((select count(*)::integer from public.calendar_event_photos where event_id = current_setting('test.event_ab')::uuid), 0, 'second couple cannot read AB Timeline photo row');
select is((select count(*)::integer from storage.objects where name = current_setting('test.event_path_ab')), 0, 'second couple cannot read AB Timeline event object');
select is((select count(*)::integer from storage.objects where name = current_setting('test.day_path_ab')), 0, 'second couple cannot read AB Timeline day object');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_cd')), current_setting('test.couple_cd')::uuid, 'D accepts CD invite');
reset role;
update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_cd')::uuid
  and user_id = '40000000-0000-0000-0000-00000000000d';
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_events), 0, 'historical member cannot read Timeline events');

reset role;
update public.couples
set status = 'disconnected',
    disconnected_at = now()
where id = current_setting('test.couple_cd')::uuid;
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_events), 0, 'disconnected couple cannot read Timeline events');
select throws_like($$ insert into public.calendar_events (title, event_date) values ('blocked', '2026-07-03') $$, '%violates row-level security%', 'disconnected couple cannot insert Timeline event');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '40000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.calendar_day_memories), 0, 'unpaired user cannot read Timeline memories');

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ select count(*) from public.calendar_events $$, '%permission denied%', 'anon cannot read Timeline events');

select * from finish();
rollback;

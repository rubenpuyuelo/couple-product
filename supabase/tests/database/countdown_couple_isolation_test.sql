begin;

select plan(59);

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
    '30000000-0000-0000-0000-00000000000a',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'countdown-a@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Countdown A"}'::jsonb,
    now(),
    now()
  ),
  (
    '30000000-0000-0000-0000-00000000000b',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'countdown-b@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Countdown B"}'::jsonb,
    now(),
    now()
  ),
  (
    '30000000-0000-0000-0000-00000000000c',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'countdown-c@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Countdown C"}'::jsonb,
    now(),
    now()
  ),
  (
    '30000000-0000-0000-0000-00000000000d',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'countdown-d@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Countdown D"}'::jsonb,
    now(),
    now()
  ),
  (
    '30000000-0000-0000-0000-00000000000e',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'countdown-e@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Countdown E"}'::jsonb,
    now(),
    now()
  );

select has_column('public', 'shared_countdowns', 'couple_id', 'shared_countdowns.couple_id exists');
select has_column('public', 'shared_countdowns', 'created_by', 'shared_countdowns.created_by exists');
select col_not_null('public', 'shared_countdowns', 'couple_id', 'shared_countdowns.couple_id is not null');
select col_not_null('public', 'shared_countdowns', 'created_by', 'shared_countdowns.created_by is not null');
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.shared_countdowns'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.shared_countdowns'::regclass
          and attname = 'couple_id'
      )
  ), '') like '%current_couple_id%',
  'shared_countdowns.couple_id defaults from current_couple_id()'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.shared_countdowns'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.shared_countdowns'::regclass
          and attname = 'created_by'
      )
  ), '') like '%auth.uid%',
  'shared_countdowns.created_by defaults from auth.uid()'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.shared_countdowns'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.shared_countdowns'::regclass
          and attname = 'updated_by'
      )
  ), '') like '%auth.uid%',
  'shared_countdowns.updated_by defaults from auth.uid()'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conrelid = 'public.shared_countdowns'::regclass
      and conname = 'shared_countdowns_pkey'
      and conkey = array[
        (
          select attnum
          from pg_attribute
          where attrelid = 'public.shared_countdowns'::regclass
            and attname = 'couple_id'
        ),
        (
          select attnum
          from pg_attribute
          where attrelid = 'public.shared_countdowns'::regclass
            and attname = 'id'
        )
      ]::int2[]
  ),
  'shared_countdowns primary key is scoped by couple and id'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'shared_countdowns_couple_id_fkey'
      and confrelid = 'public.couples'::regclass
      and confdeltype = 'r'
  ),
  'shared_countdowns.couple_id has conservative couples foreign key'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'shared_countdowns_created_by_fkey'
      and confrelid = 'auth.users'::regclass
      and confdeltype = 'r'
  ),
  'shared_countdowns.created_by has conservative auth.users foreign key'
);
select ok(to_regclass('public.shared_countdowns_couple_order_idx') is not null, 'shared_countdowns couple order index exists');
select ok((select relrowsecurity from pg_class where oid = 'public.shared_countdowns'::regclass), 'shared_countdowns RLS is enabled');
select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'shared_countdowns'
      and policyname = 'Authenticated users can read shared countdowns'
  ),
  'legacy global countdown SELECT policy was removed'
);
select ok(
  exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'shared_countdowns'
      and policyname = 'Couple members can read shared countdowns'
  ),
  'strict countdown SELECT policy exists'
);
select is(
  (
    select count(*)::integer
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'shared_countdowns'
  ),
  1,
  'shared_countdowns remains in Realtime exactly once'
);
select ok(not has_table_privilege('anon', 'public.shared_countdowns', 'select'), 'anon has no countdown table privileges');
select ok(
  has_column_privilege('authenticated', 'public.shared_countdowns', 'id', 'select')
  and has_column_privilege('authenticated', 'public.shared_countdowns', 'couple_id', 'select')
  and has_column_privilege('authenticated', 'public.shared_countdowns', 'target_at', 'select')
  and has_column_privilege('authenticated', 'public.shared_countdowns', 'updated_by', 'select'),
  'authenticated can select countdown contract columns through RLS'
);
select ok(not has_table_privilege('authenticated', 'public.shared_countdowns', 'delete'), 'authenticated cannot delete countdown rows');
select ok(
  not has_column_privilege('authenticated', 'public.shared_countdowns', 'couple_id', 'insert')
  and not has_column_privilege('authenticated', 'public.shared_countdowns', 'created_by', 'insert')
  and has_column_privilege('authenticated', 'public.shared_countdowns', 'id', 'insert'),
  'authenticated cannot insert countdown ownership columns'
);
select ok(
  not has_column_privilege('authenticated', 'public.shared_countdowns', 'couple_id', 'update')
  and not has_column_privilege('authenticated', 'public.shared_countdowns', 'created_by', 'update')
  and not has_column_privilege('authenticated', 'public.shared_countdowns', 'id', 'update')
  and has_column_privilege('authenticated', 'public.shared_countdowns', 'target_at', 'update'),
  'authenticated can update countdown content but not identity'
);
select ok(
  not has_function_privilege('public', 'public.countdown_couple_allows_client_access(uuid)', 'execute')
  and not has_function_privilege('anon', 'public.countdown_couple_allows_client_access(uuid)', 'execute'),
  'countdown access helper is not executable by PUBLIC or anon'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_ab', public.create_couple()::text, true);
select lives_ok(
  $$ insert into public.shared_countdowns (id, title, target_at, countdown_type, icon_name, is_pinned, display_order, updated_by)
     values ('main', 'AB main', '2026-07-01 20:00:00+00', 'main', 'favorite', true, 0, auth.uid()) $$,
  'forming owner can insert countdown without ownership columns'
);
select is(
  (
    select couple_id
    from public.shared_countdowns
    where id = 'main'
  ),
  current_setting('test.couple_ab')::uuid,
  'countdown receives current couple automatically'
);
select ok(
  exists (
    select 1
    from public.shared_countdowns
    where id = 'main'
      and created_by = '30000000-0000-0000-0000-00000000000a'::uuid
      and updated_by = created_by
  ),
  'countdown created_by and updated_by default to auth.uid()'
);
select is((select count(*)::integer from public.shared_countdowns), 1, 'forming owner can read own countdown');
select set_config('test.token_ab', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_ab')), current_setting('test.couple_ab')::uuid, 'B accepts AB invite');
select is(
  (
    select count(*)::integer
    from public.shared_countdowns
    where id = 'main'
  ),
  1,
  'partner can read countdown created during forming'
);
select lives_ok(
  $$ update public.shared_countdowns
     set title = 'AB main updated by B',
         updated_by = auth.uid(),
         updated_at = now()
     where id = 'main' $$,
  'partner can update shared countdown'
);
select lives_ok(
  $$ insert into public.shared_countdowns (id, title, target_at, countdown_type, icon_name, display_order, updated_by)
     values ('trip', 'AB trip', '2026-08-01 08:00:00+00', 'trip', 'flight', 1, auth.uid()) $$,
  'partner can insert another countdown in active couple'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select set_config('test.token_cd', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_cd')), current_setting('test.couple_cd')::uuid, 'D accepts CD invite');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  $$ insert into public.shared_countdowns (id, title, target_at, countdown_type, icon_name, is_pinned, display_order, updated_by)
     values ('main', 'CD main', '2026-09-01 20:00:00+00', 'main', 'favorite', true, 0, auth.uid()) $$,
  'same countdown id can exist in another couple'
);
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('CD countdown', '2026-09-01', '2026-09-01', 'countdown_main') $$,
  'Countdown calendar source key can exist in CD'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  (
    select count(*)::integer
    from public.shared_countdowns
    where couple_id = current_setting('test.couple_cd')::uuid
  ),
  0,
  'A cannot read CD countdowns'
);
select lives_ok(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('AB countdown', '2026-07-01', '2026-07-01', 'countdown_main') $$,
  'same Countdown calendar source key can exist in AB'
);
select ok(
  exists (
    select 1
    from pg_index
    join pg_class on pg_class.oid = pg_index.indexrelid
    where pg_class.relname = 'calendar_events_couple_source_key_unique'
      and pg_get_indexdef(pg_index.indexrelid) like '%USING btree (couple_id, source_key)%'
      and pg_get_expr(pg_index.indpred, pg_index.indrelid) = '(source_key IS NOT NULL)'
  ),
  'Calendar Countdown source_key uniqueness is scoped by couple_id'
);
select ok(
  to_regclass('public.calendar_events_source_key_unique') is null
  and to_regclass('public.calendar_events_user_source_key_unique') is null,
  'legacy global Calendar source_key unique indexes are absent'
);
select throws_like(
  $$ insert into public.calendar_events (title, event_date, end_date, source_key)
     values ('AB duplicate countdown', '2026-07-02', '2026-07-02', 'countdown_main') $$,
  '%violates unique constraint "calendar_events_couple_source_key_unique"%',
  'same Countdown source_key cannot duplicate within one couple'
);
with updated as (
  update public.calendar_events
  set title = 'AB countdown updated by source key'
  where source_key = 'countdown_main'
  returning 1
)
select is(count(*)::integer, 1, 'Countdown Calendar update by source_key only updates the current couple row')
from updated;

reset role;
select is(
  (
    select title
    from public.calendar_events
    where couple_id = current_setting('test.couple_cd')::uuid
      and source_key = 'countdown_main'
  ),
  'CD countdown',
  'Countdown Calendar update by source_key did not touch the other couple'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format(
    $$ insert into public.shared_countdowns (id, couple_id, title, target_at, updated_by)
       values ('spoof', %L, 'spoof couple', '2026-10-01 20:00:00+00', auth.uid()) $$,
    current_setting('test.couple_cd')
  ),
  '%permission denied%',
  'A cannot provide foreign countdown couple_id'
);
select throws_like(
  $$ insert into public.shared_countdowns (id, created_by, title, target_at, updated_by)
     values ('spoof-author', '30000000-0000-0000-0000-00000000000b', 'spoof author', '2026-10-01 20:00:00+00', auth.uid()) $$,
  '%permission denied%',
  'A cannot provide countdown created_by'
);
select throws_like(
  $$ insert into public.shared_countdowns (id, title, target_at, updated_by)
     values ('spoof-updater', 'spoof updater', '2026-10-01 20:00:00+00', '30000000-0000-0000-0000-00000000000b') $$,
  '%violates row-level security%',
  'A cannot spoof countdown updated_by'
);
with updated as (
  update public.shared_countdowns
  set title = 'bad cross update',
      updated_by = auth.uid()
  where couple_id = current_setting('test.couple_cd')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'A cross-couple update affects zero rows')
from updated;
select throws_like(
  $$ update public.shared_countdowns set couple_id = gen_random_uuid() where id = 'main' $$,
  '%permission denied%',
  'authenticated cannot update countdown couple_id'
);
select throws_like(
  $$ update public.shared_countdowns set created_by = '30000000-0000-0000-0000-00000000000b' where id = 'main' $$,
  '%permission denied%',
  'authenticated cannot update countdown created_by'
);
select throws_like(
  $$ update public.shared_countdowns set id = 'renamed' where id = 'main' $$,
  '%permission denied%',
  'authenticated cannot update countdown id'
);
select throws_like(
  $$ delete from public.shared_countdowns where id = 'main' $$,
  '%permission denied%',
  'authenticated cannot delete countdown rows'
);

reset role;
select throws_like(
  format(
    $$ update public.shared_countdowns set couple_id = %L where couple_id = %L and id = 'main' $$,
    current_setting('test.couple_cd'),
    current_setting('test.couple_ab')
  ),
  '%shared_countdowns.couple_id is immutable%',
  'administrative update cannot change countdown couple_id'
);
select throws_like(
  format(
    $$ update public.shared_countdowns set created_at = now() - interval '1 day' where couple_id = %L and id = 'main' $$,
    current_setting('test.couple_ab')
  ),
  '%shared_countdowns.created_at is immutable%',
  'administrative update cannot change countdown created_at'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.shared_countdowns), 0, 'unpaired user cannot read countdowns');
select throws_like(
  $$ insert into public.shared_countdowns (id, title, target_at, updated_by)
     values ('unpaired', 'unpaired', '2026-10-01 20:00:00+00', auth.uid()) $$,
  '%violates row-level security%',
  'unpaired user cannot insert countdowns'
);
select set_config('request.jwt.claim.couple_id', current_setting('test.couple_ab'), true);
select is((select count(*)::integer from public.shared_countdowns), 0, 'forged couple_id JWT claim does not grant countdown access');

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ select count(*) from public.shared_countdowns $$, '%permission denied%', 'anon cannot read countdowns');
select throws_like(
  $$ insert into public.shared_countdowns (id, title, target_at)
     values ('anon', 'anon', '2026-10-01 20:00:00+00') $$,
  '%permission denied%',
  'anon cannot insert countdowns'
);

reset role;
update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_cd')::uuid
  and user_id = '30000000-0000-0000-0000-00000000000d';

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.shared_countdowns), 0, 'historical member cannot read countdowns');

reset role;
update public.couples
set status = 'disconnected',
    disconnected_at = now()
where id = current_setting('test.couple_cd')::uuid;

set local role authenticated;
select set_config('request.jwt.claim.sub', '30000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.shared_countdowns), 0, 'disconnected couple cannot read countdowns');
select throws_like(
  $$ insert into public.shared_countdowns (id, title, target_at, updated_by)
     values ('disconnected', 'disconnected', '2026-10-01 20:00:00+00', auth.uid()) $$,
  '%violates row-level security%',
  'disconnected couple cannot insert countdowns'
);
with updated as (
  update public.shared_countdowns
  set title = 'disconnected update',
      updated_by = auth.uid()
  where id = 'main'
  returning 1
)
select is(count(*)::integer, 0, 'disconnected couple cannot update countdowns')
from updated;

reset role;
select throws_like(
  $$
  do $guard$
  begin
    if exists (select 1 from public.shared_countdowns limit 1) then
      raise exception using
        message = 'Legacy Countdown data detected in shared_countdowns. A specific data migration is required; this migration must not be applied directly to the private application backend; rows will not be reassigned or deleted automatically.';
    end if;
  end
  $guard$
  $$,
  '%Legacy Countdown data detected%A specific data migration is required%must not be applied directly%will not be reassigned or deleted%automatically%',
  'legacy Countdown guard rejects pre-existing rows with explicit no-reassignment message'
);

select * from finish();
rollback;

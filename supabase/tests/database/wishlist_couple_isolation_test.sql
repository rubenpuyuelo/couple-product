begin;

select plan(81);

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
    '10000000-0000-0000-0000-00000000000a',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'wishlist-a@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Wishlist A"}'::jsonb,
    now(),
    now()
  ),
  (
    '10000000-0000-0000-0000-00000000000b',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'wishlist-b@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Wishlist B"}'::jsonb,
    now(),
    now()
  ),
  (
    '10000000-0000-0000-0000-00000000000c',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'wishlist-c@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Wishlist C"}'::jsonb,
    now(),
    now()
  ),
  (
    '10000000-0000-0000-0000-00000000000d',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'wishlist-d@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Wishlist D"}'::jsonb,
    now(),
    now()
  ),
  (
    '10000000-0000-0000-0000-00000000000e',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'wishlist-e@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"Wishlist E"}'::jsonb,
    now(),
    now()
  );

select ok(
  exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'wishlist_items'
      and column_name = 'couple_id'
  ),
  'wishlist_items.couple_id exists'
);
select ok(
  exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'wishlist_items'
      and column_name = 'created_by'
  ),
  'wishlist_items.created_by exists'
);
select is(
  (
    select is_nullable
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'wishlist_items'
      and column_name = 'couple_id'
  ),
  'NO',
  'wishlist_items.couple_id is not nullable'
);
select is(
  (
    select is_nullable
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'wishlist_items'
      and column_name = 'created_by'
  ),
  'NO',
  'wishlist_items.created_by is not nullable'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'wishlist_items_couple_id_fkey'
      and confrelid = 'public.couples'::regclass
      and confdeltype = 'r'
  ),
  'wishlist_items.couple_id has conservative couples foreign key'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conname = 'wishlist_items_created_by_fkey'
      and confrelid = 'auth.users'::regclass
      and confdeltype = 'r'
  ),
  'wishlist_items.created_by has conservative auth.users foreign key'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.wishlist_items'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.wishlist_items'::regclass
          and attname = 'couple_id'
      )
  ), '') like '%current_couple_id%',
  'wishlist_items.couple_id defaults from current_couple_id()'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.wishlist_items'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.wishlist_items'::regclass
          and attname = 'created_by'
      )
  ), '') like '%auth.uid%',
  'wishlist_items.created_by defaults from auth.uid()'
);
select ok(
  coalesce((
    select pg_get_expr(adbin, adrelid)
    from pg_attrdef
    where adrelid = 'public.wishlist_items'::regclass
      and adnum = (
        select attnum
        from pg_attribute
        where attrelid = 'public.wishlist_items'::regclass
          and attname = 'user_id'
      )
  ), '') like '%auth.uid%',
  'wishlist_items.user_id defaults from auth.uid()'
);
select ok(
  (select relrowsecurity from pg_class where oid = 'public.wishlist_items'::regclass),
  'wishlist_items RLS is enabled'
);
select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Authenticated users can read wishlist items'
  ),
  'legacy wishlist SELECT policy was removed'
);
select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Users can insert their own wishlist items'
  ),
  'legacy wishlist INSERT policy was removed'
);
select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Authenticated users can update wishlist items'
  ),
  'legacy wishlist UPDATE policy was removed'
);
select ok(
  not exists (
    select 1
    from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Authenticated users can delete wishlist items'
  ),
  'legacy wishlist DELETE policy was removed'
);
select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Couple members can read wishlist items'
  ),
  'strict wishlist SELECT policy exists'
);
select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Couple members can insert wishlist items'
  ),
  'strict wishlist INSERT policy exists'
);
select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Couple members can update wishlist items'
  ),
  'strict wishlist UPDATE policy exists'
);
select ok(
  exists (
    select 1 from pg_policies
    where schemaname = 'public'
      and tablename = 'wishlist_items'
      and policyname = 'Couple members can delete wishlist items'
  ),
  'strict wishlist DELETE policy exists'
);
select ok(to_regclass('public.wishlist_items_couple_id_idx') is not null, 'couple_id index exists');
select ok(to_regclass('public.wishlist_items_couple_created_at_idx') is not null, 'couple created_at index exists');
select ok(to_regclass('public.wishlist_items_created_by_idx') is not null, 'created_by index exists');
select is(
  (
    select count(*)::integer
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'wishlist_items'
  ),
  1,
  'wishlist_items remains in Realtime exactly once'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_ab', public.create_couple()::text, true);
select lives_ok(
  $$ insert into public.wishlist_items (category, title, notes)
     values ('planes', 'default user plan', 'created without legacy user_id') $$,
  'A can insert omitting legacy user_id'
);
select set_config('test.item_default_user', id::text, true)
from public.wishlist_items
where title = 'default user plan';
select is(
  (
    select user_id
    from public.wishlist_items
    where id = current_setting('test.item_default_user')::uuid
  ),
  '10000000-0000-0000-0000-00000000000a'::uuid,
  'omitted legacy user_id defaults to A'
);
select ok(
  exists (
    select 1
    from public.wishlist_items
    where id = current_setting('test.item_default_user')::uuid
      and user_id = created_by
      and created_by = '10000000-0000-0000-0000-00000000000a'::uuid
  ),
  'valid defaulted row has user_id equal to created_by and auth.uid()'
);
select lives_ok(
  $$ insert into public.wishlist_items (user_id, category, title, notes)
     values ('10000000-0000-0000-0000-00000000000a', 'planes', 'forming plan', 'created before pairing') $$,
  'A can insert while couple AB is forming with Flutter legacy user_id'
);
select set_config('test.item_forming', id::text, true)
from public.wishlist_items
where title = 'forming plan';
select is(
  (
    select couple_id
    from public.wishlist_items
    where id = current_setting('test.item_forming')::uuid
  ),
  current_setting('test.couple_ab')::uuid,
  'A inserted item receives couple AB automatically'
);
select is(
  (
    select created_by
    from public.wishlist_items
    where id = current_setting('test.item_forming')::uuid
  ),
  '10000000-0000-0000-0000-00000000000a'::uuid,
  'A inserted item receives created_by A automatically'
);
select is(
  (
    select user_id
    from public.wishlist_items
    where id = current_setting('test.item_forming')::uuid
  ),
  '10000000-0000-0000-0000-00000000000a'::uuid,
  'legacy user_id remains the inserting user'
);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_ab')::uuid
  ),
  2,
  'forming owner can read own forming wishlist items'
);
select set_config('test.token_ab', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  public.accept_couple_invite(current_setting('test.token_ab')),
  current_setting('test.couple_ab')::uuid,
  'B accepts AB invite'
);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where id = current_setting('test.item_forming')::uuid
  ),
  1,
  'B sees the item A created during forming after accepting'
);
select lives_ok(
  $$ insert into public.wishlist_items (user_id, category, title, notes)
     values ('10000000-0000-0000-0000-00000000000b', 'comidas', 'b dinner', null) $$,
  'B can insert into active couple AB'
);
select set_config('test.item_b', id::text, true)
from public.wishlist_items
where title = 'b dinner';

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select set_config('test.token_cd', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  public.accept_couple_invite(current_setting('test.token_cd')),
  current_setting('test.couple_cd')::uuid,
  'D accepts CD invite'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  $$ insert into public.wishlist_items (user_id, category, title, notes)
     values ('10000000-0000-0000-0000-00000000000c', 'peliculas_series', 'c movie', 'separate couple') $$,
  'C can insert into active couple CD'
);
select set_config('test.item_c', id::text, true)
from public.wishlist_items
where title = 'c movie';

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('10000000-0000-0000-0000-00000000000e', 'planes', 'unpaired') $$,
  '%violates row-level security%',
  'unpaired user cannot insert wishlist items'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format(
    $$ insert into public.wishlist_items (user_id, couple_id, category, title)
       values ('10000000-0000-0000-0000-00000000000a', %L, 'planes', 'spoof couple') $$,
    current_setting('test.couple_cd')
  ),
  '%permission denied%',
  'A cannot provide couple CD explicitly'
);
select throws_like(
  $$ insert into public.wishlist_items (user_id, created_by, category, title)
     values ('10000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-00000000000b', 'planes', 'spoof author') $$,
  '%permission denied%',
  'A cannot provide created_by B explicitly'
);
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('10000000-0000-0000-0000-00000000000b', 'planes', 'spoof partner user_id') $$,
  '%violates row-level security%',
  'A cannot insert with legacy user_id B even though B is partner'
);
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('10000000-0000-0000-0000-00000000000c', 'planes', 'spoof other couple user_id') $$,
  '%violates row-level security%',
  'A cannot insert with legacy user_id C from another couple'
);
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('99999999-9999-9999-9999-999999999999', 'planes', 'spoof arbitrary user_id') $$,
  '%violates row-level security%',
  'A cannot insert with arbitrary legacy user_id'
);

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('10000000-0000-0000-0000-00000000000a', 'planes', 'anon insert') $$,
  '%permission denied%',
  'anon cannot insert wishlist items'
);

reset role;
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id is null or created_by is null
  ),
  0,
  'no wishlist item has null ownership'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_ab')::uuid
  ),
  3,
  'A can read all AB wishlist items'
);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_cd')::uuid
  ),
  0,
  'A cannot read CD wishlist items'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_ab')::uuid
  ),
  3,
  'B can read all AB wishlist items'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_cd')::uuid
  ),
  1,
  'C can read CD wishlist items'
);
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id = current_setting('test.couple_ab')::uuid
  ),
  0,
  'C cannot read AB wishlist items'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.wishlist_items), 0, 'unpaired user cannot read wishlist items');

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ select count(*) from public.wishlist_items $$, '%permission denied%', 'anon cannot read wishlist items');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  format($$ update public.wishlist_items set notes = 'updated by A' where id = %L $$, current_setting('test.item_forming')),
  'A can update mutable content in AB'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select lives_ok(
  format($$ update public.wishlist_items set title = 'updated by B' where id = %L $$, current_setting('test.item_forming')),
  'B can update shared AB item'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with updated as (
  update public.wishlist_items
  set title = 'bad cross update'
  where id = current_setting('test.item_forming')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'C cross-couple update affects zero rows by RLS')
from updated;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format($$ update public.wishlist_items set couple_id = %L where id = %L $$, current_setting('test.couple_cd'), current_setting('test.item_forming')),
  '%permission denied%',
  'authenticated users have no UPDATE grant on couple_id'
);
select throws_like(
  format($$ update public.wishlist_items set created_by = '10000000-0000-0000-0000-00000000000b' where id = %L $$, current_setting('test.item_forming')),
  '%permission denied%',
  'authenticated users have no UPDATE grant on created_by'
);
select throws_like(
  format($$ update public.wishlist_items set user_id = '10000000-0000-0000-0000-00000000000b' where id = %L $$, current_setting('test.item_forming')),
  '%permission denied%',
  'authenticated users have no UPDATE grant on user_id'
);
select throws_like(
  format($$ update public.wishlist_items set id = gen_random_uuid() where id = %L $$, current_setting('test.item_forming')),
  '%permission denied%',
  'authenticated users have no UPDATE grant on id'
);
select throws_like(
  format($$ update public.wishlist_items set created_at = now() - interval '1 day' where id = %L $$, current_setting('test.item_forming')),
  '%permission denied%',
  'authenticated users have no UPDATE grant on created_at'
);

reset role;
select throws_like(
  format($$ update public.wishlist_items set couple_id = %L where id = %L $$, current_setting('test.couple_cd'), current_setting('test.item_forming')),
  '%wishlist_items.couple_id is immutable%',
  'immutability trigger blocks administrative couple_id changes'
);
select throws_like(
  format($$ update public.wishlist_items set created_at = now() - interval '1 day' where id = %L $$, current_setting('test.item_forming')),
  '%wishlist_items.created_at is immutable%',
  'immutability trigger blocks administrative created_at changes'
);

set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like(
  format($$ update public.wishlist_items set title = 'anon' where id = %L $$, current_setting('test.item_forming')),
  '%permission denied%',
  'anon cannot update wishlist items'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with deleted as (
  delete from public.wishlist_items
  where id = current_setting('test.item_forming')::uuid
  returning 1
)
select is(count(*)::integer, 1, 'A can delete an AB wishlist item')
from deleted;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with deleted as (
  delete from public.wishlist_items
  where id = current_setting('test.item_b')::uuid
  returning 1
)
select is(count(*)::integer, 1, 'B can delete a shared AB wishlist item')
from deleted;

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
with deleted as (
  delete from public.wishlist_items
  where id = current_setting('test.item_b')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'C cross-couple delete affects zero rows by RLS')
from deleted;

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ delete from public.wishlist_items $$, '%permission denied%', 'anon cannot delete wishlist items');

reset role;
update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_cd')::uuid
  and user_id = '10000000-0000-0000-0000-00000000000d';

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.wishlist_items), 0, 'historical membership with left_at does not grant access');

reset role;
update public.couples
set status = 'disconnected',
    disconnected_at = now()
where id = current_setting('test.couple_cd')::uuid;

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.wishlist_items), 0, 'disconnected couple does not grant read access');
select throws_like(
  $$ insert into public.wishlist_items (user_id, category, title)
     values ('10000000-0000-0000-0000-00000000000c', 'planes', 'disconnected insert') $$,
  '%violates row-level security%',
  'disconnected couple cannot insert'
);
with updated as (
  update public.wishlist_items
  set title = 'disconnected update'
  where id = current_setting('test.item_c')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'disconnected couple cannot update visible rows')
from updated;
with deleted as (
  delete from public.wishlist_items
  where id = current_setting('test.item_c')::uuid
  returning 1
)
select is(count(*)::integer, 0, 'disconnected couple cannot delete visible rows')
from deleted;

reset role;
select ok(not has_table_privilege('anon', 'public.wishlist_items', 'select'), 'anon has no wishlist table privileges');
select ok(
  not has_column_privilege('authenticated', 'public.wishlist_items', 'couple_id', 'update')
  and not has_column_privilege('authenticated', 'public.wishlist_items', 'created_by', 'update')
  and not has_column_privilege('authenticated', 'public.wishlist_items', 'user_id', 'update')
  and not has_column_privilege('authenticated', 'public.wishlist_items', 'id', 'update')
  and not has_column_privilege('authenticated', 'public.wishlist_items', 'created_at', 'update'),
  'authenticated cannot update immutable wishlist columns'
);
select ok(
  has_column_privilege('authenticated', 'public.wishlist_items', 'category', 'update')
  and has_column_privilege('authenticated', 'public.wishlist_items', 'title', 'update')
  and has_column_privilege('authenticated', 'public.wishlist_items', 'notes', 'update')
  and has_table_privilege('authenticated', 'public.wishlist_items', 'delete'),
  'authenticated has expected wishlist write privileges'
);
select ok(has_table_privilege('service_role', 'public.wishlist_items', 'insert, select, update, delete'), 'service_role retains wishlist administration');
select ok(
  not has_function_privilege('public', 'public.wishlist_couple_allows_client_access(uuid)', 'execute'),
  'PUBLIC cannot execute wishlist access helper'
);
select ok(
  not has_function_privilege('anon', 'public.wishlist_couple_allows_client_access(uuid)', 'execute'),
  'anon cannot execute wishlist access helper'
);

set local role authenticated;
select set_config('request.jwt.claim.sub', '10000000-0000-0000-0000-00000000000e', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.wishlist_items), 0, 'valid JWT sub without membership gets no wishlist access');
select set_config('request.jwt.claim.couple_id', current_setting('test.couple_ab'), true);
select is((select count(*)::integer from public.wishlist_items), 0, 'changing JWT claims does not grant access to another couple without membership');
select throws_like(
  format(
    $$ insert into public.wishlist_items (user_id, couple_id, category, title)
       values ('10000000-0000-0000-0000-00000000000e', %L, 'planes', 'spoof claim insert') $$,
    current_setting('test.couple_ab')
  ),
  '%permission denied%',
  'manual foreign couple UUID in INSERT remains blocked'
);

reset role;
select is(
  (
    select count(*)::integer
    from public.wishlist_items
    where couple_id is null or created_by is null
  ),
  0,
  'ownership columns remain non-null after spoofing attempts'
);
select ok(
  exists (
    select 1
    from pg_constraint
    where conrelid = 'public.wishlist_items'::regclass
      and confrelid = 'public.calendar_events'::regclass
      and conname = 'wishlist_items_planned_event_id_fkey'
  ),
  'legacy planned_event_id calendar foreign key remains in place'
);

select * from finish();
rollback;

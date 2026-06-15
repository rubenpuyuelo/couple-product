begin;

select plan(85);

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
    '00000000-0000-0000-0000-00000000000a',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'a@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"A"}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-00000000000b',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'b@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"B"}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-00000000000c',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'c@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"C"}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-00000000000d',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'd@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"D"}'::jsonb,
    now(),
    now()
  );

select ok(to_regclass('public.profiles') is not null, 'profiles table exists');
select ok(to_regclass('public.couples') is not null, 'couples table exists');
select ok(to_regclass('public.couple_members') is not null, 'couple_members table exists');
select ok(to_regclass('public.couple_invites') is not null, 'couple_invites table exists');

select ok(relrowsecurity, 'profiles RLS enabled') from pg_class where oid = 'public.profiles'::regclass;
select ok(relrowsecurity, 'couples RLS enabled') from pg_class where oid = 'public.couples'::regclass;
select ok(relrowsecurity, 'couple_members RLS enabled') from pg_class where oid = 'public.couple_members'::regclass;
select ok(relrowsecurity, 'couple_invites RLS enabled') from pg_class where oid = 'public.couple_invites'::regclass;

select ok(to_regprocedure('public.create_couple()') is not null, 'create_couple RPC exists');
select ok(to_regprocedure('public.create_couple_invite(interval)') is not null, 'create_couple_invite RPC exists');
select ok(to_regprocedure('public.accept_couple_invite(text)') is not null, 'accept_couple_invite RPC exists');
select ok(to_regprocedure('public.revoke_couple_invite(uuid)') is not null, 'revoke_couple_invite RPC exists');

select ok(to_regclass('public.couple_members_one_active_membership_per_user_idx') is not null, 'active membership unique index exists');
select ok(to_regclass('public.couple_invites_token_hash_idx') is not null, 'invite token hash index exists');
select ok(to_regclass('public.couple_invites_one_pending_per_couple_idx') is not null, 'pending invite unique index exists');
select ok(exists (
  select 1
  from pg_constraint
  where conname = 'couples_status_check'
), 'couple status constraint exists');
select ok(exists (
  select 1
  from pg_constraint
  where conname = 'couples_status_timestamps_check'
), 'couple timestamp consistency constraint exists');
select ok(exists (
  select 1
  from pg_constraint
  where conname = 'couple_invites_status_timestamps_check'
), 'invite timestamp consistency constraint exists');
select ok(not has_function_privilege('anon', 'public.create_couple()', 'execute'), 'anon has no create_couple execute grant');
select ok(not has_function_privilege('public', 'public.create_couple()', 'execute'), 'PUBLIC has no create_couple execute grant');
select ok(not has_function_privilege('authenticated', 'public.require_active_owner(uuid, uuid)', 'execute'), 'authenticated cannot execute internal owner helper');
select ok(not has_function_privilege('authenticated', 'public.handle_new_auth_user_profile()', 'execute'), 'authenticated cannot execute profile trigger function');
select ok(not has_table_privilege('anon', 'public.couple_invites', 'select'), 'anon has no invite select grant');
select ok(not has_table_privilege('authenticated', 'public.couples', 'insert'), 'authenticated cannot insert couples directly');
select ok(has_column_privilege('authenticated', 'public.profiles', 'display_name', 'update'), 'authenticated can update profile display_name');
select ok(not has_column_privilege('authenticated', 'public.profiles', 'id', 'update'), 'authenticated cannot update profile id');
select ok(not has_column_privilege('authenticated', 'public.couple_invites', 'token_hash', 'select'), 'authenticated cannot select invite token_hash');

select is((select count(*)::integer from public.profiles), 4, 'profile trigger creates profiles');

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
    '00000000-0000-0000-0000-00000000000e',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'e@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    null,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-00000000000f',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'f@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-000000000010',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'g@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":"G"}'::jsonb,
    now(),
    now()
  ),
  (
    '00000000-0000-0000-0000-000000000011',
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    'h@example.test',
    'test',
    now(),
    '{"provider":"email","providers":["email"]}'::jsonb,
    '{"display_name":{"nested":"value"}}'::jsonb,
    now(),
    now()
  );

select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-00000000000e'), null, 'profile trigger tolerates null metadata');
select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-00000000000f'), null, 'profile trigger tolerates empty metadata');
select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-000000000010'), 'G', 'profile trigger copies string display_name');
select is((select display_name from public.profiles where id = '00000000-0000-0000-0000-000000000011'), null, 'profile trigger ignores non-string display_name');
select is((select count(*)::integer from public.profiles where display_name like '%@example.test%' or avatar_path like '%@example.test%'), 0, 'profile trigger does not copy email');

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

select is((select count(*)::integer from public.profiles where id = '00000000-0000-0000-0000-00000000000a'), 1, 'A can read own profile');
select is((select count(*)::integer from public.profiles where id in ('00000000-0000-0000-0000-00000000000c', '00000000-0000-0000-0000-00000000000d')), 0, 'A cannot read external profiles');
select lives_ok($$ update public.profiles set display_name = 'A updated' where id = '00000000-0000-0000-0000-00000000000a' $$, 'A can update own profile');
select throws_like($$ insert into public.profiles (id) values ('10000000-0000-0000-0000-000000000000') $$, '%permission denied%', 'profiles direct insert is blocked');
select throws_like($$ delete from public.profiles where id = '00000000-0000-0000-0000-00000000000a' $$, '%permission denied%', 'profiles delete is blocked');

select set_config('test.couple_ab', public.create_couple()::text, true);
select ok(current_setting('test.couple_ab')::uuid is not null, 'A creates couple through RPC');
select is((
  select role
  from public.couple_members
  where user_id = '00000000-0000-0000-0000-00000000000a'
), 'owner', 'A is owner');
select throws_like($$ select public.create_couple() $$, '%already has an active couple%', 'A cannot create another active couple');
select throws_like($$ insert into public.couples (created_by, status) values ('00000000-0000-0000-0000-00000000000a', 'forming') $$, '%permission denied%', 'couples direct insert is blocked');
select throws_like($$ insert into public.couple_members (couple_id, user_id, role) values (current_setting('test.couple_ab')::uuid, '00000000-0000-0000-0000-00000000000b', 'partner') $$, '%permission denied%', 'couple_members direct insert is blocked');

select set_config('test.min_invite_ab', invite_id::text, true)
from public.create_couple_invite(interval '1 hour');
select ok(current_setting('test.min_invite_ab')::uuid is not null, 'minimum invite duration is accepted');
select throws_like($$ select public.create_couple_invite(interval '59 minutes 59 seconds') $$, '%between 1 hour and 30 days%', 'invite duration below minimum is rejected');
select set_config('test.max_invite_ab', invite_id::text, true)
from public.create_couple_invite(interval '30 days');
select ok(current_setting('test.max_invite_ab')::uuid is not null, 'maximum invite duration is accepted');
select throws_like($$ select public.create_couple_invite(interval '30 days 1 second') $$, '%between 1 hour and 30 days%', 'invite duration above maximum is rejected');
select throws_like($$ select public.create_couple_invite(null) $$, '%between 1 hour and 30 days%', 'null invite duration is rejected');
select throws_like($$ select public.create_couple_invite(interval '1 month') $$, '%without month or year components%', 'month-based invite duration is rejected');

select set_config('test.invite_ab', invite_id::text, true),
       set_config('test.token_ab', token, true)
from public.create_couple_invite();
select ok(current_setting('test.token_ab') <> '', 'A creates invite');
select throws_like($$ select token_hash from public.couple_invites where id = current_setting('test.invite_ab')::uuid $$, '%permission denied%', 'owner cannot read invite token_hash');
reset role;
select isnt(
  current_setting('test.token_ab'),
  encode((select token_hash from public.couple_invites where id = current_setting('test.invite_ab')::uuid), 'hex'),
  'plain token is not stored'
);
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format($$ select public.accept_couple_invite(%L) $$, current_setting('test.token_ab')),
  '%own invite%',
  'owner cannot accept own invite'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_ab')), current_setting('test.couple_ab')::uuid, 'B accepts invite');
select is((
  select role
  from public.couple_members
  where user_id = '00000000-0000-0000-0000-00000000000b'
), 'partner', 'B is partner');
select is((select status from public.couples where id = current_setting('test.couple_ab')::uuid), 'active', 'couple AB is active');
reset role;
select is((select status from public.couple_invites where id = current_setting('test.invite_ab')::uuid), 'accepted', 'invite is accepted');
select throws_like($$ update public.couple_members set role = 'partner' where user_id = '00000000-0000-0000-0000-00000000000a' $$, '%exactly one owner%', 'active couple cannot lose its owner');
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format($$ select public.accept_couple_invite(%L) $$, current_setting('test.token_ab')),
  '%Invalid invite token%',
  'token cannot be reused'
);
select is((select count(*)::integer from public.profiles where id = '00000000-0000-0000-0000-00000000000a'), 1, 'B can read A profile after pairing');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.profiles where id = '00000000-0000-0000-0000-00000000000b'), 1, 'A can read B profile after pairing');
with updated as (
  update public.profiles
  set display_name = 'bad'
  where id = '00000000-0000-0000-0000-00000000000b'
  returning 1
)
select set_config('test.updated_b_count', count(*)::text, true)
from updated;
select is(current_setting('test.updated_b_count')::integer, 0, 'A cannot update B profile');
select throws_like($$ select public.create_couple_invite() $$, '%two active members%', 'third member cannot be invited');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.couple_cd', public.create_couple()::text, true);
select set_config('test.revoked_invite_cd', invite_id::text, true),
       set_config('test.revoked_token_cd', token, true)
from public.create_couple_invite();
select public.revoke_couple_invite(current_setting('test.revoked_invite_cd')::uuid);
select throws_like(
  format($$ select public.accept_couple_invite(%L) $$, current_setting('test.revoked_token_cd')),
  '%Invalid invite token%',
  'revoked invite cannot be accepted'
);
select set_config('test.expired_invite_cd', invite_id::text, true),
       set_config('test.expired_token_cd', token, true)
from public.create_couple_invite();

reset role;
update public.couple_invites
set created_at = now() - interval '2 days',
    expires_at = now() - interval '1 day'
where id = current_setting('test.expired_invite_cd')::uuid;

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format($$ select public.accept_couple_invite(%L) $$, current_setting('test.expired_token_cd')),
  '%Invalid invite token%',
  'expired invite cannot be accepted'
);

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select set_config('test.token_cd', token, true)
from public.create_couple_invite();

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000b', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select throws_like(
  format($$ select public.accept_couple_invite(%L) $$, current_setting('test.token_cd')),
  '%already has an active couple%',
  'paired user cannot accept another invite'
);
reset role;
select is((select status from public.couple_invites where token_hash = extensions.digest(current_setting('test.token_cd'), 'sha256')), 'pending', 'failed accept by paired user leaves invite pending');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is(public.accept_couple_invite(current_setting('test.token_cd')), current_setting('test.couple_cd')::uuid, 'D accepts C invite');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.couples where id = current_setting('test.couple_ab')::uuid), 1, 'A reads couple 1');
select is((select count(*)::integer from public.couple_members where couple_id = current_setting('test.couple_ab')::uuid), 2, 'A reads couple 1 members');
select is((select count(*)::integer from public.couples where id = current_setting('test.couple_cd')::uuid), 0, 'A cannot read couple 2');
select is((select count(*)::integer from public.couple_members where couple_id = current_setting('test.couple_cd')::uuid), 0, 'A cannot read couple 2 members');
select is((select count(*)::integer from public.couple_invites where couple_id = current_setting('test.couple_cd')::uuid), 0, 'A cannot read couple 2 invites');
select is(public.current_couple_id(), current_setting('test.couple_ab')::uuid, 'current_couple_id returns AB for A');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000c', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.couples where id = current_setting('test.couple_cd')::uuid), 1, 'C reads couple 2');
select is(public.current_couple_id(), current_setting('test.couple_cd')::uuid, 'current_couple_id returns CD for C');

reset role;
set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000d', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.couples where id = current_setting('test.couple_cd')::uuid), 1, 'D reads couple 2');

reset role;
set local role anon;
select set_config('request.jwt.claim.role', 'anon', true);
select throws_like($$ select count(*) from public.profiles $$, '%permission denied%', 'anon cannot read profiles');
select throws_like($$ select count(*) from public.couples $$, '%permission denied%', 'anon cannot read couples');
select throws_like($$ select count(*) from public.couple_members $$, '%permission denied%', 'anon cannot read couple_members');
select throws_like($$ select count(*) from public.couple_invites $$, '%permission denied%', 'anon cannot read couple_invites');
select throws_like($$ select public.create_couple() $$, '%permission denied%', 'anon cannot execute sensitive RPC');

reset role;

select throws_like(
  $$ insert into public.couples (created_by, status, activated_at) values ('00000000-0000-0000-0000-00000000000a', 'forming', now()) $$,
  '%couples_status_timestamps_check%',
  'forming couple cannot have activated_at'
);
select throws_like(
  $$ insert into public.couple_invites (couple_id, created_by, token_hash, status, expires_at, revoked_at) values (current_setting('test.couple_ab')::uuid, '00000000-0000-0000-0000-00000000000a', extensions.digest('bad-pending-state', 'sha256'), 'pending', now() + interval '1 day', now()) $$,
  '%couple_invites_status_timestamps_check%',
  'pending invite cannot have revoked_at'
);

update public.couple_members
set left_at = now()
where couple_id = current_setting('test.couple_ab')::uuid
  and user_id = '00000000-0000-0000-0000-00000000000b';

set local role authenticated;
select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-00000000000a', true);
select set_config('request.jwt.claim.role', 'authenticated', true);
select is((select count(*)::integer from public.profiles where id = '00000000-0000-0000-0000-00000000000b'), 0, 'historical membership does not expose former partner profile');

reset role;

select * from finish();
rollback;

-- LEGACY REFERENCE ONLY.
-- Supabase migrations are now the source of truth for schema changes.
-- Do not add new changes directly to this file.
-- This file will be removed after full baseline equivalence is confirmed.

create extension if not exists pgcrypto;

create table if not exists public.push_device_tokens (
  token text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null default 'unknown',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create index if not exists push_device_tokens_user_id_idx
on public.push_device_tokens (user_id);

alter table public.push_device_tokens enable row level security;

drop policy if exists "Users can read their own push tokens"
on public.push_device_tokens;
create policy "Users can read their own push tokens"
on public.push_device_tokens
for select
to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert their own push tokens"
on public.push_device_tokens;
create policy "Users can insert their own push tokens"
on public.push_device_tokens
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Authenticated users can refresh push tokens"
on public.push_device_tokens;
create policy "Authenticated users can refresh push tokens"
on public.push_device_tokens
for update
to authenticated
using (true)
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can delete their own push tokens"
on public.push_device_tokens;
create policy "Users can delete their own push tokens"
on public.push_device_tokens
for delete
to authenticated
using ((select auth.uid()) = user_id);

create table if not exists public.shared_countdowns (
  id text primary key default 'main',
  title text not null default 'Next meetup',
  target_at timestamptz not null,
  countdown_type text not null default 'main',
  icon_name text not null default 'favorite',
  is_pinned boolean not null default false,
  display_order integer not null default 0,
  updated_by uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.shared_countdowns
  drop constraint if exists shared_countdowns_id_check;

alter table public.shared_countdowns
  add column if not exists countdown_type text not null default 'main';

alter table public.shared_countdowns
  add column if not exists icon_name text not null default 'favorite';

alter table public.shared_countdowns
  add column if not exists is_pinned boolean not null default false;

alter table public.shared_countdowns
  add column if not exists display_order integer not null default 0;

alter table public.shared_countdowns
  add column if not exists created_at timestamptz not null default now();

update public.shared_countdowns
set countdown_type = 'main',
    icon_name = 'favorite',
    is_pinned = true,
    display_order = 0
where id = 'main';

alter table public.shared_countdowns enable row level security;

drop policy if exists "Authenticated users can read shared countdowns"
on public.shared_countdowns;
create policy "Authenticated users can read shared countdowns"
on public.shared_countdowns
for select
to authenticated
using (true);

drop policy if exists "Users can insert shared countdowns"
on public.shared_countdowns;
create policy "Users can insert shared countdowns"
on public.shared_countdowns
for insert
to authenticated
with check ((select auth.uid()) = updated_by);

drop policy if exists "Users can update shared countdowns"
on public.shared_countdowns;
create policy "Users can update shared countdowns"
on public.shared_countdowns
for update
to authenticated
using (true)
with check ((select auth.uid()) = updated_by);

create table if not exists public.shared_whiteboards (
  id text primary key default 'main' check (id = 'main'),
  strokes jsonb not null default '[]'::jsonb,
  updated_by uuid not null references auth.users (id) on delete cascade,
  updated_at timestamptz not null default now()
);

alter table public.shared_whiteboards enable row level security;

drop policy if exists "Authenticated users can read shared whiteboard"
on public.shared_whiteboards;
create policy "Authenticated users can read shared whiteboard"
on public.shared_whiteboards
for select
to authenticated
using (true);

drop policy if exists "Users can insert shared whiteboard"
on public.shared_whiteboards;
create policy "Users can insert shared whiteboard"
on public.shared_whiteboards
for insert
to authenticated
with check ((select auth.uid()) = updated_by);

drop policy if exists "Users can update shared whiteboard"
on public.shared_whiteboards;
create policy "Users can update shared whiteboard"
on public.shared_whiteboards
for update
to authenticated
using (true)
with check ((select auth.uid()) = updated_by);

create table if not exists public.shared_whiteboard_layers (
  id text primary key,
  board_id text not null default 'main' check (board_id = 'main'),
  layer_type text not null check (
    layer_type in ('stroke', 'text', 'sticker', 'photo')
  ),
  payload jsonb not null,
  updated_by uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists shared_whiteboard_layers_board_created_idx
on public.shared_whiteboard_layers (board_id, created_at);

alter table public.shared_whiteboard_layers enable row level security;

drop policy if exists "Authenticated users can read whiteboard layers"
on public.shared_whiteboard_layers;
create policy "Authenticated users can read whiteboard layers"
on public.shared_whiteboard_layers
for select
to authenticated
using (true);

drop policy if exists "Users can insert whiteboard layers"
on public.shared_whiteboard_layers;
create policy "Users can insert whiteboard layers"
on public.shared_whiteboard_layers
for insert
to authenticated
with check ((select auth.uid()) = updated_by);

drop policy if exists "Authenticated users can update whiteboard layers"
on public.shared_whiteboard_layers;
create policy "Authenticated users can update whiteboard layers"
on public.shared_whiteboard_layers
for update
to authenticated
using (true)
with check ((select auth.uid()) = updated_by);

drop policy if exists "Authenticated users can delete whiteboard layers"
on public.shared_whiteboard_layers;
create policy "Authenticated users can delete whiteboard layers"
on public.shared_whiteboard_layers
for delete
to authenticated
using (true);

create table if not exists public.shared_whiteboard_archives (
  id text primary key,
  board_id text not null default 'main' check (board_id = 'main'),
  payload jsonb not null,
  preview_path text not null check (
    char_length(trim(preview_path)) > 0
    and char_length(preview_path) <= 500
  ),
  layer_count integer not null default 0 check (layer_count >= 0),
  saved_by uuid not null references auth.users (id) on delete cascade,
  saved_at timestamptz not null default now()
);

create index if not exists shared_whiteboard_archives_saved_at_idx
on public.shared_whiteboard_archives (saved_at desc);

alter table public.shared_whiteboard_archives enable row level security;

drop policy if exists "Authenticated users can read whiteboard archives"
on public.shared_whiteboard_archives;
create policy "Authenticated users can read whiteboard archives"
on public.shared_whiteboard_archives
for select
to authenticated
using (true);

drop policy if exists "Users can insert whiteboard archives"
on public.shared_whiteboard_archives;
create policy "Users can insert whiteboard archives"
on public.shared_whiteboard_archives
for insert
to authenticated
with check ((select auth.uid()) = saved_by);

drop policy if exists "Authenticated users can delete whiteboard archives"
on public.shared_whiteboard_archives;
create policy "Authenticated users can delete whiteboard archives"
on public.shared_whiteboard_archives
for delete
to authenticated
using (true);

create table if not exists public.shared_whiteboard_stickers (
  id text primary key,
  storage_path text not null check (
    char_length(trim(storage_path)) > 0
    and char_length(storage_path) <= 500
  ),
  label text not null default 'Sticker' check (
    char_length(trim(label)) > 0
    and char_length(label) <= 80
  ),
  created_by uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists shared_whiteboard_stickers_created_at_idx
on public.shared_whiteboard_stickers (created_at desc);

alter table public.shared_whiteboard_stickers enable row level security;

drop policy if exists "Authenticated users can read whiteboard stickers"
on public.shared_whiteboard_stickers;
create policy "Authenticated users can read whiteboard stickers"
on public.shared_whiteboard_stickers
for select
to authenticated
using (true);

drop policy if exists "Users can insert whiteboard stickers"
on public.shared_whiteboard_stickers;
create policy "Users can insert whiteboard stickers"
on public.shared_whiteboard_stickers
for insert
to authenticated
with check ((select auth.uid()) = created_by);

drop policy if exists "Authenticated users can delete whiteboard stickers"
on public.shared_whiteboard_stickers;
create policy "Authenticated users can delete whiteboard stickers"
on public.shared_whiteboard_stickers
for delete
to authenticated
using (true);

insert into public.shared_whiteboard_layers (
  id,
  board_id,
  layer_type,
  payload,
  updated_by,
  created_at,
  updated_at
)
select
  'legacy-stroke-' || board.id || '-' || legacy_stroke.ordinality,
  board.id,
  'stroke',
  legacy_stroke.layer,
  board.updated_by,
  board.updated_at,
  board.updated_at
from public.shared_whiteboards board
cross join lateral jsonb_array_elements(
  case
    when jsonb_typeof(board.strokes) = 'array'
      then board.strokes
    when jsonb_typeof(board.strokes->'strokes') = 'array'
      then board.strokes->'strokes'
    else '[]'::jsonb
  end
) with ordinality as legacy_stroke(layer, ordinality)
on conflict (id) do nothing;

insert into public.shared_whiteboard_layers (
  id,
  board_id,
  layer_type,
  payload,
  updated_by,
  created_at,
  updated_at
)
select
  legacy_text.layer->>'id',
  board.id,
  'text',
  legacy_text.layer,
  board.updated_by,
  board.updated_at,
  board.updated_at
from public.shared_whiteboards board
cross join lateral jsonb_array_elements(
  case
    when jsonb_typeof(board.strokes->'texts') = 'array'
      then board.strokes->'texts'
    else '[]'::jsonb
  end
) as legacy_text(layer)
where coalesce(legacy_text.layer->>'id', '') <> ''
on conflict (id) do nothing;

insert into public.shared_whiteboard_layers (
  id,
  board_id,
  layer_type,
  payload,
  updated_by,
  created_at,
  updated_at
)
select
  legacy_sticker.layer->>'id',
  board.id,
  'sticker',
  legacy_sticker.layer,
  board.updated_by,
  board.updated_at,
  board.updated_at
from public.shared_whiteboards board
cross join lateral jsonb_array_elements(
  case
    when jsonb_typeof(board.strokes->'stickers') = 'array'
      then board.strokes->'stickers'
    else '[]'::jsonb
  end
) as legacy_sticker(layer)
where coalesce(legacy_sticker.layer->>'id', '') <> ''
on conflict (id) do nothing;

insert into public.shared_whiteboard_layers (
  id,
  board_id,
  layer_type,
  payload,
  updated_by,
  created_at,
  updated_at
)
select
  'photo-main',
  board.id,
  'photo',
  board.strokes->'photo',
  board.updated_by,
  board.updated_at,
  board.updated_at
from public.shared_whiteboards board
where jsonb_typeof(board.strokes->'photo') = 'object'
on conflict (id) do nothing;

create table if not exists public.calendar_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (
    char_length(trim(title)) > 0
    and char_length(title) <= 140
  ),
  notes text check (notes is null or char_length(notes) <= 1000),
  source_key text check (
    source_key is null
    or (
      char_length(trim(source_key)) > 0
      and char_length(source_key) <= 120
    )
  ),
  event_date date not null,
  end_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.calendar_events
  add column if not exists source_key text;

alter table public.calendar_events
  add column if not exists plan_status text;

alter table public.calendar_events
  add column if not exists end_date date;

alter table public.calendar_events
  add column if not exists event_time time;

alter table public.calendar_events
  add column if not exists location text;

alter table public.calendar_events
  add column if not exists latitude double precision;

alter table public.calendar_events
  add column if not exists longitude double precision;

update public.calendar_events
set end_date = event_date
where end_date is null;

alter table public.calendar_events
  add column if not exists updated_at timestamptz not null default now();

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_end_date_check
    check (end_date is null or end_date >= event_date);
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_location_check
    check (location is null or char_length(location) <= 180);
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_latitude_check
    check (latitude is null or (latitude >= -90 and latitude <= 90));
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_longitude_check
    check (longitude is null or (longitude >= -180 and longitude <= 180));
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_plan_status_check
    check (
      plan_status is null
      or plan_status in (
        'por_hacer',
        'en_marcha',
        'completado',
        'cancelado',
        'confirmado'
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_events
    add constraint calendar_events_source_key_check
    check (
      source_key is null
      or (
        char_length(trim(source_key)) > 0
        and char_length(source_key) <= 120
      )
    );
exception
  when duplicate_object then null;
end $$;

create unique index if not exists calendar_events_user_source_key_unique
on public.calendar_events (user_id, source_key);

update public.calendar_events
set source_key = null
where source_key is not null
  and trim(source_key) = '';

delete from public.calendar_events stale
using public.calendar_events fresh
where stale.source_key is not null
  and fresh.source_key = stale.source_key
  and fresh.id <> stale.id
  and (
    stale.updated_at < fresh.updated_at
    or (
      stale.updated_at = fresh.updated_at
      and stale.created_at < fresh.created_at
    )
    or (
      stale.updated_at = fresh.updated_at
      and stale.created_at = fresh.created_at
      and stale.id::text < fresh.id::text
    )
  );

create unique index if not exists calendar_events_source_key_unique
on public.calendar_events (source_key);

alter table public.calendar_events enable row level security;

drop policy if exists "Authenticated users can read calendar events"
on public.calendar_events;
create policy "Authenticated users can read calendar events"
on public.calendar_events
for select
to authenticated
using (true);

drop policy if exists "Users can insert their own calendar events"
on public.calendar_events;
create policy "Users can insert their own calendar events"
on public.calendar_events
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own calendar events"
on public.calendar_events;
drop policy if exists "Authenticated users can update calendar events"
on public.calendar_events;
create policy "Authenticated users can update calendar events"
on public.calendar_events
for update
to authenticated
using (true)
with check (true);

drop policy if exists "Users can delete their own calendar events"
on public.calendar_events;
drop policy if exists "Authenticated users can delete calendar events"
on public.calendar_events;
create policy "Authenticated users can delete calendar events"
on public.calendar_events
for delete
to authenticated
using (true);

create table if not exists public.calendar_interactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  target_type text not null check (
    target_type in ('plan_detail', 'day_photo')
  ),
  target_id text not null check (
    char_length(trim(target_id)) > 0
    and char_length(target_id) <= 160
  ),
  interaction_count integer not null default 1 check (interaction_count >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, target_type, target_id)
);

alter table public.calendar_interactions
  add column if not exists interaction_count integer not null default 1;

alter table public.calendar_interactions
  add column if not exists updated_at timestamptz not null default now();

do $$
begin
  alter table public.calendar_interactions
    add constraint calendar_interactions_target_type_check
    check (target_type in ('plan_detail', 'day_photo'));
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_interactions
    add constraint calendar_interactions_target_id_check
    check (
      char_length(trim(target_id)) > 0
      and char_length(target_id) <= 160
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_interactions
    add constraint calendar_interactions_count_check
    check (interaction_count >= 0);
exception
  when duplicate_object then null;
end $$;

create unique index if not exists calendar_interactions_user_target_unique
on public.calendar_interactions (user_id, target_type, target_id);

create index if not exists calendar_interactions_target_idx
on public.calendar_interactions (target_type, target_id);

alter table public.calendar_interactions enable row level security;

drop policy if exists "Authenticated users can read calendar interactions"
on public.calendar_interactions;
create policy "Authenticated users can read calendar interactions"
on public.calendar_interactions
for select
to authenticated
using (true);

drop policy if exists "Users can insert their own calendar interactions"
on public.calendar_interactions;
create policy "Users can insert their own calendar interactions"
on public.calendar_interactions
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own calendar interactions"
on public.calendar_interactions;
create policy "Users can update their own calendar interactions"
on public.calendar_interactions
for update
to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create table if not exists public.calendar_event_photos (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.calendar_events (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  photo_path text not null check (
    char_length(trim(photo_path)) > 0
    and char_length(photo_path) <= 500
  ),
  photo_date date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.calendar_event_photos
  add column if not exists photo_date date;

alter table public.calendar_event_photos
  add column if not exists updated_at timestamptz not null default now();

create index if not exists calendar_event_photos_event_created_idx
on public.calendar_event_photos (event_id, created_at);

create index if not exists calendar_event_photos_photo_date_idx
on public.calendar_event_photos (photo_date);

alter table public.calendar_event_photos enable row level security;

drop policy if exists "Authenticated users can read calendar event photos"
on public.calendar_event_photos;
create policy "Authenticated users can read calendar event photos"
on public.calendar_event_photos
for select
to authenticated
using (true);

drop policy if exists "Users can insert their own calendar event photos"
on public.calendar_event_photos;
create policy "Users can insert their own calendar event photos"
on public.calendar_event_photos
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Authenticated users can update calendar event photos"
on public.calendar_event_photos;
create policy "Authenticated users can update calendar event photos"
on public.calendar_event_photos
for update
to authenticated
using (true)
with check (true);

drop policy if exists "Authenticated users can delete calendar event photos"
on public.calendar_event_photos;
create policy "Authenticated users can delete calendar event photos"
on public.calendar_event_photos
for delete
to authenticated
using (true);

create table if not exists public.calendar_day_memories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  memory_date date not null,
  photo_path text check (
    photo_path is null
    or (
      char_length(trim(photo_path)) > 0
      and char_length(photo_path) <= 500
    )
  ),
  memory_note text check (
    memory_note is null
    or char_length(memory_note) <= 1200
  ),
  song_title text check (
    song_title is null
    or (
      char_length(trim(song_title)) > 0
      and char_length(song_title) <= 160
    )
  ),
  song_artist text check (
    song_artist is null
    or char_length(song_artist) <= 160
  ),
  song_url text check (
    song_url is null
    or (
      char_length(trim(song_url)) > 0
      and char_length(song_url) <= 1000
    )
  ),
  song_preview_url text check (
    song_preview_url is null
    or (
      char_length(trim(song_preview_url)) > 0
      and char_length(song_preview_url) <= 1000
    )
  ),
  song_cover_url text check (
    song_cover_url is null
    or (
      char_length(trim(song_cover_url)) > 0
      and char_length(song_cover_url) <= 1000
    )
  ),
  song_clip_start_ms integer check (
    song_clip_start_ms is null
    or (
      song_clip_start_ms >= 0
      and song_clip_start_ms <= 30000
    )
  ),
  song_clip_end_ms integer check (
    song_clip_end_ms is null
    or (
      song_clip_end_ms >= 0
      and song_clip_end_ms <= 30000
    )
  ),
  check (
    song_clip_start_ms is null
    or song_clip_end_ms is null
    or song_clip_end_ms > song_clip_start_ms
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, memory_date)
);

alter table public.calendar_day_memories
  add column if not exists memory_note text;

alter table public.calendar_day_memories
  add column if not exists song_title text;

alter table public.calendar_day_memories
  add column if not exists song_artist text;

alter table public.calendar_day_memories
  add column if not exists song_url text;

alter table public.calendar_day_memories
  add column if not exists song_preview_url text;

alter table public.calendar_day_memories
  add column if not exists song_cover_url text;

alter table public.calendar_day_memories
  add column if not exists song_clip_start_ms integer;

alter table public.calendar_day_memories
  add column if not exists song_clip_end_ms integer;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_memory_note_check
    check (
      memory_note is null
      or char_length(memory_note) <= 1200
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_title_check
    check (
      song_title is null
      or (
        char_length(trim(song_title)) > 0
        and char_length(song_title) <= 160
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_artist_check
    check (
      song_artist is null
      or char_length(song_artist) <= 160
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_url_check
    check (
      song_url is null
      or (
        char_length(trim(song_url)) > 0
        and char_length(song_url) <= 1000
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_preview_url_check
    check (
      song_preview_url is null
      or (
        char_length(trim(song_preview_url)) > 0
        and char_length(song_preview_url) <= 1000
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_cover_url_check
    check (
      song_cover_url is null
      or (
        char_length(trim(song_cover_url)) > 0
        and char_length(song_cover_url) <= 1000
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_clip_start_ms_check
    check (
      song_clip_start_ms is null
      or (
        song_clip_start_ms >= 0
        and song_clip_start_ms <= 30000
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_clip_end_ms_check
    check (
      song_clip_end_ms is null
      or (
        song_clip_end_ms >= 0
        and song_clip_end_ms <= 30000
      )
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.calendar_day_memories
    add constraint calendar_day_memories_song_clip_range_check
    check (
      song_clip_start_ms is null
      or song_clip_end_ms is null
      or song_clip_end_ms > song_clip_start_ms
    );
exception
  when duplicate_object then null;
end $$;

alter table public.calendar_day_memories enable row level security;

drop policy if exists "Authenticated users can read calendar day memories"
on public.calendar_day_memories;
create policy "Authenticated users can read calendar day memories"
on public.calendar_day_memories
for select
to authenticated
using (true);

drop policy if exists "Users can insert their own calendar day memories"
on public.calendar_day_memories;
create policy "Users can insert their own calendar day memories"
on public.calendar_day_memories
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own calendar day memories"
on public.calendar_day_memories;
drop policy if exists "Authenticated users can update calendar day memories"
on public.calendar_day_memories;
create policy "Authenticated users can update calendar day memories"
on public.calendar_day_memories
for update
to authenticated
using (true)
with check (true);

drop policy if exists "Users can delete their own calendar day memories"
on public.calendar_day_memories;
drop policy if exists "Authenticated users can delete calendar day memories"
on public.calendar_day_memories;
create policy "Authenticated users can delete calendar day memories"
on public.calendar_day_memories
for delete
to authenticated
using (true);

create table if not exists public.wishlist_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null check (
    category in ('comidas', 'peliculas_series', 'planes')
  ),
  title text not null check (
    char_length(trim(title)) > 0
    and char_length(title) <= 140
  ),
  notes text check (notes is null or char_length(notes) <= 1000),
  planned_event_id uuid references public.calendar_events (id) on delete set null,
  planned_for date,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.wishlist_items
  add column if not exists notes text;

alter table public.wishlist_items
  add column if not exists planned_event_id uuid references public.calendar_events (id) on delete set null;

alter table public.wishlist_items
  add column if not exists planned_for date;

alter table public.wishlist_items
  add column if not exists updated_at timestamptz not null default now();

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_category_check
    check (category in ('comidas', 'peliculas_series', 'planes'));
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_title_check
    check (
      char_length(trim(title)) > 0
      and char_length(title) <= 140
    );
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter table public.wishlist_items
    add constraint wishlist_items_notes_check
    check (notes is null or char_length(notes) <= 1000);
exception
  when duplicate_object then null;
end $$;

create index if not exists wishlist_items_category_created_idx
on public.wishlist_items (category, created_at desc);

alter table public.wishlist_items enable row level security;

drop policy if exists "Authenticated users can read wishlist items"
on public.wishlist_items;
create policy "Authenticated users can read wishlist items"
on public.wishlist_items
for select
to authenticated
using (true);

drop policy if exists "Users can insert their own wishlist items"
on public.wishlist_items;
create policy "Users can insert their own wishlist items"
on public.wishlist_items
for insert
to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists "Authenticated users can update wishlist items"
on public.wishlist_items;
create policy "Authenticated users can update wishlist items"
on public.wishlist_items
for update
to authenticated
using (true)
with check (true);

drop policy if exists "Authenticated users can delete wishlist items"
on public.wishlist_items;
create policy "Authenticated users can delete wishlist items"
on public.wishlist_items
for delete
to authenticated
using (true);

insert into storage.buckets (id, name, public, file_size_limit)
values ('calendar-day-photos', 'calendar-day-photos', true, 262144)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

drop policy if exists "Authenticated users can read calendar day photos"
on storage.objects;
create policy "Authenticated users can read calendar day photos"
on storage.objects
for select
to authenticated
using (bucket_id = 'calendar-day-photos');

drop policy if exists "Users can insert their own calendar day photos"
on storage.objects;
create policy "Users can insert their own calendar day photos"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'calendar-day-photos'
  and owner = (select auth.uid())
);

drop policy if exists "Users can update their own calendar day photos"
on storage.objects;
drop policy if exists "Authenticated users can update calendar day photos"
on storage.objects;
create policy "Authenticated users can update calendar day photos"
on storage.objects
for update
to authenticated
using (bucket_id = 'calendar-day-photos')
with check (bucket_id = 'calendar-day-photos');

drop policy if exists "Users can delete their own calendar day photos"
on storage.objects;
drop policy if exists "Authenticated users can delete calendar day photos"
on storage.objects;
create policy "Authenticated users can delete calendar day photos"
on storage.objects
for delete
to authenticated
using (bucket_id = 'calendar-day-photos');

insert into storage.buckets (id, name, public, file_size_limit)
values ('calendar-event-photos', 'calendar-event-photos', true, 262144)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

drop policy if exists "Authenticated users can read calendar event photos"
on storage.objects;
create policy "Authenticated users can read calendar event photos"
on storage.objects
for select
to authenticated
using (bucket_id = 'calendar-event-photos');

drop policy if exists "Users can insert their own calendar event photos"
on storage.objects;
create policy "Users can insert their own calendar event photos"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'calendar-event-photos'
  and owner = (select auth.uid())
);

drop policy if exists "Authenticated users can update calendar event photos"
on storage.objects;
create policy "Authenticated users can update calendar event photos"
on storage.objects
for update
to authenticated
using (bucket_id = 'calendar-event-photos')
with check (bucket_id = 'calendar-event-photos');

drop policy if exists "Authenticated users can delete calendar event photos"
on storage.objects;
create policy "Authenticated users can delete calendar event photos"
on storage.objects
for delete
to authenticated
using (bucket_id = 'calendar-event-photos');

insert into storage.buckets (id, name, public, file_size_limit)
values ('whiteboard-stickers', 'whiteboard-stickers', true, 524288)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit;

drop policy if exists "Authenticated users can read whiteboard stickers"
on storage.objects;
create policy "Authenticated users can read whiteboard stickers"
on storage.objects
for select
to authenticated
using (bucket_id = 'whiteboard-stickers');

drop policy if exists "Users can insert their own whiteboard stickers"
on storage.objects;
create policy "Users can insert their own whiteboard stickers"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'whiteboard-stickers'
  and owner = (select auth.uid())
);

drop policy if exists "Authenticated users can update whiteboard stickers"
on storage.objects;
create policy "Authenticated users can update whiteboard stickers"
on storage.objects
for update
to authenticated
using (bucket_id = 'whiteboard-stickers')
with check (bucket_id = 'whiteboard-stickers');

drop policy if exists "Authenticated users can delete whiteboard stickers"
on storage.objects;
create policy "Authenticated users can delete whiteboard stickers"
on storage.objects
for delete
to authenticated
using (bucket_id = 'whiteboard-stickers');

do $$
begin
  alter publication supabase_realtime add table public.shared_countdowns;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.shared_whiteboards;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.shared_whiteboard_layers;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.shared_whiteboard_archives;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.shared_whiteboard_stickers;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.calendar_events;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.calendar_interactions;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.calendar_event_photos;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.calendar_day_memories;
exception
  when duplicate_object then null;
end $$;

do $$
begin
  alter publication supabase_realtime add table public.wishlist_items;
exception
  when duplicate_object then null;
end $$;

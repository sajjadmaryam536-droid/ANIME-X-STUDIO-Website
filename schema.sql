-- ANIME X STUDIO: run this entire file in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.anime (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  title text not null,
  synopsis text default '',
  poster_url text default '',
  banner_url text default '',
  genres text[] not null default '{}',
  studio text default '',
  release_year integer,
  status text not null default 'Ongoing'
    check (status in ('Ongoing','Completed','Upcoming')),
  featured boolean not null default false,
  published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.seasons (
  id uuid primary key default gen_random_uuid(),
  anime_id uuid not null references public.anime(id) on delete cascade,
  season_number integer not null check (season_number > 0),
  title text not null default '',
  created_at timestamptz not null default now(),
  unique (anime_id, season_number)
);

create table if not exists public.episodes (
  id uuid primary key default gen_random_uuid(),
  season_id uuid not null references public.seasons(id) on delete cascade,
  episode_number integer not null check (episode_number > 0),
  title text not null,
  description text default '',
  thumbnail_url text default '',
  video_url text default '',
  duration text default '',
  published boolean not null default true,
  created_at timestamptz not null default now(),
  unique (season_id, episode_number)
);

create index if not exists seasons_anime_id_idx on public.seasons(anime_id);
create index if not exists episodes_season_id_idx on public.episodes(season_id);

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admin_users
    where user_id = (select auth.uid())
  );
$$;

alter table public.admin_users enable row level security;

drop policy if exists "Admins can read their own admin record" on public.admin_users;
create policy "Admins can read their own admin record"
on public.admin_users for select
to authenticated
using (user_id = (select auth.uid()));
alter table public.anime enable row level security;
alter table public.seasons enable row level security;
alter table public.episodes enable row level security;

-- Public read access only to published content.
drop policy if exists "Public can read published anime" on public.anime;
create policy "Public can read published anime"
on public.anime for select
to anon, authenticated
using (published = true or public.is_admin());

drop policy if exists "Admins manage anime" on public.anime;
create policy "Admins manage anime"
on public.anime for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Public can read seasons of published anime" on public.seasons;
create policy "Public can read seasons of published anime"
on public.seasons for select
to anon, authenticated
using (
  exists (
    select 1 from public.anime a
    where a.id = seasons.anime_id and a.published = true
  ) or public.is_admin()
);

drop policy if exists "Admins manage seasons" on public.seasons;
create policy "Admins manage seasons"
on public.seasons for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

drop policy if exists "Public can read published episodes" on public.episodes;
create policy "Public can read published episodes"
on public.episodes for select
to anon, authenticated
using (
  published = true and exists (
    select 1
    from public.seasons s
    join public.anime a on a.id = s.anime_id
    where s.id = episodes.season_id and a.published = true
  )
  or public.is_admin()
);

drop policy if exists "Admins manage episodes" on public.episodes;
create policy "Admins manage episodes"
on public.episodes for all
to authenticated
using (public.is_admin())
with check (public.is_admin());

-- Public image bucket. Upload/change/delete is restricted to admins.
insert into storage.buckets (id, name, public)
values ('anime-images', 'anime-images', true)
on conflict (id) do update set public = true;

drop policy if exists "Public can view anime images" on storage.objects;
create policy "Public can view anime images"
on storage.objects for select
to anon, authenticated
using (bucket_id = 'anime-images');

drop policy if exists "Admins upload anime images" on storage.objects;
create policy "Admins upload anime images"
on storage.objects for insert
to authenticated
with check (bucket_id = 'anime-images' and public.is_admin());

drop policy if exists "Admins update anime images" on storage.objects;
create policy "Admins update anime images"
on storage.objects for update
to authenticated
using (bucket_id = 'anime-images' and public.is_admin())
with check (bucket_id = 'anime-images' and public.is_admin());

drop policy if exists "Admins delete anime images" on storage.objects;
create policy "Admins delete anime images"
on storage.objects for delete
to authenticated
using (bucket_id = 'anime-images' and public.is_admin());

-- IMPORTANT:
-- Create your first user through Supabase Authentication > Users.
-- Then copy that user's UUID and run this manually in SQL Editor:
-- insert into public.admin_users (user_id)
-- values ('PASTE-YOUR-AUTH-USER-UUID-HERE');

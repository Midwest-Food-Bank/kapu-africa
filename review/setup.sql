-- Kapu Africa site: live review comments (?review in the link)
-- Paste all of this into Supabase > SQL Editor > Run. Safe to run twice.
-- Anyone with the page can read and add comments and resolve/reopen them.
-- Nobody can edit or delete a comment through the page (only you, in the dashboard).

create table if not exists public.review_comments (
  id           uuid primary key default gen_random_uuid(),
  created_at   timestamptz not null default now(),
  parent_id    uuid references public.review_comments(id) on delete cascade, -- set = a reply
  name         text not null check (char_length(name) between 1 and 80),
  body         text not null check (char_length(body) between 1 and 2000),
  section      text check (char_length(section) <= 200),
  clicked_on   text check (char_length(clicked_on) <= 200),
  anchor       text check (char_length(anchor) <= 400),  -- which element was clicked
  ax real, ay real,                                       -- spot inside that element (0-1)
  page_x real, page_y real,                               -- backup spot: % of width, px from top
  screen_width int,
  resolved     boolean not null default false,
  resolved_by  text check (char_length(resolved_by) <= 80),
  resolved_at  timestamptz
);

alter table public.review_comments enable row level security;

drop policy if exists "anyone can read" on public.review_comments;
create policy "anyone can read" on public.review_comments
  for select to anon, authenticated using (true);

drop policy if exists "anyone can add" on public.review_comments;
create policy "anyone can add" on public.review_comments
  for insert to anon, authenticated
  with check (resolved = false and resolved_by is null and resolved_at is null);

revoke all on public.review_comments from anon, authenticated;
grant select, insert on public.review_comments to anon, authenticated;

-- Resolve / reopen: the only change the page can make, and only to these three columns.
create or replace function public.set_comment_resolved(comment_id uuid, is_resolved boolean, by_name text)
returns void language sql security definer set search_path = '' as $$
  update public.review_comments
     set resolved    = is_resolved,
         resolved_by = case when is_resolved then left(by_name, 80) end,
         resolved_at = case when is_resolved then now() end
   where id = comment_id and parent_id is null;
$$;
revoke execute on function public.set_comment_resolved(uuid, boolean, text) from public;
grant execute on function public.set_comment_resolved(uuid, boolean, text) to anon, authenticated;

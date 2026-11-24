-- Feed'in yayınlandığı herkese açık kova ve publish-feed'in son yüklediği içeriğin özeti.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feed', 'feed', true, 65536, array['application/json'])
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;
-- Kovaya yazma politikası yok: yalnızca service_role (publish-feed) yükler; herkes yalnızca okur (public kova).

create table private.feed_state (
  key text primary key,
  value text not null,
  updated_at timestamptz not null default now()
);
revoke all on private.feed_state from public, anon, authenticated;

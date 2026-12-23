-- Language packs: a public, read-only storage bucket holding index.json and <code>.kcpack files
-- (built by scripts/build-packs.sh). The app downloads from
--   <project>/storage/v1/object/public/language-packs/index.json
-- and checks each file's SHA-256 against index.json. Only the project owner uploads (service key, never in the app).

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('language-packs', 'language-packs', true, 20971520, array['application/octet-stream', 'application/json'])
on conflict (id) do update set public = excluded.public, file_size_limit = excluded.file_size_limit,
                               allowed_mime_types = excluded.allowed_mime_types;
-- No insert/update/delete policies: with row level security on storage.objects, anonymous and signed-in users
-- can only read this public bucket.

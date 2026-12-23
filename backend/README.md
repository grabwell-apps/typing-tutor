# Grabwell Typing Tutor online test library (Supabase)

The Typing Test page can download extra test texts from an online library. The library is a single Supabase
table, `library_texts`, that anyone holding the project's **public** key can read (published rows only) and
nobody can change with that key. The app never needs an account or a login.

```
backend/
  supabase/config.jsonc                    local stack settings (from `supabase init`)
  supabase/migrations/…_test_library.sql   the table, its checks, and the read-only access rule
  supabase/seed.sql                        starter texts (original; 10 English, 1 Spanish, 1 unpublished draft)
  scripts/smoke-test.sh                    checks the access rules over HTTP
  scripts/app-integration-test.sh          runs the app's own library client against the local stack
```

## The table

| Column | Notes |
| --- | --- |
| `slug` | Stable id, lower case with hyphens (`river-delta`). The app keys texts by it. |
| `title` | Up to 80 characters. |
| `level` | `beginner`, `intermediate` or `advanced`. |
| `category` | Free text, up to 30 characters (`Science`, `Business`…). Known ones get their own icon. |
| `language` | BCP 47 tag (`en`, `es`, `pt-BR`). The app asks for one language at a time. |
| `body` | 60–6,000 characters. Curly quotes and dashes are straightened by the app; line breaks become spaces. |
| `published` | Only published rows are visible to the app. Use `false` for drafts. |
| `word_count`, `created_at`, `updated_at` | Filled in by the database. |

## Run it on this Mac

Needs Docker (Colima or Docker Desktop) and the Supabase CLI (`brew install supabase/tap/supabase`).

```sh
colima start                       # or open Docker Desktop
cd backend
supabase start -x realtime,storage-api,imgproxy,mailpit,postgres-meta,studio,edge-runtime,logflare,vector,supavisor
scripts/smoke-test.sh              # access rules
scripts/app-integration-test.sh    # the app's client against the local library
```

To build the app against the local library (plain http is allowed only for 127.0.0.1 / localhost):

```sh
cd ..   # the repository root
TYPING_TUTOR_LIBRARY_URL=http://127.0.0.1:54321 \
TYPING_TUTOR_LIBRARY_KEY=$(cd backend && supabase status -o env | sed -n 's/^PUBLISHABLE_KEY="\(.*\)"/\1/p') \
./scripts/build-app.sh
```

`supabase db reset` reloads the migration and seed; `supabase stop` (then `colima stop`) shuts it all down.

Note: the local stack lets requests through without checking the API key. A hosted project rejects a wrong
key with 401. The access rule itself (read-only, published rows only) is enforced in both.

## Put it online

1. Create a project at [supabase.com](https://supabase.com) (the free plan is plenty: each copy of the app asks
   for the list about twice a day).
2. Link this folder and push the table:
   ```sh
   cd backend
   supabase login
   supabase link --project-ref <your-project-ref>
   supabase db push
   ```
3. Load the starter texts once: open **SQL Editor** in the dashboard, paste `supabase/seed.sql`, run it. (Or
   `psql "<connection string>" -f supabase/seed.sql`.)
4. In the dashboard, **Project Settings → API Keys**, copy the project URL and the **publishable** key
   (`sb_publishable_…`; older projects call it the `anon` key).
5. In the repository root, copy `.env.example` to `.env` and fill in:
   ```
   TYPING_TUTOR_LIBRARY_URL=https://<your-project-ref>.supabase.co
   TYPING_TUTOR_LIBRARY_KEY=sb_publishable_…
   ```
6. `./scripts/build-app.sh`. The build prints `Online test library: https://…` when it picked the settings up.

The publishable key is meant to be public, so it is fine inside the app. **Never use the secret /
`service_role` key** there: it bypasses the access rule. The build script refuses it.

## Add or change texts

- Dashboard → **Table Editor → library_texts → Insert row**. Fill in slug, title, level, category, language and
  body; tick `published` when it is ready.
- Or SQL:
  ```sql
  insert into public.library_texts (slug, title, level, category, language, published, body)
  values ('tidal-power', 'Power from the Tides', 'intermediate', 'Science', 'en', true, '…');
  ```

The table rejects rows that break the rules above (bad level, slug or length). Apps pick up changes the next time
they refresh: when the Typing Test page opens and the last download is over 12 hours old, or when someone presses
**Refresh**. Unpublishing or deleting a row removes it from apps at their next refresh.

Only add texts you wrote or have the rights to; the starter texts were written for Grabwell Typing Tutor.

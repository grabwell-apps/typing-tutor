-- Grabwell Typing Tutor online test library.
-- Anyone with the project's public (anon / publishable) key can read published texts. Nobody can write
-- with that key: texts are added by the project owner (dashboard, SQL, or the service key on a server).

create table public.library_texts (
    id          uuid primary key default gen_random_uuid(),
    -- Stable identifier the app uses for progress and caching, e.g. 'river-delta'.
    slug        text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(slug) <= 60),
    title       text not null check (length(title) between 1 and 80),
    level       text not null check (level in ('beginner', 'intermediate', 'advanced')),
    category    text not null default 'General' check (length(category) between 1 and 30),
    -- BCP 47 language tag of the text, e.g. 'en', 'es', 'pt-BR'.
    language    text not null default 'en' check (language ~ '^[a-z]{2,3}(-[A-Za-z0-9]{2,8})*$'),
    -- Same limits the app applies to texts people paste in: at least 10 words, at most 6,000 characters.
    body        text not null check (length(body) between 60 and 6000),
    word_count  integer generated always as (
                    coalesce(array_length(regexp_split_to_array(trim(body), '\s+'), 1), 0)) stored,
    published   boolean not null default false,
    created_at  timestamptz not null default now(),
    updated_at  timestamptz not null default now()
);

comment on table public.library_texts is 'Typing-test passages that Grabwell Typing Tutor downloads into its Typing Test page.';

create index library_texts_published_language on public.library_texts (language, level, title) where published;

-- Keep updated_at current so the app can tell when a text changed.
create function public.library_texts_touch() returns trigger
    language plpgsql
    set search_path = ''
as $$
begin
    new.updated_at := now();
    return new;
end;
$$;

create trigger library_texts_touch
    before update on public.library_texts
    for each row execute function public.library_texts_touch();

-- Row-level security: read-only, published rows only, for everyone using the public key.
alter table public.library_texts enable row level security;

create policy "Published texts are readable by everyone"
    on public.library_texts
    for select
    to anon, authenticated
    using (published);

-- Belt and braces: the public roles get SELECT and nothing else, whatever the defaults are.
revoke all on public.library_texts from anon, authenticated;
grant select on public.library_texts to anon, authenticated;

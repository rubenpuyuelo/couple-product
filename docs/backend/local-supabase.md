# Local Supabase

## Requirements

- Node.js 20 or later to run the Supabase CLI through `npx`.
- Docker running locally.
- Do not use personal Supabase projects, credentials, service accounts, or remote links.

## Main Commands

```text
npx supabase --version
npx supabase start
npx supabase db reset
npx supabase status
npx supabase stop
```

## Source of Truth

`supabase/migrations/` is the source of truth for the database schema.

`supabase/schema.sql` is temporarily kept as a legacy reference to compare the
baseline migration with the sanitized private-app schema. Do not add new changes
directly to that file. Future schema changes must be introduced through a new
migration.

The current baseline reproduces legacy behavior. It is not approved for external
users until the multi-couple tenancy, RLS, and private storage migrations are
applied.

## Local Services

Local Analytics is disabled in `supabase/config.toml` for this baseline. It is
not required to validate schema migrations, and on Windows it can require Docker
daemon TCP exposure, which this repository does not use.

## Security

Do not connect external users to this baseline and do not deploy it as a public
product backend. Wait for the tenancy, RLS, and private storage migrations before
using this schema beyond local development and audit work.

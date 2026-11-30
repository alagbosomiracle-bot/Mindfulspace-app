# Database security and migration notes

## Scope and evidence

This document records repository evidence and the database changes reported
as previously applied in the Supabase SQL Editor. No remote database was
queried for this review.

Evidence labels used below:

- **Source-verified** means the checked-out Dart code reads or writes the
  named table/column or performs the named operation. It does not prove that
  the remote schema matches.
- **Owner-reported** means the change was reported as manually applied. There
  is no local migration or remote metadata evidence here to confirm it.
- **Unverified** means the repository does not establish the live database
  definition or state.

Before this task, repository inspection found no schema or migration SQL,
Supabase CLI configuration, or database migration files. This task adds a
metadata-only SQL verification script, not a schema script or migration. The
[README](../../README.md) otherwise contains Flutter starter guidance and a
link to this document. This absence is evidence about this checkout only; it
does not prove that Supabase has no remote migration history.

## Application table contract

The columns below are inferred from application queries and payloads. They are
not complete schema definitions: types, nullability, defaults, generated IDs,
constraints, indexes, and exact policy definitions are not established by the
Dart source.

| Table | Expected owner column | Columns used by the app | Operations needed by inspected code |
| --- | --- | --- | --- |
| `profiles` | `id` (the auth user ID) | `id`, `name`, `email` | `SELECT`, `INSERT`, `UPDATE` (`upsert` on sign-up; name lookup) |
| `journal_entries` | `user_id` | `id`, `user_id`, `content`, `mood`, `created_at` | `SELECT`, `INSERT`, `DELETE` |
| `moods` | `user_id` | `user_id`, `mood`, `created_at` | `SELECT`, `INSERT` |
| `meditation_sessions` | `user_id` | `user_id`, `minutes`, `duration`, `created_at` | `SELECT`, `INSERT` |
| `affirmation_favorites` | `user_id` | `user_id`, `affirmation`, `created_at` | `SELECT`, `INSERT`, `DELETE` |

These are **source-verified application assumptions**, not remotely verified
grants. In particular, no inspected operation requires client `TRUNCATE`, and
the inspected code does not require `UPDATE` on the four non-profile tables.
Reconfirm the permission matrix against every deployed client and database
function before changing grants.

The expected ownership model is:

- `profiles.id` identifies its owning `auth.users.id`.
- Each other table's `user_id` identifies its owning `auth.users.id`.
- User-scoped policies should limit reads and deletes with an owner predicate
  equivalent to `owner_column = auth.uid()`.
- Inserts should use an equivalent `WITH CHECK` predicate. Updates, if
  granted, must constrain both the existing row (`USING`) and resulting row
  (`WITH CHECK`) to the same authenticated owner.
- Client-side `.eq('user_id', user.id)` filters are not a substitute for RLS.
  Profiles are queried by `id` in the client, but that filter is not a
  substitute for a profile ownership policy either.

## Reported database changes

The following are **owner-reported, not independently verified**:

- RLS was enabled on all five tables.
- Ownership-based policies were applied and anonymous table access was
  removed.
- Authenticated permissions were restricted to required operations, and
  `TRUNCATE` was removed from client roles.
- Foreign keys from all five tables to `auth.users` were validated with
  `ON DELETE CASCADE`.
- Journal ownership constraints were added.
- Invalid legacy ownership records were cleaned up.
- None of the five tables was published for replication.

The exact SQL, policy names and predicates, constraint names, affected-row
counts, index definitions, grant details, and migration versions are not
present in this repository. Do not treat this list as a migration or as proof
that the live state is correct.

## Schema and migration evidence gaps

The repository does not contain table DDL or a migration history. The
following remain unverified and should be checked before release:

- Whether all five tables and expected columns exist, and their exact types,
  nullability, defaults, primary keys, and generated-ID behavior.
- The exact FK definitions and delete actions for each owner column, plus any
  journal ownership constraints.
- RLS enabled/forced state and every policy's roles, commands, `USING`, and
  `WITH CHECK` expressions.
- Effective table grants to `PUBLIC`, `anon`, `authenticated`, and other
  relevant roles, including the absence of client `TRUNCATE`.
- Existing indexes. The source suggests checking owner-key indexes and
  owner-plus-time access paths for history queries, but does not establish
  that any particular index is required or exists.
- Check, unique, exclusion, and other constraints (for example, any validation
  of session duration or favorite uniqueness).
- Replication publication membership and the current remote migration history.
- What cleanup was performed on legacy ownership data. No cleanup query or
  reusable cleanup script is supplied here.

### Migration reproducibility

The repository cannot reproduce the reported SQL Editor changes from source
control. Do not reconstruct historical SQL and label it as original.

For future reproducibility, first capture and review the current remote
metadata using the read-only queries below. After that evidence is reviewed
and database changes are explicitly approved, add a new, forward-only
migration representing the verified baseline or the next approved change.
Clearly label any newly reconstructed baseline as a new record based on
verified state, not as the historical SQL Editor script.

Legacy data cleanup is not part of a reusable schema migration. Any future
backfill or cleanup requires separate scope, a reviewed preview, a backup and
explicit approval; do not put destructive cleanup into these metadata queries
or a generic migration.

## Read-only Supabase metadata verification

Run [verify-metadata.sql](verify-metadata.sql) manually in the Supabase SQL
Editor after reviewing access and selecting the intended project. It contains
catalog and information-schema `SELECT` statements only; it does not inspect
application rows or return personal records. These queries have not been run
as part of this task.

Compare results against the expected table contract and permission matrix
above. Empty results can mean a missing table, absent metadata visibility, or
an unexpected schema; investigate rather than assuming success. In particular,
verify actual policy expressions and effective privileges, not just that RLS
is enabled.

## Account deletion requirements

The reported `ON DELETE CASCADE` relationships are not independently
verified. Before offering or relying on account deletion:

1. Verify all five owner FKs reference `auth.users(id)` and use the intended
   delete action. Identify any dependent data outside these five tables.
2. Perform account deletion through an authorized server-side flow. Never put
   a service-role credential in the mobile client or use client-side deletion
   as an administrative substitute.
3. Require the product-approved confirmation and reauthentication safeguards;
   revoke active sessions as appropriate and surface partial failures without
   claiming deletion succeeded.
4. Document retention and deletion behavior for backups, logs, exports,
   analytics, and any other copies. A database cascade alone does not establish
   immediate erasure from those systems.
5. Test with a synthetic account and verify related rows are removed without
   reading or exposing another person's data.

No account-deletion flow was identified in the inspected Dart source. These
are release requirements for any future account-deletion capability, not a
claim that deletion is currently implemented.

## Cross-account isolation test requirements

Use two synthetic accounts, A and B, in an approved non-production
environment. Authenticate requests separately as each user and verify:

- Each can read only its own profile, journal, mood, meditation, and favorite
  rows.
- A cannot insert a row owned by B; attempted owner changes on updates are
  rejected if updates are granted.
- A cannot update or delete B's rows, including by supplying B's row ID.
- The unauthenticated `anon` role cannot access these tables.
- Client roles cannot `TRUNCATE` any of the five tables.
- Normal login/account switching does not show the previous account's data.

RLS policies must enforce these results even if client filters are removed.
Do not use real user records for isolation tests.

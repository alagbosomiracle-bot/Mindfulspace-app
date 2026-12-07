# Database security and migration notes

## Scope and evidence

This document records repository evidence and database results confirmed by
the owner after manual application in the Supabase SQL Editor. No remote
database was queried by the assistant for this review.

Evidence labels used below:

- **Source-verified** means the checked-out Dart code reads or writes the
  named table/column or performs the named operation. It does not prove that
  the remote schema matches.
- **Owner-reported** means the change was reported as manually applied. There
  is no remote metadata evidence here to confirm it.
- **Owner-confirmed metadata** means the owner reports that the described
  metadata was checked. It is not an independent remote verification.
- **Unverified** means the repository does not establish the live database
  definition or state.

The initial repository review found no schema or migration history and no
Supabase CLI configuration. The Gratitude migration below is a new,
forward-only migration, not a reconstruction of historical SQL. The owner
reports applying it manually through the Supabase SQL Editor on December 2,
2026. There is no claim that it was registered by Supabase CLI or another
migration runner. The absence of earlier migration files is evidence about
this checkout only; it does not prove that Supabase has no remote migration
history. The [README](../../README.md) otherwise contains Flutter starter
guidance and a link to this document.

## Application table contract

The columns below are inferred from application queries and payloads. They are
not complete schema definitions: types, nullability, defaults, generated IDs,
constraints, indexes, and exact policy definitions are not established by the
Dart source.

| Table | Expected owner column | Columns used by the app | Operations needed by inspected code |
| --- | --- | --- | --- |
| `profiles` | `id` (the auth user ID) | `id`, `name`, `email` | `SELECT`, `INSERT`, `UPDATE` (`upsert` on sign-up; name lookup) |
| `journal_entries` | `user_id` | `id`, `user_id`, `content`, `mood`, `created_at`, `client_request_id` (local proposal) | `SELECT`, `INSERT`, `DELETE` |
| `moods` | `user_id` | `user_id`, `mood`, `created_at` | `SELECT`, `INSERT` |
| `meditation_sessions` | `user_id` | `user_id`, `minutes`, `duration`, `created_at` | `SELECT`, `INSERT` |
| `affirmation_favorites` | `user_id` | `user_id`, `affirmation`, `created_at` | `SELECT`, `INSERT`, `DELETE` |
| `gratitude_entries` | `user_id` | `id`, `user_id`, `content`, `created_at`, `client_request_id` | `SELECT`, `INSERT`, `DELETE` |

These are **source-verified application assumptions**, not remotely verified
grants. In particular, no inspected operation requires client `TRUNCATE`, and
the inspected code does not require `UPDATE` on the non-profile tables.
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

The repository does not contain historical table DDL or an established
migration history. The new Gratitude migration below does not establish the
definition of any pre-existing table. Owner-confirmed metadata for Gratitude
is summarized below; full policy expressions and runtime isolation remain
unverified. The following remain unverified and should be checked before
release:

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

The repository cannot reproduce the reported SQL Editor changes for the
original five tables from source control. Do not reconstruct historical SQL
and label it as original.

The file
[20261202083000_create_gratitude_entries.sql](../../supabase/migrations/20261202083000_create_gratitude_entries.sql)
is the new forward-only migration. It intentionally uses ordinary `CREATE`
statements rather than `IF NOT EXISTS`, so a conflicting object causes the
transaction to fail rather than being silently accepted. The owner reports
that this SQL was applied manually in the Supabase SQL Editor on December 2,
2026. This repository does not establish that the SQL was registered in a
migration runner or that the file matches an independently captured remote
migration record.

Legacy data cleanup is not part of a reusable schema migration. Any future
backfill or cleanup requires separate scope, a reviewed preview, a backup and
explicit approval; do not put destructive cleanup into these metadata queries
or a generic migration.

### Gratitude table: owner-confirmed application

The owner confirms these metadata results after manual SQL Editor
application on December 2, 2026:

- RLS is enabled, with three authenticated ownership policies.
- The `user_id` foreign key to `auth.users(id)` is validated and uses
  `ON DELETE CASCADE`.
- The owner/request-ID unique constraint and blank-content constraint exist.
- All five expected columns are non-nullable.
- The three expected indexes are present.
- Anonymous `SELECT`, `INSERT`, `UPDATE`, and `DELETE` are denied.
- Authenticated `SELECT`, `INSERT`, and `DELETE` are permitted; `UPDATE` and
  `TRUNCATE` are denied.
- The table is not published for replication.

These results are **owner-confirmed, not independently verified**. Exact
policy expressions and direct two-account RLS isolation testing remain
outstanding. The migration file is preserved as the new migration record; it
must not be described as a historical migration or as CLI-registered.

The table stores one private text entry per row. Its `client_request_id`
unique per owner supports retry reconciliation without `UPDATE` privileges.
The owner/time/ID index supports newest-first history. The migration does not
modify existing tables, policies, grants, or user records.

#### Ambiguous save failures

For each new logical save, the Gratitude service generates one
`client_request_id` and keeps it with the draft until the operation is
confirmed. On a network timeout or lost response:

1. Keep the text and request ID; do not report success or generate a new ID.
2. Query by both the bound `user_id` and `client_request_id`, with RLS still
   enforcing ownership.
3. If one row exists and its content matches the submitted text, reconcile
   the operation as saved.
4. If no row exists, retry an `INSERT` with the same request ID. If the unique
   constraint reports a duplicate, query again and apply the same content
   comparison.
5. If the lookup also fails, keep the draft/request ID and show a retryable
   error. If a row exists with different content, fail explicitly and do not
   overwrite it.

Do not use `UPSERT` for reconciliation: it can require `UPDATE` privileges
and an update policy, neither of which this design grants. Bind the operation
to the authenticated account and stop reconciliation if the account changes.
Test this by simulating a lost response after the first insert, then retrying
with the same request ID; there must be exactly one matching row. A new
intentional entry must use a new request ID.
The request ID and draft remain in screen/service memory for retries. They
are lost if the app process is terminated; unsaved drafts are not persisted
locally. A successfully committed row remains available from Supabase after
an app restart.

## Read-only Supabase metadata verification

Run [verify-metadata.sql](verify-metadata.sql) in the Supabase SQL Editor
after reviewing access and selecting the intended project. It checks the
original five tables. The separate
[verify-gratitude-metadata.sql](verify-gratitude-metadata.sql) checks the
Gratitude table's columns/defaults, constraints, indexes, policies,
direct and effective grants, and publication membership. Both scripts contain
read-only catalog/information-schema queries; neither reads application rows
or returns personal records. The owner-reported results do not establish that
these repository scripts were run, and the scripts have not been run by the
assistant.

Compare results against the expected table contract and permission matrix
above. Empty results can mean a missing table, absent metadata visibility, or
an unexpected schema; investigate rather than assuming success. In particular,
verify actual policy expressions and effective privileges, not just that RLS
is enabled.

Before any future database change, confirm project identity and migration
history, then use the approved deployment process. This checkout has no
established Supabase CLI configuration or historical migration sequence, so
do not infer CLI registration from the migration file.

#### Synthetic two-account isolation test

In an approved non-production project, use two synthetic accounts, A and B,
and synthetic gratitude text only:

1. As each account, insert an entry with its own `user_id` and a fresh
   `client_request_id`; confirm each can read and delete its own entry.
2. As A, verify that B's row is not returned when queried by ID or request ID.
   Attempt an insert with B's `user_id` and a delete using B's row ID; both
   must be rejected or affect no rows, without revealing B's content.
3. As `anon`, verify that table reads and writes are denied. Confirm effective
   authenticated privileges include only `SELECT`, `INSERT`, and `DELETE`,
   with `UPDATE` and `TRUNCATE` denied.
4. Switch from A to B in the application and verify that A's loaded entries
   and pending request state are not displayed or reused.
5. Verify an approved synthetic-account deletion cascades to its own
   Gratitude rows. Also confirm existing journal rows, counts, and history
   remain unchanged.

Also test the save-reconciliation path by simulating a lost response after an
insert, retrying with the same request ID, and confirming only one row exists.
Confirm a new intentional entry uses a different request ID.

Do not use production or real user records for these checks.

#### Rollback and data preservation

The migration has no automatic destructive rollback. If deployment fails,
its transaction should leave no partial objects. If the feature must be
disabled after successful deployment, disable the application route and
revoke the new table's client grants while retaining the table and all rows.
Do not drop the table as a routine rollback. Any eventual table removal or
data deletion requires a separate review, an approved backup/retention plan,
confirmation of the data-handling impact, and explicit authorization.

## Account deletion requirements

The reported `ON DELETE CASCADE` relationships are not independently
verified. If the Gratitude migration is applied, verify its new FK as well.
Before offering or relying on account deletion:

1. Verify all applicable owner FKs reference `auth.users(id)` and use the
   intended delete action. Identify any dependent data outside these tables.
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

The original audit predated the local account-deletion flow added in Prompt 011.
The client remains gated pending deployment and verification. See the
[release-readiness register](../release-readiness.md) for the rollout.

## Cross-account isolation test requirements

Use two synthetic accounts, A and B, in an approved non-production
environment. Authenticate requests separately as each user and verify:

- Each can read only its own profile, journal, mood, meditation, favorite, and
  Gratitude rows.
- A cannot insert a row owned by B; attempted owner changes on updates are
  rejected if updates are granted.
- A cannot update or delete B's rows, including by supplying B's row ID.
- The unauthenticated `anon` role cannot access these tables.
- Client roles cannot `TRUNCATE` any of the six tables.
- Normal login/account switching does not show the previous account's data.

RLS policies must enforce these results even if client filters are removed.
Do not use real user records for isolation tests.

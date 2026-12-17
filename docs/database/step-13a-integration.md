# Step 13A — Isolated Supabase candidate verification

The workflow stages the Step 12 candidate under its migration timestamp in a fresh runner-local directory. The authoritative baseline path remains empty. A fresh job starts with the candidate and both pending migrations. An incremental job starts with the candidate alone, inserts one synthetic legacy journal, then applies the two pending migrations using CLI 3.5.0 migration up with its default local target. The incremental SQL check verifies that the pre-upgrade journal survived and retains a null request ID.

Both jobs start the real local Supabase stack. Successful candidate application exercises the stack migration role's ability to assign the captured owners and replay the postgres default ACLs and verify the platform-provided supabase_admin defaults. A stack catalog check verifies schema, table, sequence and deletion routine ownership, effective role switching, RLS, grants and routine execution restrictions. A failure in either scenario blocks promotion. Plain Windows PostgreSQL accepted the candidate with synthetic managed-role fixtures in Step 12. The actual Supabase migration role remains unverified until this workflow succeeds.

The HTTP suite exercises synthetic email confirmation and recovery, password sign-in, account-bound access on all six active relations, anonymous and cross-account denial, legacy journal quarantine, same-user duplicate journal rejection with owner-scoped reconciliation, independent request IDs across users, favorite uniqueness, direct deletion RPC denial, Edge gateway authorization, Storage safeguards, cascade cleanup and deleted-session rejection. Runtime results require the hosted jobs. All HTTP and SMTP inspection targets are pinned to loopback, redirects are constrained, and database fixtures run through the local Docker container. The workflow copies a local config, exactly three approved migration inputs and the deletion function into a clean directory. It uses no linked project files, remote target flags, production secrets or production data. Cleanup uses the local stop command with no backup and runs after success or failure. Hosted runners are ephemeral if cancellation or infrastructure loss prevents the cleanup step.

## Data API evidence

The recorded production dashboard showed zero of seven exposed with amber indicators. The production SQL evidence showed authenticated grants on the six active tables and no anonymous table privileges. The stack contract checks those grants independently of actual HTTP results. Each job then tests authenticated owner access and denial at PostgREST. These checks establish the behavior of the restored configuration. The hosted dashboard count, warning cause and production gateway behavior still require separate production evidence. https://supabase.com/docs/guides/api/securing-your-api

## Owner publication and dispatch

Use standard hosted runners only after checking the repository's Actions allowance and confirming both jobs fit with paid overage disabled. GitHub requires a workflow using workflow_dispatch to exist on the default branch before manual dispatch. If this workflow is unregistered there, obtain separate authorization to register the manual workflow on the default branch, then dispatch the reviewed verification ref. A branch push alone does not register a new manual workflow. https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow
https://docs.github.com/en/actions/concepts/billing-and-usage

From the repository root, after approval, run the following with an empty staging area. Stop if the staged file list differs from the manifest.

    if (git diff --cached --name-only) { throw 'Review existing staged changes before continuing.' }
    git switch -c verification/mindfulspace-supabase-candidate
    if ($LASTEXITCODE) { throw 'Branch creation failed.' }
    $approved = @(
      '.github/workflows/supabase-integration.yml'
      '.gitignore'
      'docs/database/step-12-restoration.md'
      'docs/database/step-13a-integration.md'
      'supabase/config.jsonc'
      'supabase/baseline/candidates/20261201000000_production_candidate.sql'
      'supabase/migrations/20261207090000_delete_verified_account.sql'
      'supabase/migrations/20261207100000_journal_request_identity.sql'
      'supabase/functions/delete-account/index.ts'
      'supabase/tests/isolation.mjs'
      'supabase/tests/seed-incremental.sql'
      'supabase/tests/verify-incremental.sql'
      'supabase/tests/verify-stack-contract.sql'
    )
    git add -- $approved
    if ($LASTEXITCODE) { throw 'Staging failed.' }
    $unexpected = @(git diff --cached --name-only | Where-Object { $_ -notin $approved })
    if ($unexpected.Count) { throw ('Unexpected staged paths: ' + ($unexpected -join ', ')) }
    git diff --cached --check
    if ($LASTEXITCODE) { throw 'Staged whitespace check failed.' }
    git diff --cached --stat
    git diff --cached

After reviewing the staged diff, commit and push only the isolated branch:

    git commit -m "Prepare isolated MindfulSpace Supabase candidate verification"
    if ($LASTEXITCODE) { throw 'Commit failed.' }
    git push --set-upstream origin verification/mindfulspace-supabase-candidate

Once the workflow is registered on the actual default branch and owner approval is confirmed, dispatch the verification branch:

    gh workflow run supabase-integration.yml --ref verification/mindfulspace-supabase-candidate
    gh run list --workflow supabase-integration.yml --branch verification/mindfulspace-supabase-candidate --limit 5
    gh run watch RUN_ID --exit-status

Replace RUN_ID with the ID of your dispatch. In the GitHub UI, use Actions, select Isolated Supabase integration, then Run workflow and select the verification branch. Review both jobs, especially migration ownership failures, endpoint behavior and cleanup. Keep the verified baseline path closed until the full evidence is reviewed.

## Local validation

The workflow parsed as YAML and all three shell blocks passed bash syntax checking. Both staging paths executed locally and staged exactly three migrations for fresh and one initially for incremental, with only the two forward files in the pending folder. No CSV, environment file or linked project ref entered either staged directory. Git confirmed the catalog export is ignored and no review files are tracked. Node syntax and all six mocked deletion tests passed. Supabase CLI 3.5.0 help confirmed migration up targets local by default and supports an explicit work directory.

The new stack contract passed on the retained synthetic PostgreSQL 17.12 databases. The seed and preservation checks passed on the previously migrated synthetic database. The fixture was narrowed to the required Auth user ID after the earlier plain PostgreSQL shim lacked optional Auth columns. An unseeded run of the preservation assertion correctly failed. The original Step 12 migration tests cover actual upgrade ordering on plain PostgreSQL. The disposable database is stopped. Git diff --check passed with inherited line-ending notices.
Supabase CLI 3.5.0 also validated the local configuration with no errors or warnings. Docker and the live Supabase services were unavailable locally, so hosted execution remains pending.

## Step 13C.9 candidate prerequisite

Run 4 failed at zero-based statement 101 with SQLSTATE 42501. The Step 12 record and original catalog remain the reference. The revised candidate changes how the defaults are established. PostgreSQL 17 must already supply the supabase_admin public defaults from [Supabase initialization](https://github.com/supabase/postgres/blob/17.12.0.006/migrations/db/init-scripts/00000000000000-initial-schema.sql). Never grant the migration role membership to replay them.

Before commit the candidate compares the entire public default ACL against 96 captured grants. Each of postgres and supabase_admin must grant all eight table privileges (including MAINTAIN), three sequence privileges and function EXECUTE to anon, authenticated, postgres and service_role, with the creator as grantor and no grant options. Additional public entries or any global default ACL fail verification. These defaults apply to future objects. Existing object restrictions remain separate. Investigate drift before proceeding.

Synthetic PostgreSQL 17.12 passed both restricted-role paths with modeled platform defaults. Real Supabase startup and HTTP verification remain mandatory. Revised candidate SHA-256 (LF) is 98e70ff428a42c4ed6cfcd7ad787bc0c94fb82156e195f4df1dd9ca46c323d31.

# Step 14 - Authoritative database baseline promotion
Date: 2026-12-17
## Verification provenance
Production catalog captured on 2026-12-15.
Verified candidate commit:
71dc0508e83ed4c84a0e8a89a390f736ae3ccbe6
Successful isolated integration:
https://github.com/alagbosomiracle-bot/Mindfulspace-app/actions/runs/50020083888
Both fresh and incremental Supabase integration jobs passed.
Authentication, ownership isolation, journal preservation,
account deletion safeguards and cleanup passed.
These results establish isolated behavior, not production parity.
## Authoritative baseline
Reference:
supabase/baseline/20261201000000_verified_production.sql
Active migration:
supabase/migrations/20261201000000_verified_production.sql
Original candidate retained as verification evidence.
Git blob:
dcb0bf89b5f07bf9da22f4c7a26a5560b8c712ef
SHA-256 (LF):
98e70ff428a42c4ed6cfcd7ad787bc0c94fb82156e195f4df1dd9ca46c323d31
All three baseline copies must remain identical.
## Active migration sequence
1. 20261201000000_verified_production.sql
2. 20261207090000_delete_verified_account.sql
3. 20261207100000_journal_request_identity.sql
Pending migration SHA-256 values (LF):
Account deletion:
cf0b87d48a32ccc8515b0f7c470529f4d793214666447331febbc5e80af0c74d
Journal request identity:
c5670b7aa56f2b05765502ed74db97a248178868b0548170fe616753730f1d15
## Historical migrations
Preserved under supabase/historical-migrations/:
20261202083000_create_gratitude_entries.sql
Git blob: c6455e69a80a0621c9b5d532b4218bbef1c18060
20261207110000_secure_legacy_journals.sql
Git blob: 5a1a67abb9e17c373220baf06c45bd3811b1b90f
20261207120000_unique_affirmation_favorites.sql
Git blob: 9ba7395f443e65b50d495855caef9a01052d4c68
These changes are incorporated into the reconstructed baseline.
Do not reapply them as independent forward migrations.
## Workflow validation
Updated workflow Git blob:
b1d12f583a17a6af82bcbd91bfef21c9d1f7a860
Local validation:
- Bash syntax: 3/3 passed.
- Migration staging: 8/8 passed.
- Diagnostic JavaScript syntax: passed.
- Diagnostic regression: 5/5 passed.
- Temporary fixtures removed.
- Baseline SQL and pending migration contents preserved.
Full YAML parser validation remains outstanding.
Final hosted verification of the promoted structure remains pending.
The exact migration inventory restriction is release-specific.
Future migration additions require reviewed workflow updates.
## Production deployment restrictions
Production has not been modified during promotion.
Before production deployment:
- Verify live schema and migration ledger status.
- Resolve configuration and Data API discrepancies.
- Confirm backup and recovery readiness.
- Validate CLI 3.5.0 command syntax and target selection.
- Review migration ledger reconciliation separately.
- Require a dry-run listing exactly the two pending migrations.
- Obtain explicit production deployment authorization.
Earlier rollout command examples are not authorized commands.
Their remote-target flags require independent validation.
Account deletion must remain disabled in distributed clients
until the production backend is verified.
No production credentials or user records belong in Git.

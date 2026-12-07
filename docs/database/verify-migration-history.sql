-- Read-only. Run verify-metadata.sql first and confirm the ledger table exists.
-- Compare versions and names against the approved repository and actual metadata.
-- Migration statements are deliberately omitted from the output.
BEGIN TRANSACTION READ ONLY;

WITH expected(version, migration) AS (
  VALUES
    ('20261202083000', 'create_gratitude_entries'),
    ('20261207090000', 'delete_verified_account'),
    ('20261207100000', 'journal_request_identity')
)
SELECT coalesce(e.version, a.version) AS version, e.migration AS expected_name,
  a.name AS ledger_name,
  CASE
    WHEN e.version IS NULL THEN 'remote only'
    WHEN a.version IS NULL THEN 'local only'
    WHEN e.migration IS DISTINCT FROM a.name THEN 'verify name and metadata'
    ELSE 'ledger entry present'
  END AS ledger_status
FROM expected e
FULL JOIN supabase_migrations.schema_migrations a USING (version)
ORDER BY version;

ROLLBACK;

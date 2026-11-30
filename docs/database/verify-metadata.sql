-- Read-only Supabase/PostgreSQL metadata checks.
-- These queries inspect catalog metadata only; they do not read application rows.

WITH expected(table_name) AS (
  VALUES
    ('profiles'),
    ('journal_entries'),
    ('moods'),
    ('meditation_sessions'),
    ('affirmation_favorites')
)
SELECT
  expected.table_name,
  relation.relkind AS relation_kind,
  relation.relrowsecurity AS rls_enabled,
  relation.relforcerowsecurity AS rls_forced
FROM expected
LEFT JOIN pg_class AS relation
  ON relation.oid = to_regclass(format('public.%I', expected.table_name))
ORDER BY expected.table_name;

SELECT
  table_name,
  column_name,
  data_type,
  is_nullable,
  character_maximum_length,
  numeric_precision
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
ORDER BY table_name, ordinal_position;

SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies
WHERE schemaname = 'public'
  AND tablename IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
ORDER BY tablename, policyname;

SELECT
  table_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.table_privileges
WHERE table_schema = 'public'
  AND table_name IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
  AND grantee IN ('PUBLIC', 'anon', 'authenticated', 'service_role')
ORDER BY table_name, grantee, privilege_type;

WITH expected(table_name) AS (
  VALUES
    ('profiles'),
    ('journal_entries'),
    ('moods'),
    ('meditation_sessions'),
    ('affirmation_favorites')
),
client_roles(role_name) AS (
  VALUES
    ('anon'),
    ('authenticated')
),
privileges(privilege_name) AS (
  VALUES
    ('SELECT'),
    ('INSERT'),
    ('UPDATE'),
    ('DELETE'),
    ('TRUNCATE')
)
SELECT
  client_roles.role_name,
  expected.table_name,
  privileges.privilege_name,
  CASE
    WHEN to_regclass(format('public.%I', expected.table_name)) IS NOT NULL
    THEN has_table_privilege(
      client_roles.role_name::name,
      format('public.%I', expected.table_name),
      privileges.privilege_name
    )
  END AS effective_privilege
FROM expected
CROSS JOIN client_roles
CROSS JOIN privileges
ORDER BY expected.table_name, client_roles.role_name, privileges.privilege_name;

SELECT
  constraint_table.relname AS table_name,
  constraint_record.conname AS constraint_name,
  constraint_record.contype AS constraint_type,
  referenced_table_ns.nspname AS referenced_schema,
  referenced_table.relname AS referenced_table,
  pg_get_constraintdef(constraint_record.oid, true) AS definition
FROM pg_constraint AS constraint_record
JOIN pg_class AS constraint_table
  ON constraint_table.oid = constraint_record.conrelid
JOIN pg_namespace AS constraint_table_ns
  ON constraint_table_ns.oid = constraint_table.relnamespace
LEFT JOIN pg_class AS referenced_table
  ON referenced_table.oid = constraint_record.confrelid
LEFT JOIN pg_namespace AS referenced_table_ns
  ON referenced_table_ns.oid = referenced_table.relnamespace
WHERE constraint_table_ns.nspname = 'public'
  AND constraint_table.relname IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
ORDER BY constraint_table.relname, constraint_record.conname;

SELECT
  schemaname,
  tablename,
  indexname,
  indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
ORDER BY tablename, indexname;

SELECT
  publication.pubname,
  publication_tables.schemaname,
  publication_tables.tablename
FROM pg_publication_tables AS publication_tables
JOIN pg_publication AS publication
  ON publication.pubname = publication_tables.pubname
WHERE publication_tables.schemaname = 'public'
  AND publication_tables.tablename IN (
    'profiles',
    'journal_entries',
    'moods',
    'meditation_sessions',
    'affirmation_favorites'
  )
ORDER BY publication.pubname, publication_tables.tablename;

SELECT
  table_schema,
  table_name
FROM information_schema.tables
WHERE table_schema = 'supabase_migrations'
  AND table_name = 'schema_migrations';

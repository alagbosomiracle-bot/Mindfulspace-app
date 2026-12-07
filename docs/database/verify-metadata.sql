-- Read-only Supabase/PostgreSQL metadata checks.
-- These queries inspect catalog metadata only; they do not read application rows.

BEGIN TRANSACTION READ ONLY;

WITH expected(table_name) AS (
  VALUES
    ('profiles'),
    ('journal_entries'),
    ('moods'),
    ('meditation_sessions'),
    ('affirmation_favorites'),
    ('gratitude_entries')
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
    'affirmation_favorites',
    'gratitude_entries'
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
    'affirmation_favorites',
    'gratitude_entries'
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
    'affirmation_favorites',
    'gratitude_entries'
  )
  AND grantee IN ('PUBLIC', 'anon', 'authenticated', 'service_role')
ORDER BY table_name, grantee, privilege_type;

WITH expected(table_name) AS (
  VALUES
    ('profiles'),
    ('journal_entries'),
    ('moods'),
    ('meditation_sessions'),
    ('affirmation_favorites'),
    ('gratitude_entries')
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
    ('TRUNCATE'),
    ('REFERENCES'),
    ('TRIGGER')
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
  constraint_record.convalidated AS validated,
  constraint_record.confdeltype AS delete_action_code,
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
    'affirmation_favorites',
    'gratitude_entries'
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
    'affirmation_favorites',
    'gratitude_entries'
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
    'affirmation_favorites',
    'gratitude_entries'
  )
ORDER BY publication.pubname, publication_tables.tablename;

SELECT
  table_schema,
  table_name
FROM information_schema.tables
WHERE table_schema = 'supabase_migrations'
  AND table_name = 'schema_migrations';


-- Owner column definitions, owner FK target and action, including missing columns.
WITH expected(table_name, owner_column) AS (
  VALUES ('profiles', 'id'), ('journal_entries', 'user_id'), ('moods', 'user_id'),
    ('meditation_sessions', 'user_id'), ('affirmation_favorites', 'user_id'),
    ('gratitude_entries', 'user_id')
)
SELECT e.table_name, e.owner_column, a.attnotnull AS column_not_null,
  format_type(a.atttypid, a.atttypmod) AS owner_type,
  pg_get_constraintdef(c.oid) AS owner_foreign_key,
  c.convalidated AS validated, c.confdeltype = 'c' AS cascades
FROM expected e
LEFT JOIN pg_class t ON t.oid = to_regclass(format('public.%I', e.table_name))
LEFT JOIN pg_attribute a ON a.attrelid = t.oid AND a.attname = e.owner_column
  AND a.attnum > 0 AND NOT a.attisdropped
LEFT JOIN pg_constraint c ON c.conrelid = t.oid AND c.contype = 'f'
  AND c.conkey = ARRAY[a.attnum]
ORDER BY e.table_name;

-- Also verify the owner/request-ID constraint and its backing unique index.
SELECT t.relname AS table_name, i.indisunique, i.indisvalid, i.indisready,
  pg_get_indexdef(i.indexrelid) AS definition
FROM pg_index i
JOIN pg_class t ON t.oid = i.indrelid
WHERE t.oid IN (to_regclass('public.gratitude_entries'), to_regclass('public.journal_entries'))
  AND i.indisunique
ORDER BY t.relname, definition;

-- Column grants can expose data even when table-level privileges are absent.
SELECT a.table_name, a.column_name, r.role_name, p.privilege_name,
  has_column_privilege(r.role_name::name, format('public.%I', a.table_name),
    a.column_name::name, p.privilege_name) AS effective_privilege
FROM information_schema.columns a
CROSS JOIN (VALUES ('anon'), ('authenticated')) r(role_name)
CROSS JOIN (VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('REFERENCES')) p(privilege_name)
WHERE a.table_schema = 'public'
  AND a.table_name IN ('profiles', 'journal_entries', 'moods',
    'meditation_sessions', 'affirmation_favorites', 'gratitude_entries')
ORDER BY a.table_name, a.ordinal_position, r.role_name, p.privilege_name;

ROLLBACK;

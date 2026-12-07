-- Read-only Supabase/PostgreSQL metadata checks for gratitude_entries.
-- These statements inspect catalog metadata only, never application rows.

SELECT
  to_regclass('public.gratitude_entries') AS resolved_table,
  relation.relkind AS relation_kind,
  relation.relrowsecurity AS rls_enabled,
  relation.relforcerowsecurity AS rls_forced
FROM (VALUES (1)) AS seed(value)
LEFT JOIN pg_class AS relation
  ON relation.oid = to_regclass('public.gratitude_entries');

SELECT
  table_name,
  column_name,
  data_type,
  udt_name,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'gratitude_entries'
ORDER BY ordinal_position;

SELECT
  constraint_record.conname AS constraint_name,
  constraint_record.contype AS constraint_type,
  referenced_table_ns.nspname AS referenced_schema,
  referenced_table.relname AS referenced_table,
  pg_get_constraintdef(constraint_record.oid, true) AS definition
FROM pg_constraint AS constraint_record
JOIN pg_class AS table_record
  ON table_record.oid = constraint_record.conrelid
JOIN pg_namespace AS table_ns
  ON table_ns.oid = table_record.relnamespace
LEFT JOIN pg_class AS referenced_table
  ON referenced_table.oid = constraint_record.confrelid
LEFT JOIN pg_namespace AS referenced_table_ns
  ON referenced_table_ns.oid = referenced_table.relnamespace
WHERE table_ns.nspname = 'public'
  AND table_record.relname = 'gratitude_entries'
ORDER BY constraint_record.conname;

SELECT
  schemaname,
  tablename,
  indexname,
  indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename = 'gratitude_entries'
ORDER BY indexname;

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
  AND tablename = 'gratitude_entries'
ORDER BY policyname;

SELECT
  table_name,
  grantee,
  privilege_type,
  is_grantable
FROM information_schema.table_privileges
WHERE table_schema = 'public'
  AND table_name = 'gratitude_entries'
  AND grantee IN ('PUBLIC', 'anon', 'authenticated')
ORDER BY grantee, privilege_type;

WITH client_roles(role_name) AS (
  VALUES ('anon'), ('authenticated')
),
privileges(privilege_name) AS (
  VALUES ('SELECT'), ('INSERT'), ('UPDATE'), ('DELETE'), ('TRUNCATE')
)
SELECT
  client_roles.role_name,
  privileges.privilege_name,
  CASE
    WHEN to_regclass('public.gratitude_entries') IS NOT NULL
    THEN has_table_privilege(
      client_roles.role_name::name,
      'public.gratitude_entries',
      privileges.privilege_name
    )
  END AS effective_privilege
FROM client_roles
CROSS JOIN privileges
ORDER BY client_roles.role_name, privileges.privilege_name;

SELECT
  publication.pubname,
  publication_tables.schemaname,
  publication_tables.tablename
FROM pg_publication_tables AS publication_tables
JOIN pg_publication AS publication
  ON publication.pubname = publication_tables.pubname
WHERE publication_tables.schemaname = 'public'
  AND publication_tables.tablename = 'gratitude_entries'
ORDER BY publication.pubname;

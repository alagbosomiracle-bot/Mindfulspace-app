-- Validate the real disposable stack catalog after all migrations.
BEGIN READ ONLY;
DO $$
DECLARE
  expected record;
  operation text;
BEGIN
  IF NOT EXISTS (SELECT FROM pg_namespace WHERE nspname = 'public'
                 AND pg_get_userbyid(nspowner) = 'pg_database_owner') THEN
    RAISE EXCEPTION 'Public schema owner differs from the captured candidate';
  END IF;
  IF NOT pg_has_role('authenticator', 'authenticated', 'SET')
     OR NOT pg_has_role('authenticator', 'anon', 'SET')
     OR NOT pg_has_role('authenticator', 'service_role', 'SET') THEN
    RAISE EXCEPTION 'PostgREST role switching contract failed';
  END IF;

  FOR expected IN SELECT * FROM (VALUES
      ('profiles', ARRAY['SELECT','INSERT','UPDATE']),
      ('journal_entries', ARRAY['SELECT','INSERT','DELETE']),
      ('moods', ARRAY['SELECT','INSERT']),
      ('meditation_sessions', ARRAY['SELECT','INSERT']),
      ('affirmation_favorites', ARRAY['SELECT','INSERT','DELETE']),
      ('gratitude_entries', ARRAY['SELECT','INSERT','DELETE']),
      ('journals', ARRAY[]::text[])
  ) AS tables(name, allowed)
  LOOP
    IF NOT EXISTS (SELECT FROM pg_class WHERE oid = to_regclass(format('public.%I',expected.name))
                   AND relrowsecurity AND NOT relforcerowsecurity
                   AND pg_get_userbyid(relowner) = 'postgres') THEN
      RAISE EXCEPTION 'Table ownership or RLS differs for %', expected.name;
    END IF;
    FOREACH operation IN ARRAY ARRAY['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER','MAINTAIN']
    LOOP
      IF has_table_privilege('anon', format('public.%I',expected.name), operation)
         OR has_table_privilege('authenticated', format('public.%I',expected.name), operation) IS DISTINCT FROM
            (operation = ANY(expected.allowed)) THEN
        RAISE EXCEPTION 'Unexpected table grant for % / %', expected.name, operation;
      END IF;
    END LOOP;
    FOREACH operation IN ARRAY ARRAY['SELECT','INSERT','UPDATE','REFERENCES']
    LOOP
      IF has_any_column_privilege('anon', format('public.%I',expected.name), operation)
         OR has_any_column_privilege('authenticated', format('public.%I',expected.name), operation) IS DISTINCT FROM
            (operation = ANY(expected.allowed)) THEN
        RAISE EXCEPTION 'Unexpected column grant for % / %', expected.name, operation;
      END IF;
    END LOOP;
  END LOOP;

  IF (SELECT count(*) FROM pg_class WHERE oid IN (
      to_regclass('public.journal_entries_id_seq'), to_regclass('public.meditation_sessions_id_seq'))
      AND relkind = 'S' AND pg_get_userbyid(relowner) = 'postgres') <> 2 THEN
    RAISE EXCEPTION 'Identity sequence ownership differs';
  END IF;
  IF NOT EXISTS (SELECT FROM pg_proc WHERE oid =
      to_regprocedure('public.delete_verified_mindfulspace_account(uuid)')
      AND prosecdef AND pg_get_userbyid(proowner) = 'postgres')
     OR has_function_privilege('anon','public.delete_verified_mindfulspace_account(uuid)','EXECUTE')
     OR has_function_privilege('authenticated','public.delete_verified_mindfulspace_account(uuid)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.delete_verified_mindfulspace_account(uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Deletion RPC owner or privilege contract failed';
  END IF;
END
$$;
ROLLBACK;

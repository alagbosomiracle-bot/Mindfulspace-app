BEGIN READ ONLY;
DO $$
BEGIN
  IF (SELECT count(*) FROM public.journal_entries
      WHERE user_id = 'f1000000-0000-4000-8000-000000000001'
        AND content = 'Synthetic pre-upgrade journal' AND client_request_id IS NULL) <> 1 THEN
    RAISE EXCEPTION 'Incremental migration did not preserve the legacy journal fixture';
  END IF;
END
$$;
ROLLBACK;

-- Secure the unused legacy journals table.
-- Production correction applied and verified on 2026-12-07.
-- Preserve the table and its existing structure.

BEGIN;

ALTER TABLE IF EXISTS public.journals
ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
    IF to_regclass('public.journals') IS NOT NULL THEN
        REVOKE ALL PRIVILEGES
        ON TABLE public.journals
        FROM PUBLIC, anon, authenticated;
    END IF;
END;
$$;

COMMIT;

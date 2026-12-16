-- Synthetic pre-upgrade row for disposable CI only.
BEGIN;
INSERT INTO auth.users (id)
VALUES ('f1000000-0000-4000-8000-000000000001');
INSERT INTO public.journal_entries (user_id, content)
VALUES ('f1000000-0000-4000-8000-000000000001', 'Synthetic pre-upgrade journal');
COMMIT;

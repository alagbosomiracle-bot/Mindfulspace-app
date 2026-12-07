-- Forward-only migration. It intentionally fails if the table,
-- index, or required roles already conflict with this definition.
BEGIN;

CREATE TABLE public.gratitude_entries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL
    REFERENCES auth.users (id)
    ON DELETE CASCADE,
  content text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  client_request_id uuid NOT NULL,
  CONSTRAINT gratitude_entries_content_not_blank
    CHECK (content ~ '[^[:space:]]'),
  CONSTRAINT gratitude_entries_user_request_id_key
    UNIQUE (user_id, client_request_id)
);

CREATE INDEX gratitude_entries_owner_created_at_idx
  ON public.gratitude_entries (user_id, created_at DESC, id DESC);

ALTER TABLE public.gratitude_entries ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES
  ON TABLE public.gratitude_entries
  FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, DELETE
  ON TABLE public.gratitude_entries
  TO authenticated;

CREATE POLICY gratitude_entries_select_own
  ON public.gratitude_entries
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = user_id);

CREATE POLICY gratitude_entries_insert_own
  ON public.gratitude_entries
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE POLICY gratitude_entries_delete_own
  ON public.gratitude_entries
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = user_id);

COMMIT;

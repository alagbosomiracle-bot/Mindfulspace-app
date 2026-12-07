-- Apply only after the journal schema and RLS checks pass.
-- Existing rows and older client writes keep a null request ID.
alter table public.journal_entries
  add column client_request_id uuid,
  add constraint journal_entries_owner_request_unique
    unique (user_id, client_request_id);

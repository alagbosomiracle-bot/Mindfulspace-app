-- Enforce unique affirmation favorites per user.
-- Production correction applied and verified on 2026-12-07.
-- One redundant record was removed with explicit approval.
-- Do not automatically delete records in other environments.

BEGIN;

LOCK TABLE public.affirmation_favorites
IN ACCESS EXCLUSIVE MODE;

ALTER TABLE public.affirmation_favorites
ADD CONSTRAINT affirmation_favorites_user_affirmation_key
UNIQUE (user_id, affirmation);

COMMIT;
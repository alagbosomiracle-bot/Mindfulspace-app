-- Local proposal. Verify the production inventory before applying.
create function public.delete_verified_mindfulspace_account(account_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  owned record;
  removed integer;
begin
  -- Prevent concurrent DDL from changing the deletion contract during this call.
  lock table auth.users, public.profiles, public.journal_entries,
    public.moods, public.meditation_sessions, public.affirmation_favorites,
    public.gratitude_entries in row exclusive mode;

  for owned in select * from (values
    ('profiles', 'id'),
    ('journal_entries', 'user_id'),
    ('moods', 'user_id'),
    ('meditation_sessions', 'user_id'),
    ('affirmation_favorites', 'user_id'),
    ('gratitude_entries', 'user_id')
  ) as required_tables(table_name, owner_column)
  loop
    if not exists (
      select 1
      from pg_catalog.pg_constraint c
      join pg_catalog.pg_attribute src
        on src.attrelid = c.conrelid and c.conkey = array[src.attnum]
      join pg_catalog.pg_attribute dst
        on dst.attrelid = c.confrelid and c.confkey = array[dst.attnum]
      where c.conrelid = pg_catalog.to_regclass('public.' || owned.table_name)
        and c.confrelid = 'auth.users'::pg_catalog.regclass
        and c.contype = 'f' and c.confdeltype = 'c' and c.convalidated
        and src.attname = owned.owner_column and dst.attname = 'id'
    ) then
      raise exception 'Account deletion cascade has not been verified';
    end if;
  end loop;

  -- Object cleanup requires a separate, verified Storage API workflow.
  if exists (select 1 from storage.objects o where o.owner_id::text = account_id::text) then
    raise exception 'Account has storage resources requiring review';
  end if;

  delete from auth.users where id = account_id;
  get diagnostics removed = row_count;
  return removed = 1;
end;
$$;

revoke all on function public.delete_verified_mindfulspace_account(uuid)
  from public, anon, authenticated;
grant execute on function public.delete_verified_mindfulspace_account(uuid)
  to service_role;

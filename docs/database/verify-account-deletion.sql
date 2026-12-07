-- Read-only inventory. Compare all results with the application table contract.
select c.conrelid::regclass as dependent_table,
       c.confrelid::regclass as referenced_table,
       c.convalidated as validated,
       pg_get_constraintdef(c.oid) as definition
from pg_constraint c
where c.contype = 'f' and c.confrelid = 'auth.users'::regclass
order by 1, 4;

select table_schema, table_name, column_name
from information_schema.columns
where table_schema in ('public', 'storage')
  and column_name in ('user_id', 'owner', 'owner_id', 'account_id')
order by 1, 2, 3;

select r.rolname,
       has_function_privilege(r.rolname, p.oid, 'EXECUTE') as can_execute
from pg_roles r
cross join pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where r.rolname in ('anon', 'authenticated', 'service_role')
  and n.nspname = 'public'
  and p.proname = 'delete_verified_mindfulspace_account';

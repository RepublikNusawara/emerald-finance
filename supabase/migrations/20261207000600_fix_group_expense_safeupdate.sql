-- Fix: saving a group expense from the app failed with
-- "DELETE requires a WHERE clause". PostgREST requests run with pg_safeupdate,
-- which rejects a DELETE without WHERE — including clearing the temp table
-- inside save_group_expense. SQL-console tests do not load safeupdate, so the
-- suites passed while every app save failed.
do $$
declare d text;
begin
  d := pg_get_functiondef('public.save_group_expense(uuid,uuid,text,numeric,uuid,date,uuid,text,text,text,jsonb)'::regprocedure);
  if position('delete from pg_temp._p;' in d) = 0 then
    raise exception 'anchor not found';
  end if;
  execute replace(d, 'delete from pg_temp._p;', 'delete from pg_temp._p where true;');
end $$;

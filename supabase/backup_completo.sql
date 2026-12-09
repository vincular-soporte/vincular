-- ════════════════════════════════════════════════════════════════════════
--  Vincular · Backup de TODOS los datos (solo lectura, no cambia nada)
--  Devuelve una fila por tabla con todos sus registros en formato JSON.
--  Correr en Supabase → SQL Editor y descargar el resultado como CSV.
-- ════════════════════════════════════════════════════════════════════════
select c.relname as tabla,
  (select count(*) from json_array_elements(x.datos::json)) as filas,
  x.datos
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join lateral (
  select (xpath('/row/d/text()',
     query_to_xml(format('select coalesce(json_agg(t), ''[]'')::text as d from public.%I t', c.relname), false, true, '')
  ))[1]::text as datos
) x0
cross join lateral (
  select replace(replace(replace(replace(replace(x0.datos,'&lt;','<'),'&gt;','>'),'&quot;','"'),'&apos;',''''),'&amp;','&') as datos
) x
where n.nspname = 'public' and c.relkind = 'r'
order by 1;

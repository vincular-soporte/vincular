-- ════════════════════════════════════════════════════════════════════════
--  Vincular · Diagnóstico (SOLO LECTURA, no cambia nada)
--  Correr en Supabase → SQL Editor y pasar el resultado de cada consulta.
-- ════════════════════════════════════════════════════════════════════════

-- 1) ¿Qué tablas tienen RLS activado? (una tabla con rls_activo = false queda abierta a cualquiera con la clave pública)
select c.relname as tabla, c.relrowsecurity as rls_activo
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r'
order by 1;

-- 2) Cómo están definidas las funciones que usan todas las políticas
select p.proname as funcion, p.prosecdef as security_definer, pg_get_functiondef(p.oid) as definicion
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname in ('is_admin', 'get_user_sede');

-- 3) Buckets de Storage y si son públicos
select id, name, public from storage.buckets;

-- 4) Políticas de Storage
select policyname, cmd, roles, qual, with_check
from pg_policies where schemaname = 'storage' order by 1;

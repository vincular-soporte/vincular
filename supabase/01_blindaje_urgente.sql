-- ════════════════════════════════════════════════════════════════════════
--  Vincular · Blindaje urgente de permisos (RLS)
--  Correr ENTERO en Supabase → SQL Editor. Corre dentro de una transacción:
--  si algo falla, no se aplica nada. Para volver atrás: 99_revertir_blindaje.sql
--
--  Antes de correrlo: sacá un backup (Database → Backups, o exportá las tablas).
-- ════════════════════════════════════════════════════════════════════════
begin;

-- ── 1. Solicitudes del formulario público ────────────────────────────────
-- Hoy la política "staff_gestiona_solicitudes" deja que CUALQUIER usuario con sesión
-- (cualquier centro o profesional) lea, edite y borre las solicitudes de TODOS los centros,
-- incluido el motivo de consulta. La reemplazamos por "cada centro ve solo las suyas".
drop policy if exists staff_gestiona_solicitudes on public.solicitudes_turno_publico;
-- (se puede correr más de una vez: primero borra lo que este mismo script crea)
drop policy if exists stp_sel on public.solicitudes_turno_publico;
drop policy if exists stp_upd on public.solicitudes_turno_publico;
drop policy if exists stp_del on public.solicitudes_turno_publico;

create policy stp_sel on public.solicitudes_turno_publico
  for select to authenticated
  using (is_admin() or sede_id = get_user_sede());

create policy stp_upd on public.solicitudes_turno_publico
  for update to authenticated
  using (is_admin() or sede_id = get_user_sede())
  with check (is_admin() or sede_id = get_user_sede());

create policy stp_del on public.solicitudes_turno_publico
  for delete to authenticated
  using (is_admin() or sede_id = get_user_sede());

-- El formulario público solo puede crear solicitudes "pendientes" y para un centro que exista.
-- (El visitante anónimo no puede leer la tabla sedes, por eso la verificación va en una función.)
create or replace function public.sede_existe(p_sede uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.sedes where id = p_sede);
$$;
revoke all on function public.sede_existe(uuid) from public;
grant execute on function public.sede_existe(uuid) to anon, authenticated;

drop policy if exists publico_inserta_solicitud on public.solicitudes_turno_publico;
create policy publico_inserta_solicitud on public.solicitudes_turno_publico
  for insert to anon
  with check (estado = 'pendiente' and public.sede_existe(sede_id));

-- Límites de largo para que nadie pueda cargar textos gigantes desde internet.
-- NOT VALID: se aplica a lo nuevo, no revisa lo que ya está cargado.
alter table public.solicitudes_turno_publico
  drop constraint if exists stp_largos;
alter table public.solicitudes_turno_publico
  add constraint stp_largos check (
        char_length(coalesce(nombre, ''))         <= 80
    and char_length(coalesce(apellido, ''))       <= 80
    and char_length(coalesce(whatsapp, ''))       <= 30
    and char_length(coalesce(motivo, ''))         <= 2000
    and char_length(coalesce(dia_preferido, ''))  <= 40
    and char_length(coalesce(hora_preferido, '')) <= 10
    and char_length(coalesce(modalidad, ''))      <= 30
    and char_length(coalesce(frecuencia, ''))     <= 30
  ) not valid;

-- ── 2. Turnos creados desde internet ─────────────────────────────────────
-- "publico_solicita_turno" deja que cualquiera, sin cuenta, cree turnos en la agenda
-- de cualquier centro. El formulario público actual NO la usa (escribe en
-- solicitudes_turno_publico), así que la quitamos.
-- ⚠️ Si hay otro formulario publicado que inserta directo en "turnos", va a dejar de funcionar.
drop policy if exists publico_solicita_turno on public.turnos;

-- ── 3. Pedidos al administrador ──────────────────────────────────────────
-- Hoy cualquier usuario puede crear pedidos a nombre de cualquier centro.
-- Ahora: el admin, el propio centro, o pedidos sin centro (soporte general).
drop policy if exists soladm_ins on public.solicitudes_admin;
create policy soladm_ins on public.solicitudes_admin
  for insert to authenticated
  with check (is_admin() or sede_id is null or sede_id = get_user_sede());

-- ── 4. Membresía del centro ──────────────────────────────────────────────
-- El centro puede editar su fila de "sedes" (nombre, logo). Como RLS protege filas y no
-- columnas, hoy también podría cambiarse el plan, el monto o el estado de la membresía.
-- Este trigger lo impide para todos menos el admin (y el SQL Editor del dashboard).
create or replace function public.proteger_membresia()
returns trigger language plpgsql set search_path = public as $$
begin
  if current_user in ('postgres', 'supabase_admin', 'service_role') or public.is_admin() then
    return new;
  end if;
  if new.id               is distinct from old.id
  or new.plan             is distinct from old.plan
  or new.monto_mensual    is distinct from old.monto_mensual
  or new.proximo_pago     is distinct from old.proximo_pago
  or new.estado_membresia is distinct from old.estado_membresia then
    raise exception 'Solo el administrador de Vincular puede modificar la membresía del centro';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_proteger_membresia on public.sedes;
create trigger trg_proteger_membresia
  before update on public.sedes
  for each row execute function public.proteger_membresia();

commit;

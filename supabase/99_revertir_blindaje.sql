-- Vincular · Revierte 01_blindaje_urgente.sql y deja las políticas como estaban el 08/12/2026.
begin;
drop policy if exists stp_sel on public.solicitudes_turno_publico;
drop policy if exists stp_upd on public.solicitudes_turno_publico;
drop policy if exists stp_del on public.solicitudes_turno_publico;
create policy staff_gestiona_solicitudes on public.solicitudes_turno_publico
  for all to authenticated using (true) with check (true);

drop policy if exists publico_inserta_solicitud on public.solicitudes_turno_publico;
create policy publico_inserta_solicitud on public.solicitudes_turno_publico
  for insert to anon with check (sede_id is not null);
alter table public.solicitudes_turno_publico drop constraint if exists stp_largos;
drop function if exists public.sede_existe(uuid);

create policy publico_solicita_turno on public.turnos
  for insert to anon with check (estado = 'pendiente_confirmar' and sede_id is not null);

drop policy if exists soladm_ins on public.solicitudes_admin;
create policy soladm_ins on public.solicitudes_admin
  for insert with check (auth.role() = 'authenticated');

drop trigger if exists trg_proteger_membresia on public.sedes;
drop function if exists public.proteger_membresia();
commit;

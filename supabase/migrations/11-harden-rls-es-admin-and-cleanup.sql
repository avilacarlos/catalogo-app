-- Endurece las politicas RLS del catalogo y limpia politicas antiguas
-- creadas por scripts previos (como schema_unificado.sql).
--
-- Que hace:
-- 1. Asegura que public.es_admin() valide auth.role() = 'authenticated' y
--    public.usuarios_autorizados con search_path seguro.
-- 2. Elimina TODAS las politicas previas en las 6 tablas del catalogo para
--    evitar que sobrevivan politicas permisivas como "Permitir lectura publica en clientes".
-- 3. Recrea unicamente las politicas minimas necesarias:
--    - categorias_verso: lectura anonima (solo activas), gestion total solo es_admin()
--    - versos: lectura anonima, gestion total solo es_admin()
--    - clientes, eventos, favoritos, selecciones: acceso exclusivo para es_admin()
--      (el catalogo publico opera mediante las RPCs SECURITY DEFINER de 08-catalog-rpcs.sql).

begin;

create or replace function public.es_admin()
returns boolean
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  return auth.role() = 'authenticated'
    and coalesce(auth.jwt() ->> 'email', '') <> ''
    and exists (
      select 1
      from public.usuarios_autorizados
      where lower(email) = lower(auth.jwt() ->> 'email')
    );
end;
$$;

alter table public.categorias_verso enable row level security;
alter table public.versos enable row level security;
alter table public.clientes enable row level security;
alter table public.eventos enable row level security;
alter table public.favoritos enable row level security;
alter table public.selecciones enable row level security;

-- Eliminar cualquier politica previa en las 6 tablas para no dejar residuos permisivos.
do $$
declare
  pol record;
begin
  for pol in
    select schemaname, tablename, policyname
    from pg_policies
    where schemaname = 'public'
      and tablename in (
        'categorias_verso',
        'versos',
        'clientes',
        'eventos',
        'favoritos',
        'selecciones'
      )
  loop
    execute format('drop policy if exists %I on %I.%I', pol.policyname, pol.schemaname, pol.tablename);
  end loop;
end;
$$;

-- categorias_verso: lectura publica de activas; administracion solo es_admin().
create policy "categorias_verso_select_anon"
  on public.categorias_verso
  for select
  to anon
  using (activo = true);

create policy "categorias_verso_admin_all"
  on public.categorias_verso
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- versos: lectura publica; administracion solo es_admin().
create policy "versos_select_anon"
  on public.versos
  for select
  to anon
  using (true);

create policy "versos_admin_all"
  on public.versos
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

-- clientes, eventos, favoritos, selecciones: solo es_admin().
create policy "clientes_admin_all"
  on public.clientes
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

create policy "eventos_admin_all"
  on public.eventos
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

create policy "favoritos_admin_all"
  on public.favoritos
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

create policy "selecciones_admin_all"
  on public.selecciones
  for all
  to authenticated
  using (public.es_admin())
  with check (public.es_admin());

commit;

-- Verificacion: deben aparecer solo las politicas limpias anteriores.
select tablename, policyname, roles, cmd, qual
from pg_policies
where schemaname = 'public'
  and tablename in (
    'categorias_verso',
    'versos',
    'clientes',
    'eventos',
    'favoritos',
    'selecciones'
  )
order by tablename, policyname;

-- Habilita Row Level Security (RLS) separando acceso publico y administracion,
-- y elimina la tabla heredada public.passwords.
--
-- IMPORTANTE:
-- 1. Ejecutar DESPUES de 08-catalog-rpcs.sql y DESPUES de desplegar el catalogo
--    que usa las funciones RPC (obtener_catalogo_por_slug, etc.).
-- 2. Verificar que en Supabase Auth > Providers > Email este desactivado
--    el registro publico de nuevos usuarios (Allow new users to sign up = OFF),
--    para que solo administradores autorizados obtengan el rol authenticated.

begin;

-- 1. Activar RLS en todas las tablas del catalogo.
alter table public.categorias_verso enable row level security;
alter table public.versos enable row level security;
alter table public.clientes enable row level security;
alter table public.eventos enable row level security;
alter table public.favoritos enable row level security;
alter table public.selecciones enable row level security;

-- 2. Politicas para categorias_verso (lectura publica activa; admin completo).
drop policy if exists "categorias_verso_select_anon" on public.categorias_verso;
create policy "categorias_verso_select_anon"
  on public.categorias_verso
  for select
  to anon
  using (activo = true);

drop policy if exists "categorias_verso_all_authenticated" on public.categorias_verso;
create policy "categorias_verso_all_authenticated"
  on public.categorias_verso
  for all
  to authenticated
  using (true)
  with check (true);

-- 3. Politicas para versos (lectura publica de catalogo; admin completo).
drop policy if exists "versos_select_anon" on public.versos;
create policy "versos_select_anon"
  on public.versos
  for select
  to anon
  using (true);

drop policy if exists "versos_all_authenticated" on public.versos;
create policy "versos_all_authenticated"
  on public.versos
  for all
  to authenticated
  using (true)
  with check (true);

-- 4. Politicas para tablas privadas de clientes/eventos (solo admin autenticado).
-- El acceso publico del catalogo ocurre exclusivamente via RPCs SECURITY DEFINER.
drop policy if exists "clientes_all_authenticated" on public.clientes;
create policy "clientes_all_authenticated"
  on public.clientes
  for all
  to authenticated
  using (true)
  with check (true);

drop policy if exists "eventos_all_authenticated" on public.eventos;
create policy "eventos_all_authenticated"
  on public.eventos
  for all
  to authenticated
  using (true)
  with check (true);

drop policy if exists "favoritos_all_authenticated" on public.favoritos;
create policy "favoritos_all_authenticated"
  on public.favoritos
  for all
  to authenticated
  using (true)
  with check (true);

drop policy if exists "selecciones_all_authenticated" on public.selecciones;
create policy "selecciones_all_authenticated"
  on public.selecciones
  for all
  to authenticated
  using (true)
  with check (true);

-- 5. Eliminar tabla heredada de V1 (passwords).
drop table if exists public.passwords;

commit;

-- Verificacion: confirmar RLS activo en las 6 tablas y que passwords ya no exista.
select tablename, rowsecurity
from pg_tables
where schemaname = 'public'
  and tablename in (
    'categorias_verso',
    'versos',
    'clientes',
    'eventos',
    'favoritos',
    'selecciones',
    'passwords'
  )
order by tablename;


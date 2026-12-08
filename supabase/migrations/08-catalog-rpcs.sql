-- Crea las funciones RPC publicas (SECURITY DEFINER) para que el catalogo
-- consulte un evento por su slug y administre favoritos/seleccion sin exponer
-- acceso directo a las tablas clientes, eventos, favoritos ni selecciones.
-- Seguro de ejecutar ANTES de desplegar el nuevo frontend y ANTES de activar RLS.

begin;

-- Asegura compatibilidad con slug 'xv' o 'xv-anos' en el resolver de categoria.
create or replace function public.resolver_categoria_verso_id(p_categoria text)
returns bigint
language plpgsql
stable
set search_path = public, pg_temp
as $$
declare
  v_norm text;
  v_id bigint;
begin
  v_norm := lower(
    translate(
      trim(coalesce(p_categoria, '')),
      'áéíóúüñÁÉÍÓÚÜÑ',
      'aeiouunAEIOUUN'
    )
  );

  if v_norm = '' then
    return null;
  end if;

  select id into v_id
  from public.categorias_verso
  where lower(
          translate(
            trim(nombre),
            'áéíóúüñÁÉÍÓÚÜÑ',
            'aeiouunAEIOUUN'
          )
        ) = v_norm
     or lower(trim(slug)) = v_norm
  order by id
  limit 1;

  if v_id is not null then
    return v_id;
  end if;

  if v_norm like '%xv%' then
    select id into v_id from public.categorias_verso where slug in ('xv', 'xv-anos') order by id limit 1;
  elsif v_norm like '%boda%' then
    select id into v_id from public.categorias_verso where slug = 'boda' order by id limit 1;
  elsif v_norm like '%baut%' then
    select id into v_id from public.categorias_verso where slug = 'bautizo' order by id limit 1;
  elsif v_norm like '%esquel%' or v_norm = 'varios' then
    select id into v_id from public.categorias_verso where slug = 'varios' order by id limit 1;
  end if;

  return v_id;
end;
$$;

-- 1. Obtener datos completos del catalogo para un slug puntual.
-- Si el evento no esta activo, solo devuelve su estado para evitar filtrar datos.
create or replace function public.obtener_catalogo_por_slug(p_slug text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_clean_slug text;
  v_event record;
  v_favoritos bigint[];
  v_selected_verse_id bigint;
begin
  v_clean_slug := nullif(trim(coalesce(p_slug, '')), '');
  if v_clean_slug is null then
    return null;
  end if;

  select
    e.id,
    e.cliente_id,
    e.categoria_id,
    e.festejado,
    e.slug,
    e.estado,
    c.nombre as cliente_nombre,
    cv.nombre as categoria_nombre,
    cv.slug as categoria_slug
  into v_event
  from public.eventos e
  left join public.clientes c on c.id = e.cliente_id
  left join public.categorias_verso cv on cv.id = e.categoria_id
  where e.slug = v_clean_slug
  limit 1;

  if not found then
    return null;
  end if;

  if v_event.estado <> 'activo' then
    return jsonb_build_object('estado', v_event.estado);
  end if;

  select coalesce(array_agg(f.verso_id order by f.id), '{}'::bigint[])
  into v_favoritos
  from public.favoritos f
  where f.evento_id = v_event.id;

  select s.verso_id
  into v_selected_verse_id
  from public.selecciones s
  where s.evento_id = v_event.id
  limit 1;

  return jsonb_build_object(
    'estado', v_event.estado,
    'evento', jsonb_build_object(
      'id', v_event.id,
      'categoria_id', v_event.categoria_id,
      'festejado', v_event.festejado,
      'slug', v_event.slug,
      'estado', v_event.estado,
      'clientes', jsonb_build_object('nombre', v_event.cliente_nombre)
    ),
    'categoria', jsonb_build_object(
      'id', v_event.categoria_id,
      'nombre', v_event.categoria_nombre,
      'slug', v_event.categoria_slug
    ),
    'favoritos', to_jsonb(v_favoritos),
    'selected_verse_id', v_selected_verse_id
  );
end;
$$;

-- 2. Alternar favorito validando evento activo y categoria del verso.
create or replace function public.alternar_favorito_catalogo(p_slug text, p_verso_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_event record;
begin
  select id, categoria_id
  into v_event
  from public.eventos
  where slug = nullif(trim(coalesce(p_slug, '')), '')
    and estado = 'activo'
  limit 1;

  if not found then
    raise exception 'Catalogo no disponible para actualizar favoritos.';
  end if;

  if not exists (
    select 1
    from public.versos v
    where v.id = p_verso_id
      and v.categoria_id = v_event.categoria_id
  ) then
    raise exception 'El verso no pertenece a la categoria de este catalogo.';
  end if;

  delete from public.favoritos
  where evento_id = v_event.id
    and verso_id = p_verso_id;

  if found then
    return jsonb_build_object('favorited', false);
  end if;

  insert into public.favoritos (evento_id, verso_id)
  values (v_event.id, p_verso_id)
  on conflict (evento_id, verso_id) do nothing;

  return jsonb_build_object('favorited', true);
end;
$$;

-- 3. Registrar seleccion oficial de verso validando evento activo y categoria.
create or replace function public.seleccionar_verso_catalogo(p_slug text, p_verso_id bigint)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_event record;
begin
  select id, categoria_id
  into v_event
  from public.eventos
  where slug = nullif(trim(coalesce(p_slug, '')), '')
    and estado = 'activo'
  limit 1;

  if not found then
    raise exception 'Catalogo no disponible para registrar la seleccion.';
  end if;

  if not exists (
    select 1
    from public.versos v
    where v.id = p_verso_id
      and v.categoria_id = v_event.categoria_id
  ) then
    raise exception 'El verso no pertenece a la categoria de este catalogo.';
  end if;

  insert into public.selecciones (evento_id, verso_id, estado)
  values (v_event.id, p_verso_id, 'seleccionado')
  on conflict (evento_id) do update
    set verso_id = excluded.verso_id,
        estado = 'seleccionado';

  return jsonb_build_object('selected_verse_id', p_verso_id);
end;
$$;

revoke all on function public.obtener_catalogo_por_slug(text) from public;
grant execute on function public.obtener_catalogo_por_slug(text) to anon, authenticated;

revoke all on function public.alternar_favorito_catalogo(text, bigint) from public;
grant execute on function public.alternar_favorito_catalogo(text, bigint) to anon, authenticated;

revoke all on function public.seleccionar_verso_catalogo(text, bigint) from public;
grant execute on function public.seleccionar_verso_catalogo(text, bigint) to anon, authenticated;

commit;


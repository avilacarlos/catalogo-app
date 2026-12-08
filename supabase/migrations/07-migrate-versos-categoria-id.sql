-- Etapa 1 de migracion de public.versos: agregar categoria_id sin romper
-- la compatibilidad actual con versos.categoria (ni con el panel administrativo).
-- Es idempotente y seguro para ejecutar en desarrollo y produccion.

begin;

-- 1. Agregar columna categoria_id (nullable durante la transicion) e indice.
alter table public.versos
  add column if not exists categoria_id bigint references public.categorias_verso(id);

create index if not exists idx_versos_categoria_id
  on public.versos(categoria_id);

-- 2. Funcion auxiliar para resolver el id de categoria desde texto heredado.
create or replace function public.resolver_categoria_verso_id(p_categoria text)
returns bigint
language plpgsql
stable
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

  -- Coincidencia directa por nombre normalizado o slug.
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

  -- Alias heredados de versos.categoria.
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

-- 3. Backfill inicial de categoria_id para los versos existentes.
update public.versos
set categoria_id = public.resolver_categoria_verso_id(categoria)
where categoria_id is null;

-- 4. Trigger temporal de sincronizacion bidireccional (categoria <-> categoria_id)
-- mientras el panel administrativo y el catalogo terminan la transicion.
create or replace function public.sync_versos_categoria()
returns trigger
language plpgsql
as $$
declare
  v_nombre text;
begin
  if new.categoria_id is not null and (
    new.categoria is null
    or trim(new.categoria) = ''
    or (tg_op = 'UPDATE' and new.categoria_id is distinct from old.categoria_id)
  ) then
    select nombre into v_nombre
    from public.categorias_verso
    where id = new.categoria_id;

    if v_nombre is not null then
      new.categoria := v_nombre;
    end if;
  elsif new.categoria_id is null or (
    tg_op = 'UPDATE'
    and new.categoria is distinct from old.categoria
    and new.categoria_id is not distinct from old.categoria_id
  ) then
    new.categoria_id := public.resolver_categoria_verso_id(new.categoria);
  end if;

  return new;
end;
$$;

drop trigger if exists trg_versos_sync_categoria on public.versos;

create trigger trg_versos_sync_categoria
before insert or update on public.versos
for each row execute function public.sync_versos_categoria();

commit;

-- Verificacion 1: debe devolver 0 filas sin categoria_id.
select id, categoria, codigo
from public.versos
where categoria_id is null
order by id;

-- Verificacion 2: conteo por categoria resuelta.
select
  c.id as categoria_id,
  c.nombre,
  c.slug,
  count(v.id) as total_versos
from public.categorias_verso c
left join public.versos v on v.categoria_id = c.id
group by c.id, c.nombre, c.slug
order by c.orden, c.id;


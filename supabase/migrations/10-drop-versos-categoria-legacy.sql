-- Etapa final de limpieza en public.versos: retirar la columna heredada categoria
-- y los objetos temporales de sincronizacion.
--
-- IMPORTANTE:
-- Ejecutar UNICAMENTE cuando hayas confirmado que panel-administrativo ya lee
-- y escribe versos.categoria_id en lugar de versos.categoria.

do $$
begin
  if exists (select 1 from public.versos where categoria_id is null) then
    raise exception 'Existen versos con categoria_id nulo; no se puede eliminar la columna categoria.';
  end if;
end;
$$;

begin;

drop trigger if exists trg_versos_sync_categoria on public.versos;
drop function if exists public.sync_versos_categoria();
drop function if exists public.resolver_categoria_verso_id(text);

alter table public.versos
  alter column categoria_id set not null;

alter table public.versos
  drop column if exists categoria;

commit;

-- Verificacion: estructura final de public.versos.
select column_name, data_type, is_nullable
from information_schema.columns
where table_schema = 'public'
  and table_name = 'versos'
order by ordinal_position;


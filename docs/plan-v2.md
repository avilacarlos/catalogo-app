# Plan de transición del catálogo V2

## Completado

1. **Base de datos:** tablas, relaciones, índices y categorías iniciales creados en Supabase; el evento demo se validó.
2. **Flujo del catálogo:** carga por `slug`, evento, categoría y versos; favoritos, selección y compartir funcionan.
3. **Panel administrativo:** crea y edita clientes y eventos en la misma base. El enlace del catálogo usa `catalogodeversos.netlify.app/?slug=...`.
4. **Saltos de línea:** datos normalizados y visualización confirmada en el panel y el catálogo.
5. **Categorías:** el diagnóstico de duplicados devolvió cero filas; no se requirió migración.

## Catálogo consolidado en la raíz

- `index.html` ahora es la entrada del catálogo V2.
- Vite compila solo esa entrada y las páginas antiguas fueron retiradas.
- El código fuente vive en `src/` y los recursos en `public/assets`.
- Las migraciones viven en `supabase/migrations`.
- La V2 usa `VITE_CATALOGO_SUPABASE_URL` y `VITE_CATALOGO_SUPABASE_ANON_KEY`.
- Netlify publica el `dist` generado y ya tiene definidas esas dos variables.
- Las rutas desconocidas vuelven a `/index.html`, permitiendo enlaces por slug en la raíz.

## Pendiente después del corte

1. Desplegar y probar enlaces reales `https://catalogodeversos.netlify.app/?slug={slug}`; validar favoritos, selección, compartir y móvil.
2. Revisar accesibilidad y diseño final.
3. Migrar `versos.categoria` a `categoria_id` cuando panel y catálogo estén listos.
4. Habilitar RLS con políticas que separen acceso público y administración.

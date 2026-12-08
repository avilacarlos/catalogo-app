# Guía para eliminar definitivamente V1 y consolidar V2 en la raíz

Esta guía describe los pasos necesarios para retirar todos los archivos obsoletos de la versión 1 (V1) y mover la versión 2 (V2) a la estructura estándar de Vite en la raíz del proyecto.

---

## 1. Verificaciones previas (antes de borrar)

Antes de eliminar V1 de forma definitiva, confirma que:

1. **Variables de entorno en Netlify:** el sitio `catalogodeversos.netlify.app` tiene configuradas `VITE_CATALOGO_SUPABASE_URL` y `VITE_CATALOGO_SUPABASE_ANON_KEY`.
2. **Panel administrativo:** los enlaces generados apuntan a la raíz (`https://catalogodeversos.netlify.app/?slug={slug}` o `/{slug}`), sin usar `/v2`, `/menu.html` ni `/catalogo.html`.
3. **Respaldo en Git (opcional pero recomendado):** crea una etiqueta o rama de respaldo antes de limpiar:
   ```powershell
   git tag respaldo-pre-limpieza-v1
   ```

---

## 2. Qué archivos de V1 y duplicados de `v2/` se deben eliminar

### A. Archivos de V1 en la raíz, `legacy/`, `src/` y `public/`
- `legacy/` completo (`legacy/index.html`)
- `menu.html`
- `catalogo.html`
- En `src/`:
  - `src/auth-guard.js`
  - `src/catalogo.js`
  - `src/login.js`
  - `src/main.js` (el antiguo que solo importa `./style.css`)
  - `src/style.css` (estilos antiguos de V1)
  - `src/catalogo-v2-entry.js` (puente temporal hacia `../v2/main.js`)
- En `public/` (todos los `.webp` antiguos de V1):
  - `public/aro1.webp`
  - `public/aro2.webp`
  - `public/claro.webp`
  - `public/flores.webp`
  - `public/fondo.webp`
  - `public/fondoa.webp`
  - `public/mancha.webp`
  - `public/nombre.webp`

### B. Duplicados dentro de `v2/`
- `v2/index.html` (sustituido por el `index.html` raíz)
- `v2/assets/` (copia duplicada de los 11 `.webp` de `v2/public/assets/`)
- `v2/_redirects` (duplicado de `v2/public/_redirects`)

---

## 3. Reubicación de V2 a la estructura estándar de Vite

### A. Código fuente (`v2/` → `src/`)
- Mover `v2/main.js` → `src/main.js`
- Mover `v2/style.css` → `src/style.css`

### B. Recursos estáticos y Netlify (`v2/public/` → `public/`)
- Mover `v2/public/assets/` → `public/assets/` (los 11 `.webp` de V2: `a01`, `a02`, `b01`, `b02`, `bautizo`, `boda`, `fondoa`, `logo`, `rip`, `separador`, `xv`)
- Mover `v2/public/_redirects` → `public/_redirects`

### C. SQL y documentación (conservar ordenados fuera de `v2/`)
No borres los scripts SQL ni la documentación; muévelos a carpetas dedicadas:
- **Scripts SQL** → `supabase/migrations/` (o `sql/`):
  - `v2/01-schema.sql`
  - `v2/02-test-data.sql`
  - `v2/03-rename-event-name-to-festejado.sql`
  - `v2/04-normalize-categories.sql`
  - `v2/05-rename-varios-to-esquelas.sql`
  - `v2/06-normalize-verse-linebreaks.sql`
- **Documentación** → `docs/`:
  - `v2/plan.md`
  - `v2/resumen de la aplicacion.txt`
  - `v2/estrategia de bases de datos`

Una vez movido todo y borrados los duplicados, elimina la carpeta `v2/` vacía.

---

## 4. Ajustes en archivos de configuración y código

1. **`index.html` (raíz):**
   - Cambiar el `<script type="module">` de `/src/catalogo-v2-entry.js` a `/src/main.js`.
   - Unificar `<meta name="theme-color" content="#FCF4F1">` para que coincida con el usado en `v2/index.html`.
2. **`vite.config.js`:**
   - Eliminar `publicDir: resolve(__dirname, 'v2/public')` para que Vite use `public/` por defecto.
   - El archivo puede simplificarse (si solo compila `index.html` raíz, Vite lo toma automáticamente incluso sin `rollupOptions.input`).
3. **`package.json`:**
   - Eliminar `"parallax-js": "^3.1.0"` de `dependencies` (solo lo usaban `src/login.js` y `legacy/index.html`). V2 solo requiere `@supabase/supabase-js`.
4. **`src/main.js` (opcional):**
   - En `getEventSlug()`, retirar el bloque `if (segments[0] === "v2")` cuando ya no se use la ruta temporal `/v2/`.
5. **`src/style.css` (opcional):**
   - Limpiar las reglas sin uso del antiguo panel de eventos en V2 (`.admin-v2-body`, `.events-shell`, `.event-form`, `.events-list`, `.event-card`, etc.), ya que esa administración vive en el proyecto del panel administrativo.
6. **`context.md` y `.env.local`:**
   - Actualizar `context.md` reflejando que V1 fue retirada y que el código vive en `src/` y `public/`.
   - En `.env.local` (y en Netlify), confirmar que solo queden `VITE_CATALOGO_SUPABASE_URL` y `VITE_CATALOGO_SUPABASE_ANON_KEY`, retirando `VITE_SUPABASE_URL` y `VITE_SUPABASE_KEY` si aún existen.

---

## 5. Verificación posterior a la limpieza

Ejecuta en la raíz del proyecto:

```powershell
npm install
npm run build
npm run preview
```

Comprueba manualmente:
- Que `dist/` contenga únicamente `index.html`, `_redirects`, y `assets/` con las imágenes `.webp` de V2 y el bundle compilado.
- Que `/?slug=<slug-demo>` y `/<slug-demo>` carguen correctamente sin errores 404 en consola ni imágenes rotas.
- Que las vistas **Inicio**, **Lista**, **Ver completo** (incluyendo botones *Anterior* / *Siguiente*), **Favoritos**, **Compartir** y **Confirmación** funcionen con normalidad.

---

## 6. Limpieza futura en Supabase (último paso, por separado)

Una vez validado el despliegue sin V1:
1. Migrar `versos.categoria` → `versos.categoria_id` (y actualizar `loadVerses()` en `src/main.js` para filtrar por `categoria_id`).
2. Habilitar **RLS** y políticas adecuadas separando acceso público y administración.
3. Evaluar el retiro de la tabla heredada `passwords` (usada únicamente por `src/login.js` de V1) si ningún otro servicio la utiliza.

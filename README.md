# AniTrack

Aplicación para explorar anime y manga, llevar el progreso personal, organizar listas y conectar bibliotecas con AniList y MyAnimeList. Usa Supabase para autenticación y persistencia. El rediseño propuesto está orientado al autor y su grupo de amigos.

## Documentación y trabajo con asistentes

- [AGENTS.md](AGENTS.md): pautas permanentes de desarrollo, UX/UI, datos y validación.
- [Estado y próximos pasos](docs/ESTADO.md): contexto para continuar entre chats.
- [Prompts reutilizables](docs/PROMPTS.md): inicio de tarea, rediseño, funciones, errores y revisión.
- [Guardado y sincronización](docs/guardado-local-y-sincronizacion.md): cola de cambios, activación y pruebas.
- [Copias de seguridad](docs/respaldo.md): copia diaria en Google Drive y cómo restaurarla.
- [Títulos alternativos](docs/titulos-alternativos.md): búsqueda por inglés y romaji, migración y actualización de registros anteriores.
- [Privacidad de listas compartidas](docs/listas-compartidas.md): permisos, modal, enlaces y vista previa.
- [Requisitos del rediseño](Requerimientos/AniTrack%20%C2%B7%20Requerimientos%20del%20redise%C3%B1o.md) y [guía visual](Requerimientos/AniTrack-rediseno/LEEME.md): destino del producto, todavía no equivalente al estado implementado.

Codex reconoce `AGENTS.md` como instrucciones de proyecto al iniciar una sesión en este repositorio. Los acuerdos deben quedar guardados aquí para acompañar al código; no dependen de recordar conversaciones. Para otros asistentes, pedí explícitamente que lean el archivo. [Documentación oficial](https://learn.chatgpt.com/docs/agent-configuration/agents-md).

## Stack y estructura

Versiones declaradas al 2026-11-01: Next.js **16.4.3** con App Router, React **19.2.3**, TypeScript **5**, Tailwind CSS **4**, ESLint **9** y Supabase con `@supabase/ssr`. Ver `package.json` y `pnpm-lock.yaml` para el estado vigente.

| Directorio | Responsabilidad |
| --- | --- |
| `src/app` | Páginas, layouts, estados de carga y Route Handlers |
| `src/components` | Componentes por función y elementos UI compartidos |
| `src/services` | Catálogo, datos de usuario, proveedores y sincronización |
| `src/lib/actions` | Server Actions de autenticación y mutaciones |
| `src/lib/supabase` | Clientes de navegador, servidor, administrador y sesión |
| `src/lib`, `src/hooks`, `src/interfaces`, `src/types` | Utilidades, hooks y contratos |
| `src/proxy.ts` | Entrada del proxy que delega la actualización de sesión |
| `supabase/migrations` | Migraciones disponibles en este checkout |
| `scripts`, `tests` | Herramientas y pruebas disponibles |
| `Requerimientos` | Requisitos, HTML, capturas y CSS del rediseño |

Los catálogos seleccionan AniList o MyAnimeList mediante los servicios existentes. `src/services/catalog-provider.ts` lee la preferencia de proveedor. Las integraciones adaptan los datos al modelo de la app; no intercambiar IDs de proveedores.

Las escrituras de biblioteca/progreso se guardan en Supabase y los cambios pendientes se envían mediante el flujo de sincronización. Para modificarlo, consultar su documentación y la migración asociada.

## Rutas principales actuales

| Ruta | Uso |
| --- | --- |
| `/` | Inicio |
| `/anime`, `/manga` | Catálogos |
| `/anime/[slug]`, `/manga/[slug]` | Fichas |
| `/anime/[slug]/characters`, `/characters`, `/characters/[slug]` | Personajes |
| `/anime/schedule` | Calendario |
| `/lists` | Biblioteca completa, progreso y colecciones; `/favorites` redirige conservando filtros |
| `/l/[shareSlug]` | Vista de lectura de una colección compartida y vista previa para redes |
| `/profile`, `/profile/highlights` | Perfil y destacados |
| `/settings`, `/settings/appearance` | Apariencia, con tres temas y modo automático. `/settings` redirige a Apariencia |
| `/settings/preferences` | Hora del calendario y fuente de búsqueda de anime, manga y personajes |
| `/settings/profile`, `/settings/privacy` | Foto, portada y perfil social. Visibilidad de la biblioteca y los destacados y contenido +18 en búsquedas |
| `/settings/connections`, `/settings/adult-content` | Cuentas de AniList y MyAnimeList y visibilidad de la sección Hentai |
| `/friends`, `/users/[username]`, `/users/[username]/favorites` | Funciones sociales |
| `/login`, `/register`, `/auth/callback` | Autenticación |
| `/forgot-password`, `/auth/recovery`, `/reset-password` | Solicitud y confirmación de recuperación de contraseña |
| `/hentai` | Colección privada accesible desde Mis listas con la sección +18 habilitada. Incluye etiquetas, filtros, notas, enlaces y edición |
| `/api/anilist/*`, `/api/mal/*`, `/api/library/sync*` | Conexiones y sincronización |

Las rutas nuevas de los requisitos se incorporarán por fases. No sustituir enlaces actuales por rutas propuestas que todavía no existen.

Para habilitar los correos de recuperación, configurá el SMTP de Supabase Auth y agregá el callback exacto `https://<dominio-de-la-app>/auth/recovery` en **Authentication → URL Configuration → Redirect URLs**. Para desarrollo, agregá `http://localhost:3000/auth/recovery`. La plantilla **Reset Password** usa `{{ .ConfirmationURL }}` y el enlace se abre en el mismo navegador y origen desde el que se solicitó. [Correo de Auth](https://supabase.com/docs/guides/auth/auth-smtp) · [Recuperación de contraseña](https://supabase.com/docs/guides/auth/passwords).

## Desarrollo local

Usar Node.js compatible con Next.js 16 (mínimo 20.9) y pnpm. No está fijada una versión de pnpm mediante `packageManager`; conservar el formato del lockfile existente.

```powershell
pnpm install --frozen-lockfile
# Solo si todavía no existe .env.local:
if (-not (Test-Path -LiteralPath .env.local)) {
    Copy-Item -LiteralPath .env.example -Destination .env.local
}
# Completar .env.local antes de iniciar:
pnpm dev
```

La URL de Supabase incluida en el ejemplo debe reemplazarse por la del entorno elegido. El ejemplo enumera variables públicas de Supabase, clave de servicio para operaciones de servidor, clientes OAuth y claves de cifrado de MAL/AniList. Nunca versionar credenciales reales. Las URI de retorno deben coincidir con la configuración de cada proveedor.

Las banderas `FAVORITES_RPC_ENABLED`, `LISTS_RPC_ENABLED` y `LIBRARY_FILTERS_RPC_ENABLED` solo se activan si existen sus funciones de base de datos. El repositorio no incluye un procedimiento completo para reconstruir todo el esquema Supabase desde cero; no asumir que instalar dependencias o aplicar una sola migración basta.

Abrir `http://localhost:3000` si el servidor usa el puerto predeterminado. `pnpm dev` ejecuta `scripts/dev.mjs`, que genera el subconjunto de iconos antes de iniciar Next.js.

### Imágenes en Vercel

`next.config.ts` configura `images.unoptimized: true` para que `next/image` cargue los archivos originales sin consumir la cuota de Image Optimization de Vercel. Se conservan los componentes y la carga diferida configurada, pero no se generan versiones de menor tamaño o en otro formato: el peso depende del archivo de origen. Los cambios de esta configuración requieren un nuevo despliegue para aplicarse en producción.

## Comandos y verificación

| Comando | Propósito |
| --- | --- |
| `pnpm dev` | Desarrollo |
| `pnpm build` | Generación de iconos y build de producción |
| `pnpm start` | Servidor de producción después del build |
| `pnpm lint` | ESLint del repositorio |
| `pnpm exec eslint <archivos>` | Lint enfocado en archivos de código modificados |
| `pnpm exec tsc --noEmit` | Comprobación de tipos |
| `pnpm icons:generate` | Regenerar subconjunto de Material Symbols |
| `node --test tests/pending-library-sync.test.mjs` | Pruebas de sincronización pendiente |
| `node --test tests/home-airing.test.mjs` | Validación y zonas horarias de emisiones de Inicio (Node.js 24) |
| `node --test tests/calendar-next.test.mjs` | Próxima emisión desde ahora, modos público/personal y fallos (Node.js 24) |
| `node --test tests/personal-next-airings.test.mjs` | Emisiones de la biblioteca con una unidad de cuota de AniList por página, bibliotecas grandes y fallos (Node.js 24) |
| `node --test tests/provider-request.test.mjs` | Lecturas simultáneas compartidas, 429 y reintentos de proveedores |
| `node --test tests/catalog-filter-navigation.test.mjs` | Parámetros y compatibilidad de filtros del catálogo (Node.js 24) |
| `node --test tests/mal-manga-search.test.mjs` | Búsqueda explícita de manga en MAL, sugerencias y filtro del ranking |
| `node --test tests/adult-search-preference.test.mjs` | Preferencia +18, sesión, errores de guardado y consultas de ambos proveedores |
| `node --test tests/hentai-editor.test.mjs` | Origen, filtros, paginación, validación, permisos y conflictos de edición de Hentai |
| `node --test tests/hentai-editor-migration.test.mjs` | Migraciones del editor y anime de origen de Hentai, aislamiento con PGlite externo |
| `node --test tests/library-export.test.mjs tests/export-workbook.test.mjs tests/export-images.test.mjs` | Exportación completa y privada, columnas, XLSX real con temas e imágenes, fallos y cancelación |
| `node --test tests/theme.test.mjs` | Compatibilidad de temas anteriores, validación y resolución del modo automático |
| `node --test tests/home-greeting.test.mjs` | Nombre y fecha local del saludo de Inicio (Node.js 24) |
| `node --test tests/library-editor.test.mjs` | Validación, conflictos de edición, eliminación idempotente y filtros de listas (Node.js 24) |
| `node --test tests/library-editor-form.test.mjs` | Cambios rápidos de episodio, guardado serializado y borradores ante errores (hooks y red simulados) |
| `node --test tests/list-hero.test.mjs` | Resumen de progreso y candidatos de la ruleta de listas (Node.js 24) |
| `node --test tests/home-watching.test.mjs` | Selección y episodios restantes en Inicio (Node.js 24) |
| `node --test tests/pending-library-migration.test.mjs` | Prueba de migración con PGlite externo |
| `node --test tests/list-visibility-migration.test.mjs` | Privacidad, enlaces, seguimiento y copias de listas con PGlite externo |
| `node --test tests/password-recovery.test.mjs` | Solicitud, callback y permisos de recuperación de contraseña |
| `node --test tests/profile-images.test.mjs` | Optimización de imágenes y protección de Storage con PGlite externo |
| `node --test tests/media-titles.test.mjs tests/media-titles-backfill.test.mjs` | Títulos alternativos, búsqueda local, guardado, importaciones y script de mantenimiento |
| `node --test tests/media-titles-migration.test.mjs` | Migración aditiva y conservación de RLS con PGlite externo |
| `node --test tests/respaldo.test.mjs` | Copias, retención y reconstrucción completa de la base con PGlite externo |

La prueba de migración requiere `PGLITE_MODULE` apuntando a una instalación externa de `@electric-sql/pglite`; sin esa variable se omite. Ver la [guía de sincronización](docs/guardado-local-y-sincronizacion.md).

Al revisar este checkout, los scripts `test:anilist-sync`, `test:provider-sync`, `test:oauth-return`, `test:audit` y `test:sync` referencian archivos que no están presentes. No usarlos como evidencia de una suite completa hasta recuperar o actualizar esas pruebas. No se cambiaron los scripts en esta entrega documental.

Next.js 16 no ejecuta lint durante `next build`: son verificaciones separadas. Para cambios de interfaz, sumar comprobación en navegador de responsive, temas, teclado y estados. Para documentación solamente, validar enlaces, rutas y consistencia. [Guía oficial de Next.js 16](https://nextjs.org/docs/app/guides/upgrading/version-16).

## Exportación personalizada a Excel

En Mis listas → Toda la biblioteca y en Hentai, «Exportar a Excel» abre un modal para elegir columnas, ordenarlas arrastrando o con flechas y seleccionar el color del encabezado entre Aurora nocturna, Aurora clara y Estreno. La vista previa usa tres títulos de ejemplo. El archivo incluye toda la colección correspondiente, sin limitarse a la página ni a los filtros visibles. Quitar columnas no modifica los datos guardados.

El `.xlsx` conserva notas personales, progreso y colecciones propias; el puntaje de biblioteca corresponde al catálogo. Hentai ofrece sus campos existentes y no inventa puntaje ni estado. Las fechas se exportan en UTC como fechas de Excel. Se pueden incluir portadas; se descargan desde el navegador, se convierten a miniaturas JPEG y quedan dentro del archivo. Si una imagen falla o su servidor no permite leerla, se conserva su URL y se informa al terminar. Se puede cancelar la preparación.

Se usa ExcelJS, cargado al descargar, para estilos e imágenes. El endpoint privado `GET /api/library/export?source=library|hentai` verifica sesión y consulta solo Supabase, con lecturas paginadas y respuestas sin caché. No consulta AniList/MAL ni escribe en la biblioteca. No requiere migraciones nuevas. La descarga es una copia de los campos elegidos; esta función no incorpora un importador de respaldos.

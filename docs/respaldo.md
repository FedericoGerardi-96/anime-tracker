# Copias de seguridad

Una tarea programada de Windows guarda una copia por día en `G:\Mi unidad\Anime\Copias de AniTrack`, y Google Drive para ordenadores la sube. AniTrack no entra en la cuenta de Google. La copia sale de esta PC, porque la app corre en Vercel y no puede escribir en esa carpeta.

## Qué guarda

Cada archivo `.json.gz` tiene todas las tablas de todas las cuentas, las imágenes de perfil y, con la migración aplicada, el esquema para reconstruir la base. Una tabla nueva entra sola.

No incluye contraseñas, los accesos a AniList y MyAnimeList ni los trabajos de sincronización. Sí incluye correos, notas y la colección Hentai **sin cifrar**: no compartas la carpeta.

Se conservan los últimos 14 días con copia y la primera de cada mes.

## Puesta en marcha

1. Ejecutar `supabase/migrations/202612270001_backup_schema.sql` en el SQL Editor de Supabase. Agrega una función que solo lee la estructura. Ya está aplicada en el proyecto actual (26 de diciembre de 2026).
2. `node scripts/respaldo.mjs esquema` escribe `supabase/esquema.sql`. Repetirlo después de cada migración.
3. En una PC nueva: `powershell -ExecutionPolicy Bypass -File scripts\programar-respaldo.ps1`, con `-Carpeta` si Drive usa otra ruta.

La tarea revisa cada hora mientras la sesión de Windows está abierta y copia solo si falta la de hoy. Usa `.env` de este repositorio, así que necesita el disco E: conectado. Si falla y la última copia tiene más de tres días, aparece un aviso de Windows. Si falta el disco E:, la tarea no puede ni avisar.

## Restaurar

Primero, siempre, la vista previa. No escribe nada:

```powershell
node scripts/respaldo.mjs restaurar "G:\Mi unidad\Anime\Copias de AniTrack\<archivo>"
```

- **Se borró algo:** agregar `--aplicar`. Vuelve lo que falta y conserva lo que cambió después.
- **Se dañaron datos:** agregar `--aplicar --pisar`. Además vuelve al valor de la copia todo lo que cambió, en todas las cuentas.
- **Se perdió el proyecto de Supabase:** crear uno nuevo; sacar el esquema con `node scripts/respaldo.mjs esquema "<archivo>"` y ejecutarlo en su SQL Editor; poner la URL y las claves nuevas en `.env` y en Vercel; configurar Google y el correo en Auth; restaurar con `--aplicar`. Después se entra con Google o con «Olvidé mi contraseña» y se vuelven a conectar AniList y MyAnimeList.

Restaurar nunca borra. Antes de escribir sobre una base en uso guarda una copia de cómo está. Los cambios pendientes de envío solo se restauran en una base vacía, para no pisar en AniList o MAL un avance más nuevo. En una base nueva, los enlaces de listas compartidas cambian.

## Pruebas

`node --test tests/respaldo.test.mjs`. Las de reconstrucción requieren `PGLITE_MODULE`; ver el [README](../README.md).

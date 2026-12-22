# front-pileteria-supervisores-web

Panel web de los supervisores de piletería: revisión de reportes, alertas y tendencias

**Estado: migrado desde el monorepo `gustagua`** — repo creado según la nomenclatura de [ADR-001](https://github.com/Gustagua/docs-organizacion/blob/main/docs/decisiones/ADR-001-multi-repo-capa-usuario-plataforma.md); el código y su historial vienen del monorepo original.

## Contexto

Parte del sistema [Gustagua](https://github.com/Gustagua). La arquitectura, los flujos y las decisiones viven en la [documentación de la organización](https://github.com/Gustagua/docs-organizacion).

- Antes: `apps/pileteria/gpg-web` (GPG Web; la doc de producto lo llama VPG Web). Doc de la app: [`docs/app.md`](./docs/app.md).
- Stack: Flutter Web (Cloudflare Pages), Supabase vía [`lib-core`](https://github.com/Gustagua/lib-core) y [`lib-ui`](https://github.com/Gustagua/lib-ui).

## El panel muestra y revisa; no decide permisos

Esta app habla **directo con Supabase** a través de [`lib-core`](https://github.com/Gustagua/lib-core) mientras no exista su BFF ([ADR-002](https://github.com/Gustagua/docs-organizacion/blob/main/docs/decisiones/ADR-002-bff-por-aplicacion-diferido.md)). La autoridad de permisos es la **RLS del backend**, nunca la app: ocultar un botón no es una regla de acceso. En el cliente solo van la URL y la clave `anon`/publishable, inyectadas con `--dart-define`; **nunca una `service_role`** ni ningún secreto.

## Desarrollo (Docker)

Todo corre en Docker; no hace falta Flutter en el host.

```sh
docker compose -f compose.dev.yml build                                  # solo si cambia dockerfile.dev
docker compose -p mi-agente -f compose.dev.yml run --rm flutter ./bin/check.sh   # pub get + analyze + tests
docker compose -p mi-agente -f compose.dev.yml run --rm flutter flutter test
```

- Flutter **3.35.7** fijado en `.flutter-version` (fuente única; `bin/check-flutter-version.sh` verifica que coincida en `dockerfile.dev`, el CI, `pubspec.yaml` y el deploy), con la imagen de `dockerfile.dev` (imagen `front-pileteria-supervisores-web-dev:latest`, una por repo; `-p` propio aísla contenedores y salidas de build).
- Las cachés de descarga (pub, Gradle) están en volúmenes con nombre; `build/` va en un volumen aislado por proyecto.
- `lib-core` y `lib-ui` se bajan por git (tag), así que hace falta red en `pub get`.
- Skills de dominio en `.claude/skills/` (procedencia en `.claude/skills/PROCEDENCIA.md`).

### Libs compartidas: de dónde se resuelven

`gustagua_core` y `gustagua_ui` se declaran en `pubspec.yaml` con `url: https://github.com/Gustagua/lib-*.git` y `ref: vX.Y.Z`. La URL **se queda en GitHub** a propósito: es la única que ven todos los consumidores (Docker local, CI de Forgejo, Actions de deploy y Codemagic); la forja corre en `localhost` y esos pipelines no la alcanzan.

GitHub es de solo lectura: **nadie empuja a mano** (ni personas ni agentes). Según el punto 2 de [ADR-004](https://github.com/Gustagua/docs-organizacion/blob/main/docs/decisiones/ADR-004-deploys-en-github-y-espejo-autenticado.md), los tags `v*` de `lib-core` y `lib-ui`, igual que los tags de deploy (`deploy@*`, `deploy/mobile/*`), **se envían a GitHub en el momento** de crearlos en Forgejo, sin esperar al espejo semanal: así GitHub Actions y Codemagic los resuelven enseguida. El resto (`develop` y las ramas de trabajo) sigue con el espejo semanal Forgejo -> GitHub. **Ese envío inmediato todavía está apagado** (lo arma infra): mientras siga así, los tags de las libs llegan recién con el espejo y el paso manual de enviar el tag sigue haciendo falta. Por eso el orden para subir una lib es:

1. Mergear el cambio en la lib (en la forja) y crear el tag `vX.Y.Z` (`lib-core` primero, después `lib-ui`).
2. **Esperar a que el tag esté en GitHub**: se comprueba con `git ls-remote --tags https://github.com/Gustagua/lib-core.git vX.Y.Z`. Con el envío inmediato encendido, el tag aparece solo en GitHub; mientras siga apagado, se le pide a infra que lo envíe (o que corra el espejo) antes de seguir.
3. Recién entonces subir el `ref` en `pubspec.yaml`, correr `flutter pub get` en Docker (actualiza `pubspec.lock`: `resolved-ref` es el SHA del tag) y commitear ambos archivos. Con un `ref` que todavía no está en GitHub, `pub get` falla en Docker, CI y deploy.

Si algún día la URL pasa a la forja, es una decisión de Cristian (deploys y espejo) y un cambio coordinado en todas las apps.

### Reporte de errores (Sentry)

La web reporta sus errores a **Sentry**, el mismo centro de información que el mobile (Decisión de Cristian, 18/12/2026, #5). `lib/core/error_reporting.dart` inicializa `sentry_flutter` en `main()` y engancha `VpgLogger`: cada `error`, `queryError` y `mutationError` se reenvía (también en release); los errores no capturados de Flutter y de la zona los toma el SDK.

- **Configuración por `--dart-define`** (nada de esto va en el repo):
  - `SENTRY_DSN`: DSN del proyecto; en el deploy sale del secreto `SENTRY_DSN` de GitHub Actions. **Sin DSN la app corre normal y no reporta.**
  - `SENTRY_ENVIRONMENT`: `develop`, `staging` o `production` (el deploy fija `production`; si falta se usa el entorno de `EnvironmentConfig`).
  - `SENTRY_RELEASE`: opcional; por defecto el SDK arma la release con el nombre y la versión de la app.
- **Datos personales**: el evento lleva solo el **ID de la cuenta** del usuario (se actualiza al iniciar y cerrar sesión). Nunca correo, nombre, IP ni ubicación: `sendDefaultPii` está apagado, no se adjuntan capturas de pantalla y `beforeSend` descarta del usuario todo menos el ID.
- **Probarlo**: compilar con un DSN de prueba (`flutter run -d chrome --dart-define=SENTRY_DSN=<dsn de prueba>`), provocar un error de carga y ver el evento en el panel de Sentry con la versión de la app y el ID del usuario.
- **Source maps**: el deploy compila con `--source-maps`, los sube a Sentry (`@sentry/cli`, release `gpg_web@<versión del tag>`) y **borra los `.map` antes de publicar**: no se sirven con la web. Secretos de Actions: `SENTRY_AUTH_TOKEN` (token propio solo para versiones y source maps), `SENTRY_ORG` y `SENTRY_PROJECT`; sin ellos se salta la subida y el deploy sigue.
- Cuenta y proyecto de Sentry (una organización y un proyecto por app, cada uno con su DSN): los crea Cristian o un agente con Chrome con su OK; el DSN va como secreto `SENTRY_DSN`.

### Miniaturas y portadas livianas (Cloudflare Image Transformations)

Las tiras de miniaturas del detalle de reporte y las portadas de hotel y piscina piden una versión chica de la foto (`https://<host>/cdn-cgi/image/width=<ancho>,quality=80,fit=scale-down/<ruta>`, `lib/data/services/photo_thumbnail_url.dart`). La foto grande del detalle y el visor con zoom **siguen cargando el original a calidad plena** (se necesita el detalle para inspeccionar el agua). El almacenamiento no cambia: el original sigue en R2.

- **Apagado por defecto.** Primero hay que habilitar *Image Transformations* en la zona de Cloudflare que sirve las fotos (lo hace Cristian o infra; no se hace desde el repo). Después se enciende con la variable de Actions `PHOTO_TRANSFORMATIONS=true` (`vars`, no secreto; `deploy-web.yml` la pasa como `--dart-define`).
- `PHOTO_TRANSFORM_HOSTS` (opcional, lista separada por comas): hosts cuyas fotos se transforman; por defecto los dominios de ADR-009 (`media.gustagua.com`, `cdn.gustagua.com`, `dev-cdn.gustagua.com`). Las fotos de otro host se piden tal cual.
- Si una miniatura no carga (por ejemplo, la zona no tiene las Transformations), la app cae al original con el mismo link, sin pedir otro.
- **Costo**: Cloudflare cuenta una transformación por imagen única y conjunto de parámetros por mes. Gratis hasta 5.000; después USD 0,50 por 1.000 (`format` y `quality` no suman). El ancho se redondea a 160, 320, 640 o 960 px, así que cada foto genera pocas transformaciones (la tira usa 1 escalón; la portada, 1 o 2). Ejemplo: 3.000 fotos distintas vistas en un mes, con 2 escalones cada una, son 6.000 únicas, o sea 1.000 pagas = USD 0,50. Ver `docs/miniaturas-fotos.md`.

### Deuda conocida de tests

Hoy solo existe `test/integration/*` (requiere Supabase) y está fuera de `bin/check.sh`; el check corre `pub get`, `flutter analyze` (cualquier aviso, también los `info`, corta el check) y los tests unitarios de `test/`.

## Licencia

Uso propio — todos los derechos reservados. Ver [LICENSE](./LICENSE).

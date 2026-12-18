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

GitHub es de solo lectura: **nadie empuja a mano** (ni personas ni agentes) y los tags de las libs `vX.Y.Z` llegan con el **espejo semanal** Forgejo -> GitHub. El envío inmediato de [ADR-004](https://github.com/Gustagua/docs-organizacion/blob/main/docs/decisiones/ADR-004-deploys-en-github-y-espejo-autenticado.md) vale solo para los tags de deploy (`deploy@*`, `deploy/mobile/*`), no para los de las libs. Por eso el orden para subir una lib es:

1. Mergear el cambio en la lib (en la forja) y crear el tag `vX.Y.Z` (`lib-core` primero, después `lib-ui`).
2. **Esperar a que el tag esté en GitHub**: se comprueba con `git ls-remote --tags https://github.com/Gustagua/lib-core.git vX.Y.Z`. Si no puede esperar al espejo semanal, se le pide a infra que corra el espejo antes de seguir; hoy no hay un envío automático de tags de lib.
3. Recién entonces subir el `ref` en `pubspec.yaml`, correr `flutter pub get` en Docker (actualiza `pubspec.lock`: `resolved-ref` es el SHA del tag) y commitear ambos archivos. Con un `ref` que todavía no está en GitHub, `pub get` falla en Docker, CI y deploy.

Si algún día la URL pasa a la forja, es una decisión de Cristian (deploys y espejo) y un cambio coordinado en todas las apps.

### Deuda conocida de tests

Hoy solo existe `test/integration/*` (requiere Supabase) y está fuera de `bin/check.sh`; el check se reduce a `pub get` + `flutter analyze`. Faltan tests unitarios.

## Licencia

Uso propio — todos los derechos reservados. Ver [LICENSE](./LICENSE).

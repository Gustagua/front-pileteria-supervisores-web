#!/usr/bin/env bash
# Check del repo, DENTRO del contenedor: dependencias + análisis + tests unitarios.
#   docker compose -f compose.dev.yml run --rm flutter ./bin/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

./bin/check-flutter-version.sh

flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings

# test/integration/* necesita un Supabase real o local levantado (falla en setUpAll): fuera del check.
# Hoy no hay otros tests: cuando se agreguen, este bloque los corre.
mapfile -t TESTS < <(find test -name '*_test.dart' -not -path 'test/integration/*' 2>/dev/null | sort)
if [ "${#TESTS[@]}" -gt 0 ]; then
  flutter test "${TESTS[@]}"
else
  echo "check: sin tests unitarios todavía (solo test/integration, que requiere Supabase)"
fi

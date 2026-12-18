#!/usr/bin/env bash
# Verifica que la versión de Flutter sea la misma en todos los entornos.
# Fuente única: .flutter-version. Debe coincidir con: la imagen de dockerfile.dev, la imagen de
# .forgejo/workflows/ci.yml, environment.flutter de pubspec.yaml y el Flutter instalado (si hay uno en el PATH).
set -euo pipefail
cd "$(dirname "$0")/.."

V="$(tr -d '[:space:]' < .flutter-version)"
fallo=0
chequear() { # <descripción> <valor encontrado>
  if [ "$2" != "$V" ]; then
    echo "check-flutter-version: $1 usa '$2' y .flutter-version dice '$V'" >&2
    fallo=1
  fi
}

chequear "dockerfile.dev (FROM)" "$(sed -n 's#^FROM ghcr.io/cirruslabs/flutter:\(.*\)$#\1#p' dockerfile.dev)"
chequear ".forgejo/workflows/ci.yml (image)" "$(sed -n 's#^ *image: ghcr.io/cirruslabs/flutter:\(.*\)$#\1#p' .forgejo/workflows/ci.yml)"
chequear "pubspec.yaml (environment.flutter)" "$(sed -n 's#^  flutter: ">=\([0-9.]*\) <.*$#\1#p' pubspec.yaml)"
if grep -n 'flutter-version: *[0-9]' .github/workflows/*.yml >&2; then
  echo "check-flutter-version: un workflow fija la versión a mano; debe leer .flutter-version" >&2
  fallo=1
fi
if command -v flutter >/dev/null 2>&1; then
  chequear "flutter instalado" "$(flutter --version --machine | sed -n 's/.*"frameworkVersion": *"\([^"]*\)".*/\1/p')"
fi

[ "$fallo" -eq 0 ] && echo "check-flutter-version: Flutter $V en todos los entornos"
exit "$fallo"

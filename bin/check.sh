#!/usr/bin/env bash
# Check del repo, DENTRO del contenedor: dependencias + análisis + tests unitarios.
#   docker compose -f compose.dev.yml run --rm flutter ./bin/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

./bin/check-flutter-version.sh

flutter pub get
flutter analyze

# test/integration/* necesita un Supabase real o local levantado (falla en setUpAll): fuera del check.
# Hoy no hay otros tests: cuando se agreguen, este bloque los corre.
mapfile -t TESTS < <(find test -name '*_test.dart' -not -path 'test/integration/*' 2>/dev/null | sort)
if [ "${#TESTS[@]}" -gt 0 ]; then
  flutter test "${TESTS[@]}"
else
  echo "check: sin tests unitarios todavía (solo test/integration, que requiere Supabase)"
fi

# El día de atraso, las horas y los cortes por día son los de Argentina, no los del navegador: estos tests corren también
# con la máquina en otra zona (la corrida de arriba es en la del contenedor, UTC). Son zonas POSIX, no piden tzdata;
# la tercera cambia la hora.
for zone in '<+14>-14' '<-11>11' 'CET-1CEST,M3.5.0,M10.5.0/3'; do
  echo "check: tests de hora de Argentina con TZ=$zone"
  TZ="$zone" flutter test \
    test/domain/entities/tarea_programada_test.dart \
    test/presentation/features/reports/viewmodels/report_tasks_analysis_test.dart \
    test/presentation/features/reports/qa/report_tareas_schedule_qa_test.dart \
    test/presentation/features/tasks/atraso_hora_argentina_test.dart \
    test/core/argentina_time_test.dart \
    test/presentation/features/reports/hora_reportes_argentina_test.dart \
    test/data/datasources/cortes_de_dia_argentina_test.dart \
    test/presentation/features/ingresos/hora_ingresos_argentina_test.dart
done

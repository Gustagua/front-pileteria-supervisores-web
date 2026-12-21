# Baseline del análisis estático

El check (`bin/check.sh`) corre `flutter analyze --no-fatal-infos` con las reglas de `analysis_options.yaml`.

## Qué corta el check

- Cualquier `warning` o `error` del analizador.
- Las reglas `avoid_print`, `unawaited_futures`, `prefer_const_constructors`, `always_declare_return_types` y `use_build_context_synchronously`, que `analysis_options.yaml` sube a `warning` (por defecto un lint es `info` y no cortaría).

Un incumplimiento nuevo de cualquiera de esas reglas falla el check. Los `// ignore_for_file: use_build_context_synchronously` que había en 15 archivos se sacaron: los 12 casos reales se arreglaron capturando `Navigator`/`ScaffoldMessenger` antes del `await`.

## Baseline que queda (no fatal)

26 avisos `deprecated_member_use` con severidad `info`, todos anteriores a este cambio:

| Aviso | Sitios | Archivos |
|---|---|---|
| `value` -> `initialValue` en `DropdownButtonFormField` | 16 | secciones y editores de admin, `reports/widgets/reports_filters_panel.dart` |
| `Radio.groupValue`/`onChanged` -> `RadioGroup` | 6 | `reports/widgets/reports_filters_panel.dart` |
| `Matrix4.scale` -> `scaleByDouble` | 3 | `report_content_widget.dart` |
| `dart:html` -> `package:web` | 1 | `excel_export_service.dart` |

No se migraron acá porque cambian el comportamiento de los formularios (`initialValue` no sigue al estado del padre) o la descarga de Excel, y piden prueba en el navegador. Issue de cierre: front-pileteria-supervisores-web#24. Al cerrarlo se borra este archivo y se saca `--no-fatal-infos` de `bin/check.sh`.

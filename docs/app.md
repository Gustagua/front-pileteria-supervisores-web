# VPG Web - Visor Piletería

Dashboard web para supervisores de piletería.

## Overview

| Aspecto | Detalle |
|---------|---------|
| Plataforma | Flutter Web |
| Usuarios | Supervisores piletería |
| Modo | Online (siempre conectado) |
| Ubicación | `apps/pileteria/vpg-web/` |

## Características Clave

- 📊 Dashboard de estado de piscinas
- 📋 Revisión y aprobación de reportes
- 🔔 Alertas de valores fuera de rango
- 📈 Históricos y tendencias
- 🗺️ Vista de mapa de ubicaciones

---

## Funcionalidades Principales

### Dashboard
- Vista general de todas las piscinas
- Indicadores de estado (normal, atención, crítico)
- Filtros por hotel, zona, estado

### Reportes
- Lista de reportes pendientes de revisión
- Detalle de mediciones
- Aprobar/rechazar con comentarios

### Alertas
- Valores químicos fuera de rango
- Piscinas sin reporte reciente
- Dispositivos IoT desconectados

### Históricos
- Gráficas de evolución de parámetros
- Comparativas entre periodos
- Exportación de datos

---

## Arquitectura

```
lib/
├── core/
├── domain/
│   ├── entities/
│   └── repositories/
├── application/
│   └── usecases/
├── data/
│   ├── datasources/     # Solo remote (Supabase)
│   └── repositories/
└── presentation/
    └── features/
        ├── dashboard/
        ├── reports/
        ├── alerts/
        └── analytics/
```

### Diferencias con GPG

| Aspecto | GPG Mobile | VPG Web |
|---------|------------|---------|
| Storage local | Hive (offline) | Ninguno |
| Cola de upload | Sí | No necesita |
| Realtime | Solo invalidación | Actualizaciones en vivo |
| Catálogos | Cache local | Fetch on demand |

### Capa de estado de Administración

Las secciones de `lib/presentation/features/admin/` no hablan con Supabase: leen y llaman a un
**ViewModel** (`ChangeNotifier`, Provider) de `admin/viewmodels/`, y este usa `AdminDatasource`
(`lib/data/datasources/`), el único lugar con `.from(...)` y `.rpc(...)`.

- `AdminListViewModel<T>` es la base de las secciones de listado: ítems, carga, búsqueda y orden.
  Cada sección define `fetch()`, `matches()` y `compareBy()`.
- `AdminSectionHost` crea el ViewModel, lo carga al abrir, lo entrega por Provider y avisa con un
  SnackBar cuando una carga falla.
- El datasource por defecto sale de `ServiceLocator.instance.adminDatasource`. Los tests inyectan el
  ViewModel (`XSection(viewModel:)`) o el datasource (`AdminDatasource(client:)` con un
  `SupabaseClient` de HTTP mockeado, ver `test/data/`).
- Ningún archivo de `admin/` pasa de 600 líneas: los diálogos y pestañas grandes viven en su propia
  carpeta (`sections/<sección>/`).

---

## Realtime

VPG usa Realtime de Supabase para **actualizaciones en vivo**:

```dart
void setupRealtimeListeners() {
  // Nuevos reportes
  supabase.channel('new_reports')
    .onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'pileteria',
      table: 'reportes',
      callback: (payload) {
        reportsNotifier.addReport(Report.fromJson(payload.newRecord));
      },
    )
    .subscribe();

  // Alertas
  supabase.channel('alerts')
    .onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'pileteria',
      table: 'alertas',
      callback: (payload) {
        alertsNotifier.addAlert(Alert.fromJson(payload.newRecord));
        _showNotification(payload.newRecord);
      },
    )
    .subscribe();
}
```

---

## Responsive Layout

VPG debe funcionar en diferentes tamaños de pantalla:

```dart
class DashboardView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth > 1200) {
          return _DesktopLayout();
        } else if (constraints.maxWidth > 800) {
          return _TabletLayout();
        } else {
          return _MobileLayout();
        }
      },
    );
  }
}
```

### Acceso por rol (decisiones de Cristian, 21/12/2026)

Es una comodidad de la pantalla: el permiso real lo dan la RLS y las funciones del servidor.

- **Web por rol**: solo entran `admin` y `supervisor_pileteria` (`presentation/features/shell/shell_access.dart`).
  Quien no tenga esos roles ve «Esta web es para supervisores. Para cargar reportes usá la app de pileteros.» y
  ninguna sección. Si no se pueden verificar los roles (falla la consulta) no se asume ninguno: se avisa y se
  ofrece reintentar o cerrar sesión.
- **Admin** de Administración: las 9 secciones. **Supervisor**: solo Trabajadores y Presets.
  - Trabajadores del supervisor: edita nombre, teléfono y estado de los pileteros de sus clientes (el apellido
    se ve pero no se edita; no se edita a sí mismo). Sin alta, roles ni clientes: eso es solo del admin.
  - Presets: son comunes y los edita cualquier supervisor, sin filtrar por cuenta. «Aplicar a piletas» queda
    solo para el admin (cambia las tareas de las piscinas, que solo el admin escribe).
- **Revisar con fotos pendientes**: un reporte con fotos que no llegaron no se puede marcar revisado. En el
  detalle queda «Esperando fotos» con «Volver a consultar». En la revisión en serie
  (`review/viewmodels/review_flow_view_model.dart`) queda «Esperando fotos» y se sigue con los demás; al
  terminar la serie se consulta de nuevo a los que esperaban: los que ya recibieron sus fotos se ofrecen para
  revisar y los otros siguen esperando (resumen con «Volver a consultar»).

---

## TODO

> Esta documentación está en desarrollo. Secciones pendientes:
> - Flujo de aprobación de reportes
> - Integración con IoT
> - Exportación de datos

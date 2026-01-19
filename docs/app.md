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

---

## TODO

> Esta documentación está en desarrollo. Secciones pendientes:
> - Flujo de aprobación de reportes
> - Integración con IoT
> - Permisos y roles
> - Exportación de datos

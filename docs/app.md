# VPG Web - Visor Piletería

Panel web para supervisores de piletería y administradores.

## Overview

| Aspecto | Detalle |
|---------|---------|
| Plataforma | Flutter Web |
| Usuarios | Supervisores de piletería y administradores |
| Modo | Online (siempre conectado) |
| Repo | `front-pileteria-supervisores-web` |

---

## Funcionalidades Principales

La barra tiene las pestañas **Hoteles**, **Reportes**, **Ingresos**, **Tareas** y **Admin**.

### Hoteles
- Estado de las piscinas de cada hotel en el día elegido: «Sin reporte», «En proceso», «OK», «Atención» o
  «Crítico».
- Detalle del hotel: piscinas con pH y cloro coloreados según el rango, el reporte del día de cada una, horarios del
  piletero y productos usados en el día.

### Reportes
- Lista de reportes con filtros por hotel, piletero, fechas, estado de la pileta, estado de revisión y uso de
  productos.
- Detalle del reporte: fotos con zoom, mediciones coloreadas según el rango de cada tipo, observaciones,
  productos y tareas (realizadas, realizadas con tardanza y atrasadas).
- Revisión: un reporte se marca como «revisado», desde el detalle o en serie (uno tras otro, también con el
  teclado).

### Fechas y horas
- Todo va en hora de Argentina, sin importar la zona del navegador (`lib/core/argentina_time.dart`): la hora de los
  reportes y de su revisión, los horarios de entrada y salida, «hoy», y el corte de cada día en los filtros de
  Hoteles, Reportes e Ingresos y en el período de la exportación a Excel. A la base se le mandan instantes en UTC.

### Ingresos
- Entradas, salidas y horas trabajadas de los pileteros, con filtros por período, tipo, trabajador y hotel.
- Gráfico, resumen del período y horas por trabajador y por hotel. Solo lectura.

### Tareas
- Tareas atrasadas por hotel y piscina, con filtros por prioridad y días de atraso
  (ver [`tareas-atrasadas.md`](./tareas-atrasadas.md)).

### Admin
- Clientes, Piscinas, Trabajadores, Propiedades, Tareas, Mediciones, Productos, Presets y Notificaciones
  (presets de escalamiento de alertas).
- Exportación a Excel del reporte de un cliente («Exportar Reporte», en Clientes).

---

## Arquitectura

```
lib/
├── config/              # Fondos del login
├── core/                # ServiceLocator, logger, reporte de errores, tema
├── domain/
│   ├── entities/
│   └── ports/
├── data/
│   ├── datasources/     # Solo remote (Supabase)
│   ├── models/
│   └── services/        # Links y miniaturas de fotos
├── services/            # Exportación a Excel y descarga de archivos
└── presentation/
    ├── features/        # shell, auth, hotels, reports, review, ingresos, tasks, admin
    └── widgets/         # Contenido de reporte y fotos, compartidos
```

Las miniaturas de las fotos se describen en [`miniaturas-fotos.md`](./miniaturas-fotos.md).

### Diferencias con GPG

| Aspecto | GPG Mobile | VPG Web |
|---------|------------|---------|
| Storage local de datos | Hive (offline) | Ninguno |
| Cola de upload | Sí | No necesita |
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

## Acceso por rol (decisiones de Cristian, 21/12/2026)

Es una comodidad de la pantalla: el permiso real lo dan la RLS y las funciones del servidor.

- **Web por rol**: solo entran `admin` y `supervisor_pileteria` (`presentation/features/shell/shell_access.dart`).
  Quien no tenga esos roles ve «Esta web es para supervisores. Para cargar reportes usá la app de pileteros.» y
  ninguna sección. Si no se pueden verificar los roles (falla la consulta) no se asume ninguno: se avisa y se
  ofrece reintentar o cerrar sesión.
- **Admin** de Administración: las 9 secciones. **Supervisor**: solo Trabajadores y Presets.
  - Trabajadores del supervisor: edita nombre, teléfono y estado de los pileteros de sus clientes (el apellido
    se ve pero no se edita; no se edita a sí mismo). Sin alta, roles ni clientes: eso es solo del admin.
  - Presets: son comunes y los edita cualquier supervisor, sin filtrar por cuenta. «Aplicar a piletas» lo usan los
    dos: el supervisor solo con piscinas de sus cuentas y el admin con todas (decisión del 22/12/2026). La web llama
    a la RPC `pileteria.aplicar_preset`, una piscina por vez; si el servidor rechaza una por permisos, el aviso dice
    cuál.
- **Revisar con fotos pendientes**: un reporte con fotos que no llegaron no se puede marcar revisado. En el
  detalle queda «Esperando fotos» con «Volver a consultar». En la revisión en serie
  (`review/viewmodels/review_flow_view_model.dart`) queda «Esperando fotos» y se sigue con los demás; al
  terminar la serie se consulta de nuevo a los que esperaban: los que ya recibieron sus fotos se ofrecen para
  revisar y los otros siguen esperando (resumen con «Volver a consultar»).

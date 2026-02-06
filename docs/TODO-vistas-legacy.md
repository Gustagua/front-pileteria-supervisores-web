# TODO: Replicar Vistas Legacy en VPG Web

Este documento detalla las vistas que deben replicarse **EXACTAMENTE** del proyecto legacy `GMGustagua` al nuevo monorepo `gustagua/apps/pileteria/vpg-web`.

## Estado Actual de Implementación

| Vista | Estado | Notas |
|-------|--------|-------|
| Login | ✅ COMPLETADO | Estética legacy replicada |
| ReportContentWidget | ✅ COMPLETADO | Con zoom, mediciones, tareas, productos |
| ReportDetailView | ✅ COMPLETADO | Usa ReportContentWidget |
| ReviewFlowView | ✅ COMPLETADO | Navegación teclado, progreso |
| ReportsView | ✅ COMPLETADO | Conectado con ReviewFlowView |
| HotelsView | ✅ COMPLETADO | Grid de hoteles con estados |
| HotelDetailView | ✅ COMPLETADO | Panel con ReportContentWidget |
| IngresosView | ✅ COMPLETADO | Layout 3 columnas con fl_chart |

---

## Archivos de Referencia (Legacy)

```
GMGustagua/lib/views/web/
├── main_shell_view.dart          # Shell con tabs (Hoteles, Reportes, Ingresos)
├── dashboard_view.dart           # Vista de reportes con 3 columnas
├── hotels_status_web_view.dart   # Vista de hoteles con estados
├── ingreso_history_web_view.dart # Historial de ingresos con gráficos
├── report_detail_view.dart       # Detalle de reporte individual
├── review_flow_view.dart         # Flujo de revisión múltiple
├── login_web_view.dart           # Login (YA COMPLETADO ✅)
└── widgets/
    └── report_content_widget.dart # Widget compartido de contenido
```

---

## 1. ReportContentWidget ✅ COMPLETADO

**Archivo**: `vpg-web/lib/presentation/widgets/report_content_widget.dart`

### Funcionalidades implementadas:

1. **Layout responsivo** (Row en wide, Column en mobile)
   - Sección de imágenes (flex: 5)
   - Sección de detalles (flex: 4)

2. **Visor de imágenes**
   - Imagen principal con aspect ratio 16:10
   - Navegación con flechas (< >)
   - Contador de imágenes (1/5)
   - Icono de zoom
   - **Click para abrir diálogo de zoom fullscreen**
   - Thumbnails en barra inferior
   - Indicadores dots

3. **Sección de detalles**
   - Header con nombre pileta, hotel, estado badge
   - Info del piletero y fecha
   - **Mediciones** con colores según rangos
   - **Tareas realizadas** con checkmarks
   - **Productos usados** con cantidades
   - **Observaciones** si existen
   - Estado de revisión (pendiente/revisado)

4. **Diálogo de zoom de imágenes**
   - Imagen a pantalla completa con InteractiveViewer
   - Navegación con botones
   - Controles de zoom (+/-)
   - Botón cerrar

---

## 2. ReviewFlowView ✅ COMPLETADO

**Archivo**: `vpg-web/lib/presentation/features/review/review_flow_view.dart`

### Funcionalidades implementadas:

1. **Navegación por lista de reportes pendientes**
2. **Controles de teclado** (→, ←, S, Escape)
3. **UI con progreso** en AppBar
4. **Diálogo de completado**
5. **Bottom bar con botones**

---

## 3. ReportsView ✅ COMPLETADO

**Archivo**: `vpg-web/lib/presentation/features/reports/reports_view.dart`

### Funcionalidades implementadas:

1. **Stats Header** con total y pendientes
2. **Filtros** (fecha, solo sin revisar)
3. **Lista de reportes** con cards
4. **Botón "Revisar (X)"** conectado a ReviewFlowView
5. **Infinite scroll** con paginación

---

## 4. HotelsView y HotelDetailView ✅ COMPLETADO

**Archivos**:
- `vpg-web/lib/presentation/features/hotels/hotels_view.dart`
- `vpg-web/lib/presentation/features/hotels/hotel_detail_view.dart`

### Funcionalidades implementadas:

1. **Grid responsivo** de hoteles
2. **Chips de resumen** por color (verde, amarillo, rojo, gris)
3. **Selector de fecha**
4. **HotelDetailView** con lista de piscinas y panel de detalle
5. **Carga de reporte** al seleccionar piscina
6. **Usa ReportContentWidget** para mostrar detalles

---

## 5. IngresosView ✅ COMPLETADO

**Archivo**: `vpg-web/lib/presentation/features/ingresos/ingresos_view.dart`
**Archivo legacy**: `GMGustagua/lib/views/web/ingreso_history_web_view.dart`

### Funcionalidades implementadas:

1. **Layout 3 columnas** (Filtros | Gráficos + Stats | Lista) ✅
2. **Gráficos con fl_chart** ✅
   - Gráfico de barras por día de semana
   - Barras apiladas (entradas/salidas)
   - Navegación por día/semana/mes
   - Modo: entradas, salidas, ambos
3. **Stats expandidos** ✅
   - Total, entradas, salidas
   - Promedio diario
4. **Filtros** ✅
   - Por período (hoy, semana, mes, trimestre, todo)
   - Por tipo (entradas/salidas)
5. **Lista de registros** con infinite scroll ✅
6. **Responsive** (Wide/Medium/Mobile layouts) ✅

---

## 6. Componentes Auxiliares ✅

- `FilterOption`, `ActiveFilter`, `FilterType` ✅
- `ReporteConDatos` ✅
- Widgets de gustagua_ui ✅

---

## Notas Técnicas

### Diferencias de modelos

| Legacy | Nuevo |
|--------|-------|
| `WebReporte` | `Reporte` + `ReporteConDatos` wrapper |
| `WebImagen` | `Map<String, dynamic>` de `reporte_imagenes` |
| `WebReporteProducto` | `Map<String, dynamic>` de `reporte_items` |
| `WebHotel` | `Cuenta` |
| `WebPiletero` | `WorkerProfile` |

### Imports comunes
```dart
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
```

### Colores de estado
```dart
// Usar GustaguaColors o definir localmente
verde: Color(0xFF4CAF50)
amarillo: Color(0xFFFFC107)  
rojo: Color(0xFFF44336)
gris: Color(0xFF9E9E9E)
```

---

## 🎉 TODAS LAS VISTAS LEGACY HAN SIDO REPLICADAS 🎉

### Resumen Final

| Componente | Estado | Notas |
|------------|--------|-------|
| Login | ✅ | Estética legacy |
| FilterOption model | ✅ | En gustagua_core |
| ReportContentWidget | ✅ | 1341 líneas, zoom, mediciones |
| ReviewFlowView | ✅ | Navegación teclado |
| ReportsView | ✅ | Conectado con review flow |
| HotelsView | ✅ | Grid con estados |
| HotelDetailView | ✅ | Usa ReportContentWidget |
| IngresosView | ✅ | Layout 3 columnas con fl_chart |

---

## Próximos Pasos

1. ~~**IngresosView** - Agregar fl_chart y layout 3 columnas~~ ✅ COMPLETADO
2. **Testing** - Verificar todas las vistas funcionan correctamente
3. **Polish** - Ajustes visuales menores si hay diferencias

# Dashboard de tareas atrasadas (pestaña «Tareas»)

Qué muestra la pestaña «Tareas» de la web de supervisores y cómo decide qué tarea está atrasada. Issue: front-pileteria-supervisores-web#23 (Fase 5.1 de `TODO-tareas-scheduling.md` de backend-supabase).

## Qué se ve

- Las tareas atrasadas de todas las piscinas, agrupadas por **hotel** y, dentro, por **piscina**. Cada tarea dice cuánto lleva de atraso, su frecuencia, su prioridad y cuándo se hizo por última vez («Nunca realizada» si no hay ninguna ejecución).
- Orden: las que nunca se hicieron primero, después las más atrasadas y, a igual atraso, la de mayor prioridad (1 antes que 5; sin prioridad al final). Hoteles y piscinas, por nombre.
- Filtros: **prioridad** (Todas, Alta a Muy baja, Sin prioridad) y **días de atraso** (Todos, 1 a 2, 3 a 6, 7 o más, Nunca realizada). Los tramos son los de las reglas de escalamiento de las alertas.
- Estados: cargando, error con «Reintentar», «No hay tareas atrasadas», «Ninguna tarea atrasada coincide con los filtros» (con «Quitar filtros») y, si una recarga falla con la lista a la vista, un aviso que la conserva.

## Qué es «atrasada»

La misma regla que `pileteria.get_tareas_atrasadas()` (Decisión de Cristian, 21/12/2026, «Días desde que venció», backend-supabase#82), calculada por `TaskSchedule` de `gustagua_core` (única implementación; `TareaProgramada.atrasoAl` en `lib/domain/entities/tarea_programada.dart` solo la invoca, y la web no tiene lógica de frecuencia propia):

- Una tarea vence el día `última ejecución + período`: diaria, 1 día; semanal, 7; `cada_x_dias`, `intervalo` días; `cada_x_semanas`, `intervalo × 7`; `bisemanal` (en desuso), `intervalo × 14`; mensual, 1 mes; `cada_x_meses`, `intervalo` meses (si el día no existe en el mes de destino, queda el último: 31 de enero + 1 mes = 28 o 29 de febrero).
- `dias_atraso = hoy − vencimiento`. Se lista desde 1 día; con 0 vence hoy y todavía no.
- Nunca realizada (sin `ultima_ejecucion`): se lista.
- Los días de la semana y del mes elegidos en la tarea no entran.
- Los días son de calendario en **hora de Argentina** (Decisión de Cristian, 22/12/2026), tanto «hoy» como la última ejecución, con `argentinaDay` de `gustagua_core`: la zona horaria del navegador no cambia el atraso. El servidor cuenta igual (backend-supabase#100).

El detalle de un reporte (`ReportTasksAnalysis`) usa la misma `TaskSchedule` para saber si una tarea estaba atrasada el día del reporte (también en hora de Argentina); sin ejecución previa se toma como programada ese día.

## De dónde salen los datos

`TareaDatasource.getTareasProgramadas()` lee `pileteria.tareas_piscina` (con `activo` y frecuencia no nula) con su tarea y su piscina, y `clients.cuentas` para el nombre del hotel, con la sesión del supervisor: la RLS decide qué hoteles ve. `get_tareas_atrasadas()` es solo del servidor y no se usa. Se pagina de a 1000 filas.

Quedan afuera: tareas sin frecuencia, desactivadas o de un catálogo desactivado, y piscinas u hoteles inactivos.

## Diferencias con el cron de notificaciones

`get_tareas_atrasadas()` además exige que la tarea tenga las notificaciones activas (`task_notification_config.enabled`) y que la cuenta tenga al menos un piletero. El dashboard no: lista toda tarea programada atrasada, aunque no avise a nadie. Ver el pendiente del PR.

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Nombres cortos de días de semana.
const _dayLabels = ['D', 'L', 'M', 'X', 'J', 'V', 'S'];

/// Nombres completos de días de semana.
const _dayNames = [
  'Domingo',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
];

/// Editor de frecuencia estilo Google Calendar.
///
/// Permite configurar:
/// - Tipo de frecuencia (diaria, cada X días, semanal, cada X semanas, mensual, cada X meses)
/// - Días de la semana (para semanal/cada X semanas)
/// - Intervalo (cada N unidades)
/// - Día del mes (para mensual/cada X meses)
/// - Prioridad
class TaskFrequencyEditor extends StatelessWidget {
  const TaskFrequencyEditor({
    super.key,
    required this.tipoFrecuencia,
    this.diasSemana,
    this.intervalo = 1,
    this.diaDelMes,
    this.prioridad,
    required this.onChanged,
  });

  final TipoFrecuencia? tipoFrecuencia;
  final List<int>? diasSemana;
  final int intervalo;
  final int? diaDelMes;
  final int? prioridad;

  /// Callback cuando cambia cualquier campo.
  final void Function({
    TipoFrecuencia? tipoFrecuencia,
    List<int>? diasSemana,
    int? intervalo,
    int? diaDelMes,
    int? prioridad,
  }) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Tipo de frecuencia
        DropdownButtonFormField<TipoFrecuencia?>(
          key: ValueKey(tipoFrecuencia),
          initialValue: tipoFrecuencia,
          decoration: const InputDecoration(
            labelText: 'Frecuencia',
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('Sin programar', style: TextStyle(color: Colors.grey)),
            ),
            // Filtrar 'bisemanal' deprecado
            ...TipoFrecuencia.values
                .where((t) => t != TipoFrecuencia.bisemanal)
                .map((t) => DropdownMenuItem(value: t, child: Text(t.label))),
          ],
          onChanged: (value) {
            onChanged(
              tipoFrecuencia: value,
              diasSemana: value?.usaDiasSemana == true ? (diasSemana ?? [1]) : null,
              intervalo: value?.usaIntervalo == true ? intervalo : 1,
              diaDelMes: value?.usaDiaDelMes == true ? (diaDelMes ?? 1) : null,
              prioridad: prioridad,
            );
          },
        ),

        if (tipoFrecuencia != null) ...[
          const SizedBox(height: 12),

          // Intervalo (para tipos que lo usan)
          if (tipoFrecuencia!.usaIntervalo)
            _IntervalInput(
              tipoFrecuencia: tipoFrecuencia!,
              intervalo: intervalo,
              onChanged: (value) => onChanged(
                tipoFrecuencia: tipoFrecuencia,
                diasSemana: diasSemana,
                intervalo: value,
                diaDelMes: diaDelMes,
                prioridad: prioridad,
              ),
            ),

          // Días de la semana (para semanal/cada_x_semanas)
          if (tipoFrecuencia!.usaDiasSemana) ...[
            const SizedBox(height: 12),
            Text('Días', style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            _WeekDaySelector(
              selectedDays: diasSemana ?? [],
              onChanged: (days) => onChanged(
                tipoFrecuencia: tipoFrecuencia,
                diasSemana: days,
                intervalo: intervalo,
                diaDelMes: diaDelMes,
                prioridad: prioridad,
              ),
            ),
          ],

          // Día del mes (para mensual/cada_x_meses)
          if (tipoFrecuencia!.usaDiaDelMes) ...[
            const SizedBox(height: 12),
            _MonthDayInput(
              diaDelMes: diaDelMes ?? 1,
              onChanged: (value) => onChanged(
                tipoFrecuencia: tipoFrecuencia,
                diasSemana: diasSemana,
                intervalo: intervalo,
                diaDelMes: value,
                prioridad: prioridad,
              ),
            ),
          ],

          // Prioridad
          const SizedBox(height: 12),
          _PriorityInput(
            prioridad: prioridad,
            onChanged: (value) => onChanged(
              tipoFrecuencia: tipoFrecuencia,
              diasSemana: diasSemana,
              intervalo: intervalo,
              diaDelMes: diaDelMes,
              prioridad: value,
            ),
          ),
        ],
      ],
    );
  }
}

/// Input para el intervalo con texto descriptivo.
class _IntervalInput extends StatelessWidget {
  const _IntervalInput({
    required this.tipoFrecuencia,
    required this.intervalo,
    required this.onChanged,
  });

  final TipoFrecuencia tipoFrecuencia;
  final int intervalo;
  final void Function(int) onChanged;

  String get _unitLabel => switch (tipoFrecuencia) {
        TipoFrecuencia.cadaXDias => 'días',
        TipoFrecuencia.cadaXSemanas => 'semanas',
        TipoFrecuencia.cadaXMeses => 'meses',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('Cada'),
        const SizedBox(width: 8),
        SizedBox(
          width: 60,
          child: TextFormField(
            initialValue: intervalo.toString(),
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
            onChanged: (value) {
              final parsed = int.tryParse(value);
              if (parsed != null && parsed > 0) {
                onChanged(parsed);
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Text(_unitLabel),
      ],
    );
  }
}

/// Selector de días de la semana con chips circulares.
class _WeekDaySelector extends StatelessWidget {
  const _WeekDaySelector({
    required this.selectedDays,
    required this.onChanged,
  });

  final List<int> selectedDays;
  final void Function(List<int>) onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      children: List.generate(7, (index) {
        final isSelected = selectedDays.contains(index);
        return Tooltip(
          message: _dayNames[index],
          child: InkWell(
            onTap: () {
              final newDays = List<int>.of(selectedDays);
              if (isSelected) {
                newDays.remove(index);
              } else {
                newDays.add(index);
              }
              newDays.sort();
              onChanged(newDays);
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? GustaguaColors.primaryCyan
                    : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? GustaguaColors.primaryCyan
                      : Colors.grey.withValues(alpha: 0.5),
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                _dayLabels[index],
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : Colors.grey,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

/// Input para día del mes.
class _MonthDayInput extends StatelessWidget {
  const _MonthDayInput({
    required this.diaDelMes,
    required this.onChanged,
  });

  final int diaDelMes;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Text('El día'),
        const SizedBox(width: 8),
        SizedBox(
          width: 70,
          child: DropdownButtonFormField<int>(
            key: ValueKey(diaDelMes.clamp(1, 31)),
            initialValue: diaDelMes.clamp(1, 31),
            isDense: true,
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
            items: List.generate(
              31,
              (i) => DropdownMenuItem(value: i + 1, child: Text('${i + 1}')),
            ),
            onChanged: (value) {
              if (value != null) onChanged(value);
            },
          ),
        ),
        const SizedBox(width: 8),
        const Text('del mes'),
      ],
    );
  }
}

/// Selector de prioridad.
class _PriorityInput extends StatelessWidget {
  const _PriorityInput({
    required this.prioridad,
    required this.onChanged,
  });

  final int? prioridad;
  final void Function(int?) onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int?>(
      key: ValueKey(prioridad),
      initialValue: prioridad,
      decoration: const InputDecoration(
        labelText: 'Prioridad',
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: const [
        DropdownMenuItem(value: null, child: Text('Sin prioridad')),
        DropdownMenuItem(value: 1, child: Text('🔴 Alta (1)')),
        DropdownMenuItem(value: 2, child: Text('🟠 Media-Alta (2)')),
        DropdownMenuItem(value: 3, child: Text('🟡 Media (3)')),
        DropdownMenuItem(value: 4, child: Text('🔵 Baja (4)')),
        DropdownMenuItem(value: 5, child: Text('⚪ Muy baja (5)')),
      ],
      onChanged: onChanged,
    );
  }
}

/// Helper para generar un texto descriptivo de la frecuencia.
String describeFrequency({
  TipoFrecuencia? tipoFrecuencia,
  List<int>? diasSemana,
  int intervalo = 1,
  int? diaDelMes,
}) {
  if (tipoFrecuencia == null) return 'Sin programar';

  return switch (tipoFrecuencia) {
    TipoFrecuencia.diaria => 'Todos los días',
    TipoFrecuencia.cadaXDias => 'Cada $intervalo días',
    TipoFrecuencia.semanal => diasSemana != null && diasSemana.isNotEmpty
        ? diasSemana.map((d) => _dayNames[d]).join(', ')
        : 'Semanal',
    TipoFrecuencia.cadaXSemanas => diasSemana != null && diasSemana.isNotEmpty
        ? 'Cada $intervalo sem. (${diasSemana.map((d) => _dayLabels[d]).join(', ')})'
        : 'Cada $intervalo semanas',
    TipoFrecuencia.mensual => diaDelMes != null
        ? 'El día $diaDelMes de cada mes'
        : 'Mensual',
    TipoFrecuencia.cadaXMeses => diaDelMes != null
        ? 'Cada $intervalo meses (día $diaDelMes)'
        : 'Cada $intervalo meses',
    TipoFrecuencia.bisemanal => 'Cada 2 semanas (deprecado)',
  };
}

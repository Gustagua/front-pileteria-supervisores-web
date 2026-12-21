import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../viewmodels/report_tasks_analysis.dart';

/// Tarjeta de tareas: realizadas en tiempo, realizadas con tardanza y
/// atrasadas que no se hicieron.
class ReportTasksCard extends StatelessWidget {
  const ReportTasksCard({super.key, required this.analysis});

  final ReportTasksAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onTime = analysis.doneOnTime;
    final doneLate = analysis.doneLate;
    final overdue = analysis.overduePending;

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Text(
                'Tareas',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          // 1. Realizadas en tiempo (programadas para hoy o sin programación)
          if (onTime.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _GroupHeader(
              icon: Icons.check_circle,
              label: 'Realizadas',
              color: Colors.green,
            ),
            const SizedBox(height: 8),
            for (final t in onTime) _DoneTaskItem(task: t, analysis: analysis),
          ],
          // 2. Realizadas con tardanza (estaban atrasadas al momento del reporte)
          if (doneLate.isNotEmpty) ...[
            const SizedBox(height: 16),
            const _GroupHeader(
              icon: Icons.schedule,
              label: 'Realizadas con tardanza',
              color: Colors.orange,
            ),
            const SizedBox(height: 8),
            for (final t in doneLate)
              _DoneTaskItem(task: t, analysis: analysis, isLate: true),
          ],
          // 3. Atrasadas no realizadas
          if (overdue.isNotEmpty) ...[
            const SizedBox(height: 16),
            _GroupHeader(
              icon: Icons.warning_amber_rounded,
              label: 'Atrasadas (no realizadas)',
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 8),
            for (final tp in overdue)
              _OverdueTaskItem(programacion: tp, analysis: analysis),
          ],
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _OverdueTaskItem extends StatelessWidget {
  const _OverdueTaskItem({required this.programacion, required this.analysis});

  final Map<String, dynamic> programacion;
  final ReportTasksAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tareaData = programacion['tareas'] as Map<String, dynamic>?;
    final nombre = tareaData?['nombre'] as String? ?? 'Tarea';
    final color = theme.colorScheme.error;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.close, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  analysis.overdueSubtitle(programacion),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DoneTaskItem extends StatelessWidget {
  const _DoneTaskItem({
    required this.task,
    required this.analysis,
    this.isLate = false,
  });

  final Map<String, dynamic> task;
  final ReportTasksAnalysis analysis;
  final bool isLate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tareaId = task['tarea_id'];
    final tareaData = task['tareas'] as Map<String, dynamic>?;
    final nombre = tareaData?['nombre'] as String? ?? 'Tarea';
    final categoria =
        tareaId is int ? analysis.categorize(tareaId) : TaskCategory.opcional;
    final extra = isLate ? analysis.lateRealizationNote(task) : null;
    final baseColor = isLate ? Colors.orange : Colors.green;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: baseColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: baseColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (extra != null)
                  Text(
                    extra,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          // Badge solo en las realizadas en tiempo (el encabezado de
          // tardanza ya lo comunica).
          if (!isLate) ...[
            const SizedBox(width: 8),
            _CategoryBadge(category: categoria),
          ],
        ],
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.category});

  final TaskCategory category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color, icon) = switch (category) {
      TaskCategory.atrasada => (
          'Atrasada',
          theme.colorScheme.error,
          Icons.warning_amber_rounded,
        ),
      TaskCategory.programada => (
          'Programada',
          theme.colorScheme.primary,
          Icons.event_available,
        ),
      TaskCategory.opcional => (
          'Opcional',
          theme.colorScheme.onSurface.withValues(alpha: 0.55),
          Icons.list_alt,
        ),
      TaskCategory.upcoming => ('Adelantada', Colors.teal, Icons.fast_forward),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

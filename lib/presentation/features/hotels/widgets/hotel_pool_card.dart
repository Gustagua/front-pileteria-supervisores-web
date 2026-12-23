import 'package:flutter/material.dart';

import '../../../../core/argentina_time.dart';
import '../../../../domain/entities/piscina_con_estado.dart';
import '../../../../domain/entities/piscina_estado.dart';
import '../../../widgets/archived_photo_box.dart';
import '../../../widgets/signed_photo.dart';
import '../viewmodels/hotel_display.dart';

/// Tarjeta de una piscina: portada, estado, hora del reporte, pH y cloro.
class HotelPoolCard extends StatelessWidget {
  const HotelPoolCard({super.key, required this.piscina, required this.onTap});

  final PiscinaConEstado piscina;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Los íconos de verificada, observaciones y alerta no tienen texto: la
    // etiqueta de la tarjeta los dice.
    return Semantics(
      label: describirPiscina(piscina),
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: _tarjeta(theme),
    );
  }

  Widget _tarjeta(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: piscina.estado.color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: piscina.estado.color.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            // Imagen de la piscina (parte superior ~70%)
            Expanded(
              flex: 7,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Imagen
                  Container(
                    decoration: BoxDecoration(
                      color: piscina.estado.color.withValues(alpha: 0.15),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: piscina.primeraImagen == null &&
                            piscina.portadaArchivada
                        ? const ArchivedPhotoBox(titleOnly: true)
                        : piscina.primeraImagen == null
                            ? Icon(Icons.pool,
                                color:
                                    piscina.estado.color.withValues(alpha: 0.4),
                                size: 56)
                            : SignedPhoto(
                                photo: piscina.primeraImagen!,
                                compact: true,
                                retryOnTap: false,
                                thumbnail: true,
                              ),
                  ),
                  // Badge de estado en esquina superior izquierda
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: piscina.estado.badgeColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            piscina.estado.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        // Alerta "!" si estado crítico
                        if (piscina.necesitaAlerta)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: PiscinaEstado.rojo.badgeColor,
                              shape: BoxShape.circle,
                            ),
                            child: const Text(
                              '!',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Badge observaciones arriba derecha
                  if (piscina.tieneObservaciones)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade900,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.comment,
                            color: Colors.white, size: 14),
                      ),
                    ),
                  // Hora del reporte abajo izquierda
                  if (piscina.horaUltimoReporte != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time,
                                size: 12, color: Colors.white70),
                            const SizedBox(width: 4),
                            Text(
                              formatHora(
                                argentinaWallClock(piscina.horaUltimoReporte!),
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Badge verificado abajo derecha
                  if (piscina.estaVerificado)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: PiscinaEstado.verde.badgeColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.verified,
                            color: Colors.white, size: 18),
                      ),
                    ),
                ],
              ),
            ),
            // Info de la piscina (parte inferior ~30%)
            Expanded(
              flex: 3,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    // Nombre de la piscina (izquierda)
                    Expanded(
                      child: Text(
                        piscina.nombre,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Indicadores de pH, Cloro (derecha)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (piscina.ph != null) ...[
                          _miniChip('pH ${piscina.ph!.toStringAsFixed(1)}',
                              phNivel(piscina.ph!), theme.brightness),
                          const SizedBox(width: 4),
                        ],
                        if (piscina.cloro != null) ...[
                          _miniChip('Cl ${piscina.cloro!.toStringAsFixed(1)}',
                              cloroNivel(piscina.cloro!), theme.brightness),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chip de una lectura: el tinte y el borde llevan el color del rango y el
  /// texto un tono más oscuro (en tema claro) para llegar a 4,5:1.
  static Widget _miniChip(String text, LecturaNivel nivel, Brightness b) {
    final color = _nivelColor(nivel);
    final textoColor = b == Brightness.dark
        ? (nivel == LecturaNivel.critico ? Colors.red.shade300 : color)
        : _nivelTextoClaro(nivel);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textoColor,
        ),
      ),
    );
  }

  static Color _nivelTextoClaro(LecturaNivel nivel) => switch (nivel) {
        LecturaNivel.critico => const Color(0xFFB71C1C),
        LecturaNivel.atencion => const Color(0xFF7A4F00),
        LecturaNivel.ok => const Color(0xFF1B5E20),
      };

  static Color _nivelColor(LecturaNivel nivel) => switch (nivel) {
        LecturaNivel.critico => Colors.red,
        LecturaNivel.atencion => Colors.orange,
        LecturaNivel.ok => Colors.green,
      };
}

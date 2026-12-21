import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../domain/entities/photo_ref.dart';
import '../../../../domain/entities/report_photos.dart';
import '../../../widgets/archived_photo_box.dart';
import '../../../widgets/discarded_photos_notice.dart';
import '../../../widgets/pending_photos_notice.dart';
import '../../../widgets/signed_photo.dart';
import '../viewmodels/report_detail_view_model.dart';
import 'image_zoom_dialog.dart';

/// Columna de fotos del detalle: carrusel con zoom y los avisos de fotos
/// pendientes o descartadas.
class ReportImageSection extends StatelessWidget {
  const ReportImageSection({super.key, required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final photos = viewModel.photos;
    final section = _ImageCard(viewModel: viewModel);
    if (!photos.hasPending && !photos.hasDiscarded) return section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section,
        if (photos.hasPending) ...[
          const SizedBox(height: 12),
          PendingPhotosNotice(photos: photos),
        ],
        if (photos.hasDiscarded) ...[
          const SizedBox(height: 12),
          DiscardedPhotosNotice(photos: photos),
        ],
      ],
    );
  }
}

class _ImageCard extends StatelessWidget {
  const _ImageCard({required this.viewModel});

  final ReportDetailViewModel viewModel;

  void _showZoom(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => ImageZoomDialog(
        imagenes: viewModel.imagenes,
        initialIndex: viewModel.selectedImageIndex,
        onIndexChanged: viewModel.selectImage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imagenes = viewModel.imagenes;
    final selected = viewModel.selectedImageIndex;

    if (imagenes.isEmpty) {
      return AdaptiveCard(
        child: Container(
          height: 250,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_not_supported,
                size: 64,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                viewModel.photos.hasPending
                    ? 'Todavía no llegó ninguna foto'
                    : 'Sin imágenes',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentPhoto = PhotoRef.fromRow(imagenes[selected]);
    // Una foto archivada no se pide: se muestra su cuadro y no hay zoom.
    final currentArchived = ReportPhotos.isArchived(imagenes[selected]);

    return AdaptiveCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: currentArchived ? null : () => _showZoom(context),
                child: MouseRegion(
                  cursor: currentArchived
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.zoomIn,
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(12)),
                    child: ArchivedPhotoSlot(
                      archived: currentArchived,
                      child: SignedPhoto(
                        photo: currentPhoto,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),

              if (!currentArchived)
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.zoom_in,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),

              // Contador de imágenes
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${selected + 1} / ${imagenes.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              // Botones de navegación
              if (imagenes.length > 1) ...[
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavButton(
                      icon: Icons.chevron_left,
                      onTap: selected > 0 ? viewModel.previousImage : null,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavButton(
                      icon: Icons.chevron_right,
                      onTap: selected < imagenes.length - 1
                          ? viewModel.nextImage
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (imagenes.length > 1) _Thumbnails(viewModel: viewModel),
        ],
      ),
    );
  }
}

/// Puntos de paginación y tira de miniaturas bajo la foto principal.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imagenes = viewModel.imagenes;
    final selected = viewModel.selectedImageIndex;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
      ),
      child: Column(
        children: [
          // Puntos de paginación
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(imagenes.length, (index) {
              final isActive = index == selected;
              return GestureDetector(
                onTap: () => viewModel.selectImage(index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: isActive ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isActive
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          // Miniaturas
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: imagenes.length,
              itemBuilder: (context, index) {
                final isSelected = index == selected;
                final photo = PhotoRef.fromRow(imagenes[index]);
                final archived = ReportPhotos.isArchived(imagenes[index]);
                return GestureDetector(
                  onTap: () => viewModel.selectImage(index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 60,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        width: 3,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: theme.colorScheme.primary
                                    .withValues(alpha: 0.3),
                                blurRadius: 8,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: Opacity(
                        // La archivada no se atenúa: su ícono perdería
                        // contraste (WCAG 1.4.11).
                        opacity: isSelected || archived ? 1.0 : 0.6,
                        child: archived
                            ? const ArchivedPhotoBox(compact: true)
                            : SignedPhoto(
                                photo: photo,
                                fit: BoxFit.cover,
                                compact: true,
                                retryOnTap: false,
                                thumbnail: true,
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isEnabled ? Colors.black54 : Colors.black26,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isEnabled ? Colors.white : Colors.white38,
            size: 28,
          ),
        ),
      ),
    );
  }
}

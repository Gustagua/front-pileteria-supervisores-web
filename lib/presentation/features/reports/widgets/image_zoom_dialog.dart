import 'package:flutter/material.dart';

import '../../../../domain/entities/photo_ref.dart';
import '../../../../domain/entities/report_photos.dart';
import '../../../widgets/archived_photo_box.dart';
import '../../../widgets/signed_photo.dart';

/// Visor de fotos a pantalla completa, con zoom y navegación.
class ImageZoomDialog extends StatefulWidget {
  const ImageZoomDialog({
    super.key,
    required this.imagenes,
    required this.initialIndex,
    required this.onIndexChanged,
  });

  final List<Map<String, dynamic>> imagenes;
  final int initialIndex;
  final ValueChanged<int> onIndexChanged;

  @override
  State<ImageZoomDialog> createState() => _ImageZoomDialogState();
}

class _ImageZoomDialogState extends State<ImageZoomDialog> {
  late int _currentIndex;
  final TransformationController _transformController =
      TransformationController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.imagenes.length) return;
    setState(() {
      _currentIndex = index;
      _transformController.value = Matrix4.identity();
    });
    widget.onIndexChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final photo = PhotoRef.fromRow(widget.imagenes[_currentIndex]);
    final currentArchived =
        ReportPhotos.isArchived(widget.imagenes[_currentIndex]);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Imagen con zoom
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: 0.5,
              maxScale: 6.0,
              child: currentArchived
                  ? SizedBox(
                      width: MediaQuery.sizeOf(context).width * 0.6,
                      height: MediaQuery.sizeOf(context).height * 0.6,
                      child: const ArchivedPhotoBox(onDark: true),
                    )
                  : SignedPhoto(
                      photo: photo,
                      fit: BoxFit.contain,
                      loadingColor: Colors.white,
                      placeholderColor: Colors.transparent,
                      errorIconColor: Colors.white54,
                    ),
            ),
          ),

          // Botón cerrar
          Positioned(
            top: 16,
            right: 16,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 32),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          // Contador
          Positioned(
            top: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_currentIndex + 1} / ${widget.imagenes.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

          // Navegación
          if (widget.imagenes.length > 1) ...[
            Positioned(
              left: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _buildZoomNavButton(
                  icon: Icons.chevron_left,
                  onTap:
                      _currentIndex > 0 ? () => _goTo(_currentIndex - 1) : null,
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _buildZoomNavButton(
                  icon: Icons.chevron_right,
                  onTap: _currentIndex < widget.imagenes.length - 1
                      ? () => _goTo(_currentIndex + 1)
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildZoomNavButton({required IconData icon, VoidCallback? onTap}) {
    final isEnabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isEnabled ? Colors.black54 : Colors.black26,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isEnabled ? Colors.white : Colors.white38,
            size: 36,
          ),
        ),
      ),
    );
  }
}

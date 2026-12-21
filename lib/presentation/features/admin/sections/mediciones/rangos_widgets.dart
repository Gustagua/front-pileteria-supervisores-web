import 'package:flutter/material.dart';

import 'medicion_rules.dart';

/// Diagrama de colores (rojo / amarillo / verde) según el tipo de rango y los
/// umbrales tipeados.
class DiagramaRangos extends StatelessWidget {
  const DiagramaRangos({
    super.key,
    required this.tipoRango,
    required this.umbrales,
  });

  final String tipoRango;
  final Umbrales umbrales;

  @override
  Widget build(BuildContext context) {
    final rojoAmarillo = umbrales.rojoAmarillo;
    final amarilloVerde = umbrales.amarilloVerde;
    final verdeAmarillo = umbrales.verdeAmarillo;
    final amarilloRojo = umbrales.amarilloRojo;

    if (tipoRango == tipoRangoNinguno) {
      return Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
        ),
        alignment: Alignment.center,
        child: const Text(
          'Sin colores configurados',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    if (tipoRango == tipoRangoSoloMinimo) {
      return SizedBox(
        height: 50,
        child: Row(
          children: [
            _Segmento('ROJO', Colors.red, 1,
                rojoAmarillo.isNotEmpty ? '<$rojoAmarillo' : '<?'),
            const _Segmento('AMARILLO', Colors.orange, 1, ''),
            _Segmento('VERDE', Colors.green, 2,
                amarilloVerde.isNotEmpty ? '>$amarilloVerde' : '>?'),
          ],
        ),
      );
    }

    if (tipoRango == tipoRangoSoloMaximo) {
      return SizedBox(
        height: 50,
        child: Row(
          children: [
            _Segmento('VERDE', Colors.green, 2,
                verdeAmarillo.isNotEmpty ? '<$verdeAmarillo' : '<?'),
            const _Segmento('AMARILLO', Colors.orange, 1, ''),
            _Segmento('ROJO', Colors.red, 1,
                amarilloRojo.isNotEmpty ? '>$amarilloRojo' : '>?'),
          ],
        ),
      );
    }

    // Simétrico
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          _Segmento('ROJO', Colors.red, 1,
              rojoAmarillo.isNotEmpty ? '<$rojoAmarillo' : ''),
          const _Segmento('AMARILLO', Colors.orange, 1, ''),
          _Segmento(
            'VERDE',
            Colors.green,
            2,
            '${amarilloVerde.isNotEmpty ? amarilloVerde : "?"}-${verdeAmarillo.isNotEmpty ? verdeAmarillo : "?"}',
          ),
          const _Segmento('AMARILLO', Colors.orange, 1, ''),
          _Segmento('ROJO', Colors.red, 1,
              amarilloRojo.isNotEmpty ? '>$amarilloRojo' : ''),
        ],
      ),
    );
  }
}

class _Segmento extends StatelessWidget {
  const _Segmento(this.label, this.color, this.flex, this.valor);

  final String label;
  final Color color;
  final int flex;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          border: Border.all(color: color, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (valor.isNotEmpty)
              Text(
                valor,
                style: TextStyle(
                  fontSize: 8,
                  color: color.withValues(alpha: 0.8),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Campo de un umbral: punto de color, etiqueta y entrada numérica.
class UmbralField extends StatelessWidget {
  const UmbralField({
    super.key,
    required this.label,
    required this.controller,
    required this.color,
    required this.hint,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final Color color;
  final String hint;

  /// Avisa cada cambio para redibujar el diagrama.
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => onChanged(),
        ),
      ],
    );
  }
}

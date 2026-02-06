import 'package:flutter/material.dart';

/// Configuración de imágenes de fondo para el login.
///
/// Para agregar más imágenes al carrusel:
/// 1. Agrega la URL a la lista [loginBackgroundImages]
/// 2. Opcional: configura la velocidad del carrusel en [carouselAutoPlayInterval]
/// 3. Ajusta el overlay oscuro en [overlayOpacityStart] y [overlayOpacityEnd]
class LoginBackgroundConfig {
  /// Imágenes de fondo para el carrusel del login.
  /// Para desarrollo, usa la primera imagen. En producción, agrega más.
  static const List<String> loginBackgroundImages = [
    // Desarrollo: Imagen principal
    'https://media.gustagua.com/b8e94c3a-5576-4a9e-93c6-cb27bd9545e8/1770322914952_fg_1770322913056_6.jpg',

    // Agrega más imágenes aquí:
    // 'https://ejemplo.com/imagen2.jpg',
    // 'https://ejemplo.com/imagen3.jpg',
  ];

  /// Intervalo de cambio automático del carrusel (en segundos).
  /// Set a null para deshabilitar auto-play.
  static const Duration carouselAutoPlayInterval = Duration(seconds: 5);

  /// Opacidad del overlay oscuro al inicio (top).
  /// Rango: 0.0 (transparente) a 1.0 (opaco).
  static const double overlayOpacityStart = 0.3;

  /// Opacidad del overlay oscuro al final (bottom).
  static const double overlayOpacityEnd = 0.5;

  /// Opacidad del vignette effect (bordes oscurecidos).
  static const double vignetteOpacity = 0.3;

  /// Sigma de blur en el glassmorphism effect.
  static const double glassBlurSigma = 10.0;

  /// Opacidad del fondo de glass.
  static const double glassOpacity = 0.7;

  /// Radio de esquinas del glass panel.
  static const double glassBorderRadius = 24.0;

  /// Duración de la transición entre imágenes del carrusel.
  static const Duration carouselTransitionDuration = Duration(milliseconds: 800);

  /// Curve de animación para el carrusel.
  /// Usa: Curves.easeInOut, Curves.linear, Curves.easeOutQuad, etc.
  // ignore: prefer_const_declarations
  static final Curve carouselTransitionCurve = Curves.easeInOut;
}

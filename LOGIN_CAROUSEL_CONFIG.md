# Login Background Carousel - Configuración

## Descripción

El login de VPG Web (estilo Modern Glass) incluye soporte para un carrusel de imágenes de fondo. Las imágenes se configuran de forma centralizada en `lib/config/login_backgrounds.dart`.

## Características Actuales

- ✅ Glassmorphism effect (efecto vidrio esmerilado)
- ✅ Layout responsive: mobile (9:16) y desktop (16:9)
- ✅ Overlay oscuro automático para legibilidad
- ✅ Vignette effect para profundidad
- ✅ Soporte para múltiples imágenes (carrusel preparado)

## Cómo Agregar Imágenes

### 1. Agregar URLs al Array

Edita `lib/config/login_backgrounds.dart`:

```dart
static const List<String> loginBackgroundImages = [
  'https://media.gustagua.com/b8e94c3a-5576-4a9e-93c6-cb27bd9545e8/1770322914952_fg_1770322913056_6.jpg',
  // Agrega aquí:
  'https://ejemplo.com/imagen-2.jpg',
  'https://ejemplo.com/imagen-3.jpg',
];
```

### 2. Configurar Parámetros (Opcional)

```dart
// Velocidad de cambio automático (en segundos)
static const Duration carouselAutoPlayInterval = Duration(seconds: 5);

// Opacidad del overlay oscuro
static const double overlayOpacityStart = 0.3;  // Top
static const double overlayOpacityEnd = 0.5;    // Bottom

// Efecto de bordes oscurecidos
static const double vignetteOpacity = 0.3;

// Blur del efecto glass
static const double glassBlurSigma = 10.0;

// Duración de transición entre imágenes
static const Duration carouselTransitionDuration = Duration(milliseconds: 800);
```

## Implementación del Carrusel Completo

Cuando esté listo para implementar un carrusel automático con transiciones suaves, puedes usar `carousel_slider`:

### 1. Agregar dependencia a `pubspec.yaml`:

```yaml
dependencies:
  carousel_slider: ^4.2.1
```

### 2. Actualizar `_buildBackgroundCarousel()` en `login_view.dart`:

```dart
Widget _buildBackgroundCarousel(BuildContext context) {
  return Stack(
    children: [
      CarouselSlider(
        options: CarouselOptions(
          height: double.infinity,
          autoPlay: true,
          autoPlayInterval: LoginBackgroundConfig.carouselAutoPlayInterval,
          autoPlayAnimationDuration: LoginBackgroundConfig.carouselTransitionDuration,
          autoPlayCurve: LoginBackgroundConfig.carouselTransitionCurve,
          viewportFraction: 1.0,
        ),
        items: LoginBackgroundConfig.loginBackgroundImages.map((imageUrl) {
          return Builder(
            builder: (BuildContext context) {
              return Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return _buildFallbackGradient();
                },
              );
            },
          );
        }).toList(),
      ),
      // ... rest of overlays ...
    ],
  );
}
```

## Requisitos para Imágenes

- **Formato**: JPG, PNG
- **Tamaño recomendado**: 1920x1080px o superior
- **Proporción**: 16:9 (desktop) o 9:16 (mobile)
- **Optimización**: Comprimidas para web (< 500KB preferiblemente)
- **CORS**: Debe permitir acceso desde el dominio de VPG Web

## Estructura del Layout por Breakpoint

### Desktop (16:9)
```
┌─────────────────────────────────────────────┐
│ [BG CAROUSEL]  [OVERLAY]                    │
│                                              │
│  [LOGO]                    ┌──────────────┐ │
│  [TÍTULO]                  │  [GLASS      │ │
│  "Gestor de Piletería"     │   PANEL]     │ │
│                            │  - Email     │ │
│                            │  - Password  │ │
│                            │  - [Botón]   │ │
│                            └──────────────┘ │
└─────────────────────────────────────────────┘
```

### Mobile (9:16)
```
┌──────────────────┐
│  [BG CAROUSEL]   │
│  [OVERLAY]       │
│                  │
│  ┌────────────┐  │
│  │ [GLASS     │  │
│  │  PANEL]    │  │
│  │  - Logo    │  │
│  │  - Email   │  │
│  │  - Password│  │
│  │  - [Botón] │  │
│  └────────────┘  │
│                  │
└──────────────────┘
```

## Notas de Desarrollo

- Las imágenes se cargan desde URLs remotas (optimize el CDN)
- Si una imagen falla, se muestra un gradiente fallback automático
- El overlay oscuro mejora la legibilidad del formulario
- El vignette effect crea profundidad visual
- El glassmorphism funciona mejor con imágenes claras/con contraste

## Testing

Para probar en desarrollo:

```bash
cd apps/pileteria/gpg-web
flutter run -d chrome
# Observa cómo carga la imagen de fondo
# Cambia entre estilos (botón paleta) para ver diferencias
```

## TODOs Futuros

- [ ] Implementar carousel_slider para auto-play automático
- [ ] Agregar indicadores de página (dots) en mobile
- [ ] Soportar video de fondo (como fallback premium)
- [ ] Lazy-loading de imágenes para performance
- [ ] Caching local de imágenes frecuentes
- [ ] Diferentes overlays por hora del día (tema dinámico)

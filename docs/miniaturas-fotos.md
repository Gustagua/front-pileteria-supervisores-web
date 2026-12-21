# Miniaturas y portadas livianas (R2-12)

Qué hace la web y qué falta en Cloudflare para que baje el peso de la vista de supervisores.

## Qué se pide a cada tamaño

| Dónde | Qué carga |
|---|---|
| Foto grande del detalle de reporte | Original, calidad plena |
| Visor con zoom (diálogo) | Original, calidad plena |
| Tira de miniaturas del detalle y de la revisión | Miniatura (`thumbnail: true` en `SignedPhoto`) |
| Portada de `HotelCard` y de las piscinas en `hotel_detail_view.dart` | Miniatura |

Todo sale de `SignedPhoto`, que sigue pidiendo el link de lectura a `PhotoUrlService`. La miniatura se arma sobre ese link: misma ruta y misma consulta, con `/cdn-cgi/image/width=<ancho>,quality=80,fit=scale-down` delante de la ruta. El ancho sale del recuadro y la densidad de la pantalla, redondeado a 160, 320, 640 o 960 px.

## Para activarlo (fuera del repo)

1. Habilitar *Image Transformations* en la zona de Cloudflare de `media.gustagua.com` y `cdn.gustagua.com` (Cloudflare, *Images > Transformations*), con el origen en esa misma zona.
2. Confirmar que la respuesta de `/cdn-cgi/image/...` lleva las cabeceras CORS que hoy lleva el original: Flutter Web carga las imágenes con `fetch`.
3. Crear la variable de Actions (no secreto) `PHOTO_TRANSFORMATIONS=true` en el repo y desplegar.

Sin eso la web sigue igual que antes: apagado, pide el original. Con el flag encendido pero sin la zona preparada, cada miniatura falla una vez y cae al original.

## Costo

- Gratis: 5.000 transformaciones únicas por mes. Después, USD 0,50 por 1.000 (https://developers.cloudflare.com/images/pricing/).
- Una «única» es imagen de origen más parámetros; repetirla en el mismo mes no suma, y `quality` y `format` no cuentan.
- Por foto: 1 transformación en la tira y 1 o 2 en una portada (según el ancho del recuadro). Para pasar los 5.000 gratis hacen falta unas 2.500 a 5.000 fotos distintas vistas en un mes.
- Techo de costo razonable: 20.000 transformaciones únicas al mes son USD 7,50.

## A vigilar cuando exista el endpoint de lectura firmada (backend-supabase#44)

La miniatura se arma sobre el link firmado, y ese link cambia con cada firma. Si Cloudflare toma la consulta (la firma) como parte de la imagen de origen, cada renovación del link sería una transformación única nueva y el conteo subiría de golpe. Hay que medir el panel de Cloudflare el primer mes con el endpoint; si pasa, la salida es que el backend firme sobre la ruta sin consulta o que sirva las miniaturas desde un endpoint propio. Esa decisión es de Cristian (ver el archivo de pendientes del issue).

// Descarga de archivos desde el navegador.
//
// En la web usa `package:web` (`dart:js_interop`); fuera de ella (tests de la
// VM) queda un stub que no hace nada, para que la librería del navegador no
// impida compilar las vistas que exportan a Excel.
export 'file_download_stub.dart'
    if (dart.library.js_interop) 'file_download_web.dart';

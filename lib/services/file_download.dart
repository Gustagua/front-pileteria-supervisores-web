// Descarga de archivos desde el navegador.
//
// En la web usa `dart:html`; fuera de ella (tests de la VM) queda un stub que
// no hace nada, para que `dart:html` no impida compilar las vistas que
// exportan a Excel.
export 'file_download_stub.dart'
    if (dart.library.html) 'file_download_web.dart';

part of 'admin_scaffold.dart';

/// Desplazamiento horizontal para una tabla más ancha que su contenedor. Se
/// usa siempre (sin desplazamiento si cabe) para que el árbol no cambie al
/// cruzar el ancho mínimo y no se pierda el estado de las filas.
class _HorizontalScroll extends StatefulWidget {
  const _HorizontalScroll({required this.minWidth, required this.child});

  final double minWidth;
  final Widget child;

  @override
  State<_HorizontalScroll> createState() => _HorizontalScrollState();
}

class _HorizontalScrollState extends State<_HorizontalScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, widget.minWidth);
        return Scrollbar(
          controller: _controller,
          thumbVisibility: width > constraints.maxWidth,
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: width, child: widget.child),
          ),
        );
      },
    );
  }
}

/// Página de una sección: encabezado y contenido en un desplazamiento
/// vertical compartido. Si el alto alcanza, el contenido llena el resto y no
/// hay desplazamiento; si no (zoom del 400 % en una pantalla baja), el
/// contenido conserva un alto útil mínimo y se desplaza toda la página.
class _ScrollingPage extends StatefulWidget {
  const _ScrollingPage({
    required this.padding,
    required this.header,
    required this.body,
  });

  final double padding;

  /// Recibe la clave del buscador: al ser global, el buscador conserva su
  /// texto y su foco aunque el encabezado cambie de forma.
  final Widget Function(GlobalKey searchKey) header;
  final Widget body;

  /// Alto mínimo del contenido (encabezado de tabla y unas filas).
  static const double minBodyHeight = 240;

  @override
  State<_ScrollingPage> createState() => _ScrollingPageState();
}

class _ScrollingPageState extends State<_ScrollingPage> {
  final GlobalKey _searchKey = GlobalKey();
  final GlobalKey _headerKey = GlobalKey();
  double _headerHeight = 0;

  void _measureHeader() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _headerKey.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      if ((box.size.height - _headerHeight).abs() > 0.5) {
        setState(() => _headerHeight = box.size.height);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _measureHeader();
        final padding = widget.padding;
        final available = constraints.hasBoundedHeight
            ? constraints.maxHeight - 2 * padding - padding - _headerHeight
            : _ScrollingPage.minBodyHeight;
        final bodyHeight = math.max(_ScrollingPage.minBodyHeight, available);

        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KeyedSubtree(
                  key: _headerKey,
                  child: widget.header(_searchKey),
                ),
                SizedBox(height: padding),
                SizedBox(
                  width: double.infinity,
                  height: bodyHeight,
                  child: widget.body,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

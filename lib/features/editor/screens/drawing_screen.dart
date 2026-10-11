import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../../../core/storage/attachment_storage.dart';

enum PaperStyle { blank, ruled, grid, dots }

/// A point along a sketch stroke with color, thickness, and opacity.
class DrawingStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  final bool isEraser;

  DrawingStroke({
    required this.points,
    required this.color,
    required this.strokeWidth,
    this.isEraser = false,
  });
}

/// Fullscreen drawing and sketch canvas tool with pen, highlighter, eraser,
/// stroke width adjustment, color palette, paper backgrounds, and high-res PNG export.
class DrawingScreen extends StatefulWidget {
  const DrawingScreen({super.key});

  @override
  State<DrawingScreen> createState() => _DrawingScreenState();
}

class _DrawingScreenState extends State<DrawingScreen> {
  final GlobalKey _canvasKey = GlobalKey();
  final List<DrawingStroke> _strokes = [];
  final List<DrawingStroke> _undoneStrokes = [];

  PaperStyle _paperStyle = PaperStyle.blank;
  Color _selectedColor = Colors.black;
  double _strokeWidth = 4.0;
  bool _isHighlighter = false;
  bool _isEraser = false;
  bool _isSaving = false;

  final List<Color> _palette = const [
    Colors.black,
    Color(0xFFE53935), // Red
    Color(0xFF1E88E5), // Blue
    Color(0xFF43A047), // Green
    Color(0xFFFB8C00), // Orange
    Color(0xFF8E24AA), // Purple
    Color(0xFF00ACC1), // Cyan
    Color(0xFF5D4037), // Brown
  ];

  void _onPanStart(DragDownDetails details) {
    final RenderBox? box =
        _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final localPosition = box.globalToLocal(details.globalPosition);

    final color = _isEraser
        ? Colors.white
        : (_isHighlighter ? _selectedColor.withAlpha(90) : _selectedColor);

    final width = _isEraser
        ? _strokeWidth * 3
        : (_isHighlighter ? _strokeWidth * 2.5 : _strokeWidth);

    setState(() {
      _undoneStrokes.clear();
      _strokes.add(
        DrawingStroke(
          points: [localPosition],
          color: color,
          strokeWidth: width,
          isEraser: _isEraser,
        ),
      );
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final RenderBox? box =
        _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || _strokes.isEmpty) return;
    final localPosition = box.globalToLocal(details.globalPosition);

    setState(() {
      _strokes.last.points.add(localPosition);
    });
  }

  void _undo() {
    if (_strokes.isNotEmpty) {
      setState(() {
        _undoneStrokes.add(_strokes.removeLast());
      });
    }
  }

  void _redo() {
    if (_undoneStrokes.isNotEmpty) {
      setState(() {
        _strokes.add(_undoneStrokes.removeLast());
      });
    }
  }

  void _clearCanvas() {
    if (_strokes.isEmpty) return;
    setState(() {
      _undoneStrokes.addAll(_strokes);
      _strokes.clear();
    });
  }

  Future<void> _saveDrawing() async {
    if (_strokes.isEmpty) {
      Navigator.of(context).pop();
      return;
    }

    setState(() => _isSaving = true);

    try {
      final boundary =
          _canvasKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image image = await boundary.toImage(pixelRatio: 2.0);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (byteData == null) return;

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final filename = await AttachmentStorage.instance.saveBytes(
        pngBytes,
        '.png',
      );
      final file = await AttachmentStorage.instance.getFile(filename);

      if (mounted) {
        Navigator.of(
          context,
        ).pop({'file': file, 'filename': filename, 'bytes': pngBytes});
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save sketch: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _selectPaperStyle() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Notebook Paper Template',
                style: Theme.of(
                  ctx,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.crop_portrait_rounded),
                title: const Text('Plain White'),
                subtitle: const Text(
                  'Clean blank canvas for freeform sketching',
                ),
                trailing: _paperStyle == PaperStyle.blank
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () {
                  setState(() => _paperStyle = PaperStyle.blank);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: const Icon(Icons.table_rows_rounded),
                title: const Text('Ruled Lines'),
                subtitle: const Text(
                  'Notebook lined paper for handwriting & notes',
                ),
                trailing: _paperStyle == PaperStyle.ruled
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () {
                  setState(() => _paperStyle = PaperStyle.ruled);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: const Icon(Icons.grid_4x4_rounded),
                title: const Text('Grid / Graph Paper'),
                subtitle: const Text(
                  'Grid squares for charts, math & diagrams',
                ),
                trailing: _paperStyle == PaperStyle.grid
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () {
                  setState(() => _paperStyle = PaperStyle.grid);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: const Icon(Icons.scatter_plot_rounded),
                title: const Text('Dot Grid'),
                subtitle: const Text(
                  'Subtle bullet journal dots for layout guidance',
                ),
                trailing: _paperStyle == PaperStyle.dots
                    ? const Icon(Icons.check, color: Colors.blue)
                    : null,
                onTap: () {
                  setState(() => _paperStyle = PaperStyle.dots);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFFAFAFA),
      appBar: AppBar(
        title: const Text('Sketch & Draw'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.grid_on_rounded),
            tooltip: 'Paper Template',
            onPressed: _selectPaperStyle,
          ),
          IconButton(
            icon: const Icon(Icons.undo_rounded),
            tooltip: 'Undo',
            onPressed: _strokes.isNotEmpty ? _undo : null,
          ),
          IconButton(
            icon: const Icon(Icons.redo_rounded),
            tooltip: 'Redo',
            onPressed: _undoneStrokes.isNotEmpty ? _redo : null,
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'Clear Canvas',
            onPressed: _strokes.isNotEmpty ? _clearCanvas : null,
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: _isSaving ? null : _saveDrawing,
            icon: _isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded),
            label: const Text('Save'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          // Canvas drawing area
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(20),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: RepaintBoundary(
                  key: _canvasKey,
                  child: GestureDetector(
                    onPanDown: _onPanStart,
                    onPanUpdate: _onPanUpdate,
                    child: CustomPaint(
                      painter: _DrawingCanvasPainter(
                        strokes: _strokes,
                        paperStyle: _paperStyle,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Drawing controls toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 4,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tool type selectors & Stroke thickness
                  Row(
                    children: [
                      // Pen tool
                      ChoiceChip(
                        label: const Row(
                          children: [
                            Icon(Icons.edit_rounded, size: 16),
                            SizedBox(width: 4),
                            Text('Pen'),
                          ],
                        ),
                        selected: !_isHighlighter && !_isEraser,
                        onSelected: (val) {
                          if (val) {
                            setState(() {
                              _isHighlighter = false;
                              _isEraser = false;
                            });
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      // Highlighter tool
                      ChoiceChip(
                        label: const Row(
                          children: [
                            Icon(Icons.brush_rounded, size: 16),
                            SizedBox(width: 4),
                            Text('Highlighter'),
                          ],
                        ),
                        selected: _isHighlighter,
                        onSelected: (val) {
                          setState(() {
                            _isHighlighter = val;
                            if (val) _isEraser = false;
                          });
                        },
                      ),
                      const SizedBox(width: 8),
                      // Eraser tool
                      ChoiceChip(
                        label: const Row(
                          children: [
                            Icon(Icons.cleaning_services_rounded, size: 16),
                            SizedBox(width: 4),
                            Text('Eraser'),
                          ],
                        ),
                        selected: _isEraser,
                        onSelected: (val) {
                          setState(() {
                            _isEraser = val;
                            if (val) _isHighlighter = false;
                          });
                        },
                      ),
                      const Spacer(),
                      // Stroke thickness slider preview
                      Text(
                        'Size: ${_strokeWidth.toInt()}',
                        style: theme.textTheme.labelMedium,
                      ),
                      SizedBox(
                        width: 90,
                        child: Slider(
                          value: _strokeWidth,
                          min: 2.0,
                          max: 18.0,
                          onChanged: (val) =>
                              setState(() => _strokeWidth = val),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Color swatches (only when not eraser)
                  if (!_isEraser)
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _palette.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final color = _palette[index];
                          final isSelected = _selectedColor == color;
                          return GestureDetector(
                            onTap: () => setState(() => _selectedColor = color),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? theme.colorScheme.primary
                                      : Colors.grey.shade300,
                                  width: isSelected ? 3 : 1,
                                ),
                              ),
                              child: isSelected
                                  ? Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: color.computeLuminance() > 0.5
                                          ? Colors.black
                                          : Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawingCanvasPainter extends CustomPainter {
  final List<DrawingStroke> strokes;
  final PaperStyle paperStyle;

  _DrawingCanvasPainter({
    required this.strokes,
    this.paperStyle = PaperStyle.blank,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw notebook paper template backgrounds (Samsung Notes & OneNote style)
    if (paperStyle == PaperStyle.ruled) {
      final linePaint = Paint()
        ..color = const Color(0xFFD6E4FF)
        ..strokeWidth = 1.0;
      const double spacing = 32.0;
      for (double y = spacing; y < size.height; y += spacing) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
      }
    } else if (paperStyle == PaperStyle.grid) {
      final gridPaint = Paint()
        ..color = const Color(0xFFE2E8F0)
        ..strokeWidth = 0.8;
      const double spacing = 24.0;
      for (double x = spacing; x < size.width; x += spacing) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = spacing; y < size.height; y += spacing) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    } else if (paperStyle == PaperStyle.dots) {
      final dotPaint = Paint()
        ..color = const Color(0xFF94A3B8)
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      const double spacing = 24.0;
      for (double x = spacing; x < size.width; x += spacing) {
        for (double y = spacing; y < size.height; y += spacing) {
          canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
        }
      }
    }

    // 2. Draw user sketch strokes
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.strokeWidth
        ..style = PaintingStyle.stroke;

      if (stroke.points.length == 1) {
        canvas.drawCircle(
          stroke.points.first,
          stroke.strokeWidth / 2,
          Paint()..color = stroke.color,
        );
      } else {
        final path = Path();
        path.moveTo(stroke.points.first.dx, stroke.points.first.dy);
        for (int i = 1; i < stroke.points.length; i++) {
          path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
        }
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DrawingCanvasPainter oldDelegate) => true;
}

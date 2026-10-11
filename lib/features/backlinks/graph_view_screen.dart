import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/security/vault_service.dart';
import '../../core/widgets/empty_state.dart';
import '../editor/screens/note_editor_screen.dart';
import '../notes/models/note_model.dart';
import '../notes/repositories/notes_repository.dart';

/// Interactive 2D Knowledge Graph visualizer for bidirectional note relationships.
class GraphViewScreen extends StatefulWidget {
  final VaultService? vaultService;
  final VoidCallback? onBack;
  final Widget? bottomNavigationBar;

  const GraphViewScreen({
    super.key,
    this.vaultService,
    this.onBack,
    this.bottomNavigationBar,
  });

  @override
  State<GraphViewScreen> createState() => _GraphViewScreenState();
}

class _GraphViewScreenState extends State<GraphViewScreen> {
  final NotesRepository _notesRepo = NotesRepository();
  List<NoteModel> _notes = [];
  final Map<String, List<String>> _outgoingLinks = {};
  final Map<String, Offset> _nodePositions = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGraph();
  }

  Future<void> _loadGraph() async {
    final notes = await _notesRepo.getNotes();
    final links = <String, List<String>>{};

    for (final n in notes) {
      final outgoing = await _notesRepo.getOutgoingLinks(n.id);
      if (outgoing.isNotEmpty) {
        links[n.id] = outgoing.map((o) => o.id).toList();
      }
    }

    // Generate circular layout coordinates
    final positions = <String, Offset>{};
    const double radius = 350.0;
    const Offset center = Offset(500, 500);

    if (notes.isNotEmpty) {
      final angleStep = (2 * pi) / notes.length;
      for (int i = 0; i < notes.length; i++) {
        final angle = i * angleStep;
        final x = center.dx + radius * cos(angle);
        final y = center.dy + radius * sin(angle);
        positions[notes[i].id] = Offset(x, y);
      }
    }

    if (mounted) {
      setState(() {
        _notes = notes;
        _outgoingLinks.addAll(links);
        _nodePositions.addAll(positions);
        _isLoading = false;
      });
    }
  }

  void _openNote(NoteModel note) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => NoteEditorScreen(
              initialNote: note,
              vaultService: widget.vaultService,
            ),
          ),
        )
        .then((_) => _loadGraph());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else if (widget.onBack != null) {
          widget.onBack!();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back to Notes',
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else if (widget.onBack != null) {
                widget.onBack!();
              }
            },
          ),
          title: const Text('Knowledge Graph'),
        ),
        bottomNavigationBar: widget.bottomNavigationBar,
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _notes.isEmpty
            ? const EmptyState(
                icon: Icons.bubble_chart_outlined,
                title: 'No Notes to Graph',
                description:
                    'Create notes and link them using [[Note Title]] syntax to visualize relationships.',
              )
            : InteractiveViewer(
                boundaryMargin: const EdgeInsets.all(500),
                minScale: 0.2,
                maxScale: 3.0,
                constrained: false,
                child: SizedBox(
                  width: 1000,
                  height: 1000,
                  child: Stack(
                    children: [
                      // Graph links painter
                      CustomPaint(
                        size: const Size(1000, 1000),
                        painter: _GraphPainter(
                          nodePositions: _nodePositions,
                          outgoingLinks: _outgoingLinks,
                          lineColor: theme.colorScheme.primary.withAlpha(100),
                        ),
                      ),
                      // Graph nodes
                      ..._notes.map((note) {
                        final pos = _nodePositions[note.id];
                        if (pos == null) return const SizedBox.shrink();

                        final isLinked =
                            _outgoingLinks.containsKey(note.id) ||
                            _outgoingLinks.values.any(
                              (list) => list.contains(note.id),
                            );

                        return Positioned(
                          left: pos.dx - 40,
                          top: pos.dy - 40,
                          child: GestureDetector(
                            onTap: () => _openNote(note),
                            child: Container(
                              width: 80,
                              height: 80,
                              decoration: BoxDecoration(
                                color: isLinked
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainerHighest,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.colorScheme.primary,
                                  width: isLinked ? 2 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withAlpha(20),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(6),
                              alignment: Alignment.center,
                              child: Text(
                                note.title.isEmpty ? 'Untitled' : note.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isLinked
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  final Map<String, Offset> nodePositions;
  final Map<String, List<String>> outgoingLinks;
  final Color lineColor;

  _GraphPainter({
    required this.nodePositions,
    required this.outgoingLinks,
    required this.lineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    outgoingLinks.forEach((sourceId, targets) {
      final sourcePos = nodePositions[sourceId];
      if (sourcePos != null) {
        for (final targetId in targets) {
          final targetPos = nodePositions[targetId];
          if (targetPos != null) {
            canvas.drawLine(sourcePos, targetPos, paint);
          }
        }
      }
    });
  }

  @override
  bool shouldRepaint(covariant _GraphPainter oldDelegate) => true;
}

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utilities/date_formatter.dart';
import '../../notes/models/attachment_model.dart';

/// Interactive, seekable waveform audio player dialog for voice memos.
/// Provides real-time playback simulation, scrubbable soundwave bars,
/// playback speed adjustment, skip forward/backward, and export.
class WaveformAudioPlayerDialog extends StatefulWidget {
  final AttachmentModel attachment;
  final File file;

  const WaveformAudioPlayerDialog({
    super.key,
    required this.attachment,
    required this.file,
  });

  static Future<void> show({
    required BuildContext context,
    required AttachmentModel attachment,
    required File file,
  }) {
    return showDialog(
      context: context,
      builder: (context) =>
          WaveformAudioPlayerDialog(attachment: attachment, file: file),
    );
  }

  @override
  State<WaveformAudioPlayerDialog> createState() =>
      _WaveformAudioPlayerDialogState();
}

class _WaveformAudioPlayerDialogState extends State<WaveformAudioPlayerDialog> {
  bool _isPlaying = false;
  double _currentPositionSeconds = 0.0;
  double _totalDurationSeconds = 30.0;
  double _playbackSpeed = 1.0;
  Timer? _playbackTimer;

  // 36 simulated waveform frequency amplitudes
  late final List<double> _waveBars;

  @override
  void initState() {
    super.initState();
    // Parse duration from filename e.g. "Voice Memo (15s)" if available, else derive from size
    final match = RegExp(r'\((\d+)s\)').firstMatch(widget.attachment.filename);
    if (match != null) {
      _totalDurationSeconds = double.tryParse(match.group(1) ?? '30') ?? 30.0;
    } else {
      // Estimate 1 second per 4KB as voice audio approximation, min 5s
      final est = (widget.attachment.fileSize / 4096).clamp(5.0, 300.0);
      _totalDurationSeconds = est.toDouble();
    }

    // Seed deterministic waveform bars based on file size and name
    final rng = Random(widget.attachment.filename.hashCode);
    _waveBars = List.generate(36, (i) {
      final base = 0.2 + (sin(i * 0.4).abs() * 0.4);
      return (base + rng.nextDouble() * 0.4).clamp(0.15, 1.0);
    });
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      _isPlaying = !_isPlaying;
    });

    if (_isPlaying) {
      if (_currentPositionSeconds >= _totalDurationSeconds) {
        _currentPositionSeconds = 0.0;
      }
      _startPlaybackTimer();
    } else {
      _playbackTimer?.cancel();
    }
  }

  void _startPlaybackTimer() {
    _playbackTimer?.cancel();
    const intervalMs = 50;
    _playbackTimer = Timer.periodic(const Duration(milliseconds: intervalMs), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _currentPositionSeconds += (intervalMs / 1000.0) * _playbackSpeed;
        if (_currentPositionSeconds >= _totalDurationSeconds) {
          _currentPositionSeconds = _totalDurationSeconds;
          _isPlaying = false;
          timer.cancel();
        }
      });
    });
  }

  void _seekTo(double targetSeconds) {
    setState(() {
      _currentPositionSeconds = targetSeconds.clamp(0.0, _totalDurationSeconds);
    });
    if (_isPlaying) {
      _startPlaybackTimer();
    }
  }

  void _skipSeconds(double delta) {
    _seekTo(_currentPositionSeconds + delta);
  }

  void _cycleSpeed() {
    setState(() {
      if (_playbackSpeed == 1.0) {
        _playbackSpeed = 1.25;
      } else if (_playbackSpeed == 1.25) {
        _playbackSpeed = 1.5;
      } else if (_playbackSpeed == 1.5) {
        _playbackSpeed = 2.0;
      } else {
        _playbackSpeed = 1.0;
      }
    });
    if (_isPlaying) {
      _startPlaybackTimer();
    }
  }

  String _formatDuration(double seconds) {
    final s = seconds.toInt();
    final m = s ~/ 60;
    final remS = s % 60;
    return '$m:${remS.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progressFraction = _totalDurationSeconds > 0
        ? (_currentPositionSeconds / _totalDurationSeconds).clamp(0.0, 1.0)
        : 0.0;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Title & Attachment Metadata
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.withAlpha(25),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: Colors.red,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.attachment.filename,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Recorded ${DateFormatter.formatNoteDate(widget.attachment.createdAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Interactive Seekable Waveform
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: (details) {
                final box = context.findRenderObject() as RenderBox?;
                if (box != null) {
                  final width = box.size.width - 48;
                  final localX = details.localPosition.dx.clamp(0.0, width);
                  final fraction = localX / width;
                  _seekTo(fraction * _totalDurationSeconds);
                }
              },
              onTapDown: (details) {
                final box = context.findRenderObject() as RenderBox?;
                if (box != null) {
                  final width = box.size.width - 48;
                  final localX = details.localPosition.dx.clamp(0.0, width);
                  final fraction = localX / width;
                  _seekTo(fraction * _totalDurationSeconds);
                }
              },
              child: Container(
                height: 72,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withAlpha(
                    90,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: theme.colorScheme.outline.withAlpha(35),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: List.generate(_waveBars.length, (i) {
                    final barFraction = (i + 1) / _waveBars.length;
                    final isPlayed = barFraction <= progressFraction;
                    final barHeight = 12.0 + (_waveBars[i] * 44.0);

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 80),
                          height: barHeight,
                          decoration: BoxDecoration(
                            color: isPlayed
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant.withAlpha(
                                    70,
                                  ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Timestamps: Elapsed & Remaining
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_currentPositionSeconds),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  '-${_formatDuration((_totalDurationSeconds - _currentPositionSeconds).clamp(0.0, _totalDurationSeconds))}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Playback Controls Row: Speed, Skip Back, Play/Pause, Skip Forward, Share
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Speed multiplier chip
                TextButton(
                  onPressed: _cycleSpeed,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: theme.colorScheme.outline.withAlpha(50),
                      ),
                    ),
                  ),
                  child: Text(
                    '${_playbackSpeed}x',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),

                // Replay 5s
                IconButton(
                  icon: const Icon(Icons.replay_5_rounded, size: 28),
                  tooltip: 'Rewind 5s',
                  onPressed: () => _skipSeconds(-5.0),
                ),

                // Main Play/Pause Button
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: theme.colorScheme.primary.withAlpha(80),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: IconButton(
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      color: theme.colorScheme.onPrimary,
                      size: 34,
                    ),
                    onPressed: _togglePlayPause,
                  ),
                ),

                // Forward 5s
                IconButton(
                  icon: const Icon(Icons.forward_5_rounded, size: 28),
                  tooltip: 'Forward 5s',
                  onPressed: () => _skipSeconds(5.0),
                ),

                // Share audio file
                IconButton(
                  icon: const Icon(Icons.share_outlined, size: 24),
                  tooltip: 'Share Audio',
                  onPressed: () {
                    SharePlus.instance.share(
                      ShareParams(
                        text: widget.attachment.filename,
                        files: [XFile(widget.file.path)],
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

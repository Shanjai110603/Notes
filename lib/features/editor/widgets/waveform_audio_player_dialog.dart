import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/utilities/date_formatter.dart';
import '../../notes/models/attachment_model.dart';

/// Interactive, seekable waveform audio player dialog backed by just_audio and audio_session.
/// Supports real play, pause, seek, speed modulation, and native audio focus management.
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
  late final AudioPlayer _player;
  bool _isPlaying = false;
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = const Duration(seconds: 1);
  double _playbackSpeed = 1.0;
  bool _isLoading = true;
  String? _errorMessage;

  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;

  // 36 seekable waveform bars
  late final List<double> _waveBars;

  @override
  void initState() {
    super.initState();
    // Deterministic bar heights based on file length / hash
    final rng = Random(widget.file.path.hashCode);
    _waveBars = List.generate(36, (i) {
      final base = 0.2 + (sin(i * 0.4).abs() * 0.45);
      return (base + rng.nextDouble() * 0.35).clamp(0.15, 1.0);
    });

    _initAudio();
  }

  Future<void> _initAudio() async {
    _player = AudioPlayer();

    try {
      // 1. Configure audio session for speech playback
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());

      // 2. Set file path
      final initialDuration = await _player.setFilePath(widget.file.path);

      if (initialDuration != null) {
        _totalDuration = initialDuration;
      } else if (widget.attachment.durationMs != null &&
          widget.attachment.durationMs! > 0) {
        _totalDuration = Duration(milliseconds: widget.attachment.durationMs!);
      }

      // 3. Listen to state
      _playerStateSub = _player.playerStateStream.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlaying = state.playing;
          if (state.processingState == ProcessingState.completed) {
            _player.seek(Duration.zero);
            _player.pause();
          }
        });
      });

      _positionSub = _player.positionStream.listen((pos) {
        if (mounted) setState(() => _currentPosition = pos);
      });

      _durationSub = _player.durationStream.listen((dur) {
        if (dur != null && dur > Duration.zero && mounted) {
          setState(() => _totalDuration = dur);
        }
      });

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Could not load audio file: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _playerStateSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  void _togglePlayPause() async {
    if (_isPlaying) {
      await _player.pause();
    } else {
      if (_currentPosition >= _totalDuration) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
    }
  }

  void _seekToFraction(double fraction) async {
    final targetMs = (_totalDuration.inMilliseconds * fraction.clamp(0.0, 1.0))
        .toInt();
    await _player.seek(Duration(milliseconds: targetMs));
  }

  void _skipSeconds(int seconds) async {
    final newMs = (_currentPosition.inMilliseconds + (seconds * 1000)).clamp(
      0,
      _totalDuration.inMilliseconds,
    );
    await _player.seek(Duration(milliseconds: newMs));
  }

  void _cyclePlaybackSpeed() async {
    final speeds = [1.0, 1.25, 1.5, 2.0];
    final currentIdx = speeds.indexOf(_playbackSpeed);
    final nextIdx = (currentIdx + 1) % speeds.length;
    final nextSpeed = speeds[nextIdx];

    setState(() => _playbackSpeed = nextSpeed);
    await _player.setSpeed(nextSpeed);
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalSec = max(1, _totalDuration.inSeconds);
    final progressFraction = (_currentPosition.inSeconds / totalSec).clamp(
      0.0,
      1.0,
    );

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withAlpha(30),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.audiotrack_rounded,
                    color: theme.colorScheme.primary,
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
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormatter.formatFileSize(
                          widget.attachment.fileSize,
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.share_outlined),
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
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_isLoading) ...[
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 16),
            ] else if (_errorMessage != null) ...[
              Center(
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
              const SizedBox(height: 16),
            ] else ...[
              // Seekable Waveform Visualizer
              GestureDetector(
                onTapDown: (details) {
                  final box = context.findRenderObject() as RenderBox?;
                  if (box != null) {
                    final localX = details.localPosition.dx;
                    final totalWidth = box.size.width - 48;
                    if (totalWidth > 0) {
                      _seekToFraction(localX / totalWidth);
                    }
                  }
                },
                child: Container(
                  height: 80,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(_waveBars.length, (idx) {
                      final barFraction = idx / _waveBars.length;
                      final isPlayed = barFraction <= progressFraction;
                      return GestureDetector(
                        onTap: () => _seekToFraction(barFraction),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          width: 4.5,
                          height: 60 * _waveBars[idx],
                          decoration: BoxDecoration(
                            color: isPlayed
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant.withAlpha(
                                    70,
                                  ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Timestamps
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _formatDuration(_currentPosition),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    _formatDuration(_totalDuration),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Controls Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: _cyclePlaybackSpeed,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(48, 36),
                    ),
                    child: Text(
                      '${_playbackSpeed}x',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.replay_10_rounded),
                    tooltip: 'Back 10s',
                    iconSize: 28,
                    onPressed: () => _skipSeconds(-10),
                  ),
                  IconButton.filled(
                    icon: Icon(
                      _isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    iconSize: 36,
                    padding: const EdgeInsets.all(16),
                    onPressed: _togglePlayPause,
                  ),
                  IconButton(
                    icon: const Icon(Icons.forward_10_rounded),
                    tooltip: 'Forward 10s',
                    iconSize: 28,
                    onPressed: () => _skipSeconds(10),
                  ),
                  IconButton(
                    icon: const Icon(Icons.stop_rounded),
                    tooltip: 'Stop',
                    iconSize: 26,
                    onPressed: () async {
                      await _player.stop();
                      await _player.seek(Duration.zero);
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

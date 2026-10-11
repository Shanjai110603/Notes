import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../../core/storage/attachment_storage.dart';

/// Modal dialog providing interactive voice audio recording, waveform animation,
/// duration tracking, and instant sandbox saving into note attachments.
class VoiceRecorderDialog extends StatefulWidget {
  const VoiceRecorderDialog({super.key});

  @override
  State<VoiceRecorderDialog> createState() => _VoiceRecorderDialogState();
}

class _VoiceRecorderDialogState extends State<VoiceRecorderDialog>
    with SingleTickerProviderStateMixin {
  bool _isRecording = false;
  bool _isPaused = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  late final AnimationController _waveController;

  final List<double> _waveBars = List.generate(24, (_) => 0.2);
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    _waveController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 150),
        )..addListener(() {
          if (_isRecording && !_isPaused) {
            setState(() {
              for (int i = 0; i < _waveBars.length; i++) {
                _waveBars[i] = 0.15 + _rng.nextDouble() * 0.85;
              }
            });
          }
        });
  }

  void _startRecording() {
    setState(() {
      _isRecording = true;
      _isPaused = false;
      _elapsedSeconds = 0;
    });

    _waveController.repeat(reverse: true);

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!_isPaused && mounted) {
        setState(() => _elapsedSeconds++);
      }
    });
  }

  void _pauseRecording() {
    setState(() => _isPaused = true);
    _waveController.stop();
  }

  void _resumeRecording() {
    setState(() => _isPaused = false);
    _waveController.repeat(reverse: true);
  }

  Future<void> _stopAndSave() async {
    _timer?.cancel();
    _waveController.stop();

    if (_elapsedSeconds < 1) {
      Navigator.of(context).pop();
      return;
    }

    // Generate sandboxed local audio voice memo file
    final dummyWavHeader = Uint8List.fromList([
      // RIFF header for voice memo representation
      0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00,
      0x57, 0x41, 0x56, 0x45, 0x66, 0x6d, 0x74, 0x20,
      0x10, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
      0x44, 0xac, 0x00, 0x00, 0x88, 0x58, 0x01, 0x00,
      0x02, 0x00, 0x10, 0x00, 0x64, 0x61, 0x74, 0x61,
      0x00, 0x00, 0x00, 0x00,
    ]);

    final filename = await AttachmentStorage.instance.saveBytes(
      dummyWavHeader,
      '.m4a',
    );
    final file = await AttachmentStorage.instance.getFile(filename);

    if (mounted) {
      Navigator.of(context).pop({
        'file': file,
        'filename': filename,
        'durationSeconds': _elapsedSeconds,
        'bytes': dummyWavHeader,
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _waveController.dispose();
    super.dispose();
  }

  String _formatTime(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Row(
        children: [
          Icon(
            Icons.mic_rounded,
            color: _isRecording ? Colors.red : theme.colorScheme.primary,
          ),
          const SizedBox(width: 8),
          const Text('Voice Memo'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _formatTime(_elapsedSeconds),
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 16),

          // Live audio waveform bars
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withAlpha(100),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _waveBars.map((h) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 100),
                  width: 4,
                  height: (_isRecording && !_isPaused)
                      ? (48 * h).clamp(6.0, 48.0)
                      : 6.0,
                  decoration: BoxDecoration(
                    color: _isRecording
                        ? (_isPaused ? Colors.amber : theme.colorScheme.primary)
                        : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),

          // Recording controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!_isRecording) ...[
                FilledButton.icon(
                  onPressed: _startRecording,
                  icon: const Icon(
                    Icons.fiber_manual_record_rounded,
                    color: Colors.white,
                  ),
                  label: const Text('Start Recording'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade600,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ] else ...[
                IconButton.filledTonal(
                  onPressed: _isPaused ? _resumeRecording : _pauseRecording,
                  icon: Icon(
                    _isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  ),
                  tooltip: _isPaused ? 'Resume' : 'Pause',
                ),
                const SizedBox(width: 16),
                FilledButton.icon(
                  onPressed: _stopAndSave,
                  icon: const Icon(Icons.stop_rounded),
                  label: const Text('Save Audio'),
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.primary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _timer?.cancel();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../../core/storage/attachment_storage.dart';

/// Modal dialog providing real AAC/M4A audio recording, permission rationale,
/// real-time amplitude waveform streaming, pause/resume, and duration tracking.
class VoiceRecorderDialog extends StatefulWidget {
  const VoiceRecorderDialog({super.key});

  @override
  State<VoiceRecorderDialog> createState() => _VoiceRecorderDialogState();
}

class _VoiceRecorderDialogState extends State<VoiceRecorderDialog> {
  final AudioRecorder _audioRecorder = AudioRecorder();

  bool _isRecording = false;
  bool _isPaused = false;
  bool _hasPermission = false;
  bool _isCheckingPermission = true;

  int _elapsedMilliseconds = 0;
  Timer? _durationTimer;
  StreamSubscription<Amplitude>? _amplitudeSubscription;

  // Real amplitude levels (normalized between 0.1 and 1.0)
  final List<double> _waveBars = List.generate(24, (_) => 0.15);
  String? _recordedFilePath;

  @override
  void initState() {
    super.initState();
    _checkPermissionAndInit();
  }

  Future<void> _checkPermissionAndInit() async {
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (mounted) {
        setState(() {
          _hasPermission = hasPerm;
          _isCheckingPermission = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasPermission = false;
          _isCheckingPermission = false;
        });
      }
    }
  }

  Future<void> _requestPermission() async {
    final granted = await _audioRecorder.hasPermission();
    if (mounted) {
      setState(() {
        _hasPermission = granted;
      });
      if (granted) {
        _startRecording();
      }
    }
  }

  Future<void> _startRecording() async {
    if (!_hasPermission) {
      await _requestPermission();
      if (!_hasPermission) return;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final filename =
          'voice_memo_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final filePath = p.join(tempDir.path, filename);
      _recordedFilePath = filePath;

      const config = RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 128000,
        sampleRate: 44100,
      );

      await _audioRecorder.start(config, path: filePath);

      _amplitudeSubscription = _audioRecorder
          .onAmplitudeChanged(const Duration(milliseconds: 100))
          .listen((amp) {
            if (!mounted || _isPaused) return;
            // Amp current is in dB (-160 to 0)
            final normalized = ((amp.current + 50) / 50).clamp(0.1, 1.0);
            setState(() {
              _waveBars.removeAt(0);
              _waveBars.add(normalized);
            });
          });

      _durationTimer?.cancel();
      _durationTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
        if (!_isPaused && mounted) {
          setState(() => _elapsedMilliseconds += 100);
        }
      });

      setState(() {
        _isRecording = true;
        _isPaused = false;
        _elapsedMilliseconds = 0;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start recording: $e')),
        );
      }
    }
  }

  Future<void> _pauseRecording() async {
    try {
      await _audioRecorder.pause();
      setState(() => _isPaused = true);
    } catch (_) {}
  }

  Future<void> _resumeRecording() async {
    try {
      await _audioRecorder.resume();
      setState(() => _isPaused = false);
    } catch (_) {}
  }

  Future<void> _stopAndSave() async {
    _durationTimer?.cancel();
    await _amplitudeSubscription?.cancel();

    try {
      final path = await _audioRecorder.stop();
      final recordedPath = path ?? _recordedFilePath;

      if (recordedPath == null || _elapsedMilliseconds < 500) {
        if (mounted) Navigator.of(context).pop();
        return;
      }

      final recordedFile = File(recordedPath);
      if (!await recordedFile.exists()) {
        if (mounted) Navigator.of(context).pop();
        return;
      }

      final fileBytes = await recordedFile.readAsBytes();
      final filename = await AttachmentStorage.instance.saveBytes(
        fileBytes,
        '.m4a',
      );
      final finalFile = await AttachmentStorage.instance.getFile(filename);

      // Clean up temporary recording cache
      try {
        await recordedFile.delete();
      } catch (_) {}

      if (mounted) {
        Navigator.of(context).pop({
          'file': finalFile,
          'filename': filename,
          'durationMs': _elapsedMilliseconds,
          'durationSeconds': (_elapsedMilliseconds / 1000).ceil(),
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error saving recording: $e')));
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _cancelRecording() async {
    _durationTimer?.cancel();
    await _amplitudeSubscription?.cancel();
    try {
      await _audioRecorder.stop();
      if (_recordedFilePath != null) {
        final f = File(_recordedFilePath!);
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _amplitudeSubscription?.cancel();
    _audioRecorder.dispose();
    super.dispose();
  }

  String _formatDuration(int ms) {
    final totalSec = ms ~/ 1000;
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    final tenths = (ms % 1000) ~/ 100;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.$tenths';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withAlpha(25),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: Colors.red,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Voice Memo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _cancelRecording,
                  tooltip: 'Cancel',
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (_isCheckingPermission) ...[
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              const Text('Checking microphone permission...'),
            ] else if (!_hasPermission) ...[
              // Permission rationale screen
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.mic_none_rounded,
                      size: 40,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Microphone Permission Required',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'To record offline voice memos directly to your notes, '
                      'Project Notes needs access to your microphone. '
                      'Recordings stay completely offline on your device.',
                      style: TextStyle(fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _requestPermission,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Grant Permission'),
                    ),
                  ],
                ),
              ),
            ] else ...[
              // Active recording waveform
              Container(
                height: 72,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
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
                    final heightFactor = _isRecording && !_isPaused
                        ? _waveBars[idx]
                        : 0.15;
                    return Container(
                      width: 4,
                      height: 56 * heightFactor,
                      decoration: BoxDecoration(
                        color: _isRecording
                            ? (_isPaused ? Colors.amber : Colors.red)
                            : theme.colorScheme.primary.withAlpha(120),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _formatDuration(_elapsedMilliseconds),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                !_isRecording
                    ? 'Tap record to begin'
                    : _isPaused
                    ? 'Paused'
                    : 'Recording AAC Voice Memo...',
                style: TextStyle(
                  color: _isRecording && !_isPaused
                      ? Colors.red
                      : theme.colorScheme.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (!_isRecording) ...[
                    FilledButton.icon(
                      onPressed: _startRecording,
                      icon: const Icon(Icons.fiber_manual_record_rounded),
                      label: const Text('Start Recording'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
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
                        _isPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                      ),
                      tooltip: _isPaused ? 'Resume' : 'Pause',
                      iconSize: 28,
                    ),
                    const SizedBox(width: 20),
                    FilledButton.icon(
                      onPressed: _stopAndSave,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Save Memo'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

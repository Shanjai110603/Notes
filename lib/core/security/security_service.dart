import 'package:flutter/services.dart';

/// Platform channel bridge managing native security features such as Android FLAG_SECURE.
class SecurityService {
  static const MethodChannel _channel = MethodChannel(
    'com.projectnotes.project_notes/security',
  );

  /// Toggles WindowManager.LayoutParams.FLAG_SECURE on Android.
  /// When enabled, app preview in Android Recents/Task Switcher is masked
  /// and screenshots are blocked.
  static Future<bool> setFlagSecure(bool enabled) async {
    try {
      final result = await _channel.invokeMethod<bool>('setFlagSecure', {
        'enabled': enabled,
      });
      return result ?? false;
    } catch (_) {
      // Safe fallback on unsupported platforms or test harnesses
      return false;
    }
  }

  static final List<void Function(String)> _actionListeners = [];
  static bool _handlerRegistered = false;

  /// Retrieves any shortcut action launched from the Android home screen launcher.
  static Future<String?> getInitialAction() async {
    try {
      final result = await _channel.invokeMethod<String>('getInitialAction');
      return result;
    } catch (_) {
      return null;
    }
  }

  /// Adds a listener for actions triggered while the app is running in foreground/background.
  static void addActionListener(void Function(String) listener) {
    _actionListeners.add(listener);
    if (!_handlerRegistered) {
      _handlerRegistered = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onActionReceived') {
          final action = call.arguments as String?;
          if (action != null) {
            for (final l in List.of(_actionListeners)) {
              l(action);
            }
          }
        }
      });
    }
  }

  /// Removes a previously registered action listener.
  static void removeActionListener(void Function(String) listener) {
    _actionListeners.remove(listener);
  }
}

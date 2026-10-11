import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A rich text editing controller that renders Markdown formatting visually
/// while hiding the underlying raw Markdown syntax tokens (#, **, *, ~~, ==).
/// This provides a true WYSIWYG / visual-only editing experience with
/// interactive tap-to-check checklist capabilities.
class VisualTextController extends TextEditingController {
  final BuildContext Function() contextProvider;
  final double baseFontSize;
  final List<TapGestureRecognizer> _recognizers = [];

  VisualTextController({
    super.text,
    required this.contextProvider,
    this.baseFontSize = 16.0,
  });

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  /// Toggles a checklist line between unchecked `- [ ] ` and checked `- [x] `.
  ///
  /// If [force] is true, toggles the line regardless of tap position.
  /// If [force] is false, only toggles if the user tapped on or near the checkbox
  /// (i.e. within first 7 characters of line prefix or [tapDx] <= 52 logical pixels).
  ///
  /// Returns `true` if a toggle occurred.
  bool toggleChecklistAtOffset(
    int cursorOffset, {
    double? tapDx,
    bool force = false,
  }) {
    final textVal = value.text;
    if (textVal.isEmpty) return false;

    final offset = cursorOffset.clamp(0, textVal.length);

    // Find line boundaries
    final lineStart = textVal.lastIndexOf('\n', offset > 0 ? offset - 1 : 0);
    final actualStart = lineStart == -1 ? 0 : lineStart + 1;

    final lineEnd = textVal.indexOf('\n', offset);
    final actualEnd = lineEnd == -1 ? textVal.length : lineEnd;

    final line = textVal.substring(actualStart, actualEnd);
    final trimmedLine = line.trimLeft();
    final indentLen = line.length - trimmedLine.length;
    final indent = line.substring(0, indentLen);

    final isUnchecked = trimmedLine.startsWith('- [ ] ');
    final isChecked = RegExp(r'^- \[[xX]\] ').hasMatch(trimmedLine);

    if (!isUnchecked && !isChecked) {
      return false;
    }

    final relativeOffset = offset - actualStart;
    final isNearCheckbox =
        (relativeOffset <= indentLen + 7) || (tapDx != null && tapDx <= 52.0);

    if (!force && !isNearCheckbox) {
      return false;
    }

    // Toggle between - [ ] and - [x]
    final String newLine;
    if (isUnchecked) {
      newLine = '$indent- [x] ${trimmedLine.substring(6)}';
    } else {
      newLine = '$indent- [ ] ${trimmedLine.substring(6)}';
    }

    final newText = textVal.replaceRange(actualStart, actualEnd, newLine);
    final newOffset = (offset + (newLine.length - line.length)).clamp(
      0,
      newText.length,
    );

    HapticFeedback.lightImpact();

    value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newOffset),
    );

    return true;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    _disposeRecognizers();

    final theme = Theme.of(context);
    final defaultStyle =
        style ??
        TextStyle(
          fontSize: baseFontSize,
          color: theme.colorScheme.onSurface,
          height: 1.6,
        );

    final textVal = value.text;
    if (textVal.isEmpty) {
      return TextSpan(style: defaultStyle, text: '');
    }

    final lines = textVal.split('\n');
    final spans = <InlineSpan>[];
    int lineStartOffset = 0;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final isLastLine = i == lines.length - 1;
      final currentLineStart = lineStartOffset;
      lineStartOffset += line.length + (isLastLine ? 0 : 1);

      if (line.isEmpty) {
        if (!isLastLine) spans.add(const TextSpan(text: '\n'));
        continue;
      }

      final trimmedLine = line.trimLeft();
      final indentLen = line.length - trimmedLine.length;
      final indent = line.substring(0, indentLen);

      // Check line-level block styles
      if (line.startsWith('# ')) {
        // Heading 1 / Title (large, bold)
        spans.add(_hiddenTokenSpan('# '));
        spans.addAll(
          _parseInlineFormatting(
            line.substring(2),
            defaultStyle.copyWith(
              fontSize: baseFontSize * 1.5,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
              height: 1.4,
            ),
            theme,
          ),
        );
      } else if (line.startsWith('## ')) {
        // Heading 2 (medium, bold)
        spans.add(_hiddenTokenSpan('## '));
        spans.addAll(
          _parseInlineFormatting(
            line.substring(3),
            defaultStyle.copyWith(
              fontSize: baseFontSize * 1.25,
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.onSurface,
              height: 1.4,
            ),
            theme,
          ),
        );
      } else if (line.startsWith('### ')) {
        // Heading 3 (small, semi-bold)
        spans.add(_hiddenTokenSpan('### '));
        spans.addAll(
          _parseInlineFormatting(
            line.substring(4),
            defaultStyle.copyWith(
              fontSize: baseFontSize * 1.1,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
              height: 1.4,
            ),
            theme,
          ),
        );
      } else if (line.startsWith('> ')) {
        // Quote block
        spans.add(
          TextSpan(
            text: '▌ ',
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: baseFontSize,
            ),
          ),
        );
        spans.add(_hiddenTokenSpan('> '));
        spans.addAll(
          _parseInlineFormatting(
            line.substring(2),
            defaultStyle.copyWith(
              fontStyle: FontStyle.italic,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            theme,
          ),
        );
      } else if (trimmedLine.startsWith('- [ ] ')) {
        // Uncompleted Checklist item
        if (indentLen > 0) {
          spans.add(TextSpan(text: indent, style: defaultStyle));
        }

        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            toggleChecklistAtOffset(currentLineStart, force: true);
          };
        _recognizers.add(recognizer);

        spans.add(
          TextSpan(
            text: '☐ ',
            recognizer: recognizer,
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: baseFontSize * 1.15,
            ),
          ),
        );
        spans.add(_hiddenTokenSpan('- [ ] '));
        spans.addAll(
          _parseInlineFormatting(trimmedLine.substring(6), defaultStyle, theme),
        );
      } else if (RegExp(r'^- \[[xX]\] ').hasMatch(trimmedLine)) {
        // Completed Checklist item
        if (indentLen > 0) {
          spans.add(TextSpan(text: indent, style: defaultStyle));
        }

        final recognizer = TapGestureRecognizer()
          ..onTap = () {
            toggleChecklistAtOffset(currentLineStart, force: true);
          };
        _recognizers.add(recognizer);

        spans.add(
          TextSpan(
            text: '☑ ',
            recognizer: recognizer,
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: baseFontSize * 1.15,
            ),
          ),
        );
        spans.add(_hiddenTokenSpan(trimmedLine.substring(0, 6)));
        spans.addAll(
          _parseInlineFormatting(
            trimmedLine.substring(6),
            defaultStyle.copyWith(
              decoration: TextDecoration.lineThrough,
              color: theme.colorScheme.onSurface.withAlpha(120),
            ),
            theme,
          ),
        );
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        // Bullet list
        spans.add(
          TextSpan(
            text: '• ',
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              fontSize: baseFontSize,
            ),
          ),
        );
        spans.add(_hiddenTokenSpan(line.substring(0, 2)));
        spans.addAll(
          _parseInlineFormatting(line.substring(2), defaultStyle, theme),
        );
      } else {
        // Standard paragraph line
        spans.addAll(_parseInlineFormatting(line, defaultStyle, theme));
      }

      if (!isLastLine) {
        spans.add(const TextSpan(text: '\n'));
      }
    }

    return TextSpan(style: defaultStyle, children: spans);
  }

  /// Renders syntax tokens completely invisible to the eye while preserving
  /// character count for accurate text selection and cursor placement.
  static TextSpan _hiddenTokenSpan(String token) {
    return TextSpan(
      text: token,
      style: const TextStyle(
        fontSize: 0.001,
        color: Colors.transparent,
        letterSpacing: -1.0,
      ),
    );
  }

  /// Parses inline bold (**text**), italic (*text*), strikethrough (~~text~~),
  /// and highlight (==text==) visually without showing raw syntax markers.
  static List<InlineSpan> _parseInlineFormatting(
    String text,
    TextStyle baseStyle,
    ThemeData theme,
  ) {
    final spans = <InlineSpan>[];
    if (text.isEmpty) return spans;

    // Combined regex for inline formatting patterns
    // 1: **bold**
    // 2: *italic*
    // 3: ~~strikethrough~~
    // 4: ==highlight==
    // 5: `code`
    final pattern = RegExp(
      r'(\*\*(.*?)\*\*)|'
      r'(\*([^*]+)\*)|'
      r'(~~(.*?)~~)|'
      r'(==(.*?)==)|'
      r'(`([^`]+)`)',
    );

    int lastMatchEnd = 0;

    for (final match in pattern.allMatches(text)) {
      if (match.start > lastMatchEnd) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd, match.start),
            style: baseStyle,
          ),
        );
      }

      final fullMatch = match.group(0)!;

      if (match.group(1) != null) {
        // Bold: **content**
        final content = match.group(2) ?? '';
        spans.add(_hiddenTokenSpan('**'));
        spans.add(
          TextSpan(
            text: content,
            style: baseStyle.copyWith(fontWeight: FontWeight.bold),
          ),
        );
        spans.add(_hiddenTokenSpan('**'));
      } else if (match.group(3) != null) {
        // Italic: *content*
        final content = match.group(4) ?? '';
        spans.add(_hiddenTokenSpan('*'));
        spans.add(
          TextSpan(
            text: content,
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
        spans.add(_hiddenTokenSpan('*'));
      } else if (match.group(5) != null) {
        // Strikethrough: ~~content~~
        final content = match.group(6) ?? '';
        spans.add(_hiddenTokenSpan('~~'));
        spans.add(
          TextSpan(
            text: content,
            style: baseStyle.copyWith(decoration: TextDecoration.lineThrough),
          ),
        );
        spans.add(_hiddenTokenSpan('~~'));
      } else if (match.group(7) != null) {
        // Highlight: ==content==
        final content = match.group(8) ?? '';
        spans.add(_hiddenTokenSpan('=='));
        spans.add(
          TextSpan(
            text: content,
            style: baseStyle.copyWith(
              backgroundColor: Colors.amber.withAlpha(90),
            ),
          ),
        );
        spans.add(_hiddenTokenSpan('=='));
      } else if (match.group(9) != null) {
        // Inline code: `content`
        final content = match.group(10) ?? '';
        spans.add(_hiddenTokenSpan('`'));
        spans.add(
          TextSpan(
            text: content,
            style: baseStyle.copyWith(
              fontFamily: 'monospace',
              backgroundColor: theme.colorScheme.surfaceContainerHighest
                  .withAlpha(120),
            ),
          ),
        );
        spans.add(_hiddenTokenSpan('`'));
      } else {
        spans.add(TextSpan(text: fullMatch, style: baseStyle));
      }

      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastMatchEnd), style: baseStyle));
    }

    return spans;
  }
}

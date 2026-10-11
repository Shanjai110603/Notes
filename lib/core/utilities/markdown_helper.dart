import 'package:flutter/services.dart';

/// Formatting helpers for Markdown and rich content editing.
class MarkdownHelper {
  /// Counts words in note content.
  static int countWords(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  /// Counts characters excluding spaces.
  static int countCharacters(String text, {bool includeSpaces = true}) {
    if (includeSpaces) return text.length;
    return text.replaceAll(RegExp(r'\s'), '').length;
  }

  /// Toggles wrap syntax (e.g., **bold**, *italic*, `code`, ~~strikethrough~~).
  static TextEditingValue toggleWrap(
    TextEditingValue value,
    String prefix, [
    String? suffix,
  ]) {
    final s = suffix ?? prefix;
    final text = value.text;
    final selection = value.selection;

    if (!selection.isValid || selection.isCollapsed) {
      // Insert placeholder
      final cursor = selection.baseOffset >= 0
          ? selection.baseOffset
          : text.length;
      final newText = text.replaceRange(cursor, cursor, '$prefix$s');
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: cursor + prefix.length),
      );
    }

    final selectedText = text.substring(selection.start, selection.end);
    // If already wrapped, unwrap
    if (selectedText.startsWith(prefix) &&
        selectedText.endsWith(s) &&
        selectedText.length >= prefix.length + s.length) {
      final unwrapped = selectedText.substring(
        prefix.length,
        selectedText.length - s.length,
      );
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        unwrapped,
      );
      return TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: selection.start,
          extentOffset: selection.start + unwrapped.length,
        ),
      );
    }

    final wrapped = '$prefix$selectedText$s';
    final newText = text.replaceRange(selection.start, selection.end, wrapped);
    return TextEditingValue(
      text: newText,
      selection: TextSelection(
        baseOffset: selection.start,
        extentOffset: selection.start + wrapped.length,
      ),
    );
  }

  /// Toggles prefix on line (e.g. '# ', '## ', '- ', '- [ ] ', '> ').
  static TextEditingValue toggleLinePrefix(
    TextEditingValue value,
    String linePrefix,
  ) {
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.baseOffset >= 0
        ? selection.baseOffset
        : text.length;

    // Find start of line
    final lineStart = text.lastIndexOf('\n', cursor > 0 ? cursor - 1 : 0);
    final actualStart = lineStart == -1 ? 0 : lineStart + 1;

    // Find end of line
    final lineEnd = text.indexOf('\n', cursor);
    final actualEnd = lineEnd == -1 ? text.length : lineEnd;

    final lineText = text.substring(actualStart, actualEnd);

    if (lineText.startsWith(linePrefix)) {
      // Remove prefix
      final newLine = lineText.substring(linePrefix.length);
      final newText = text.replaceRange(actualStart, actualEnd, newLine);
      final newOffset = (cursor - linePrefix.length).clamp(0, newText.length);
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    } else {
      // Add prefix
      final newLine = '$linePrefix$lineText';
      final newText = text.replaceRange(actualStart, actualEnd, newLine);
      final newOffset = (cursor + linePrefix.length).clamp(0, newText.length);
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    }
  }

  /// Clears any heading, list, or quote prefix from the current line.
  static TextEditingValue clearLinePrefix(TextEditingValue value) {
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.baseOffset >= 0
        ? selection.baseOffset
        : text.length;

    final lineStart = text.lastIndexOf('\n', cursor > 0 ? cursor - 1 : 0);
    final actualStart = lineStart == -1 ? 0 : lineStart + 1;
    final lineEnd = text.indexOf('\n', cursor);
    final actualEnd = lineEnd == -1 ? text.length : lineEnd;

    final lineText = text.substring(actualStart, actualEnd);
    final prefixRegex = RegExp(
      r'^(#+\s+|- \[[ xX]\]\s+|- \s+|\* \s+|\d+\.\s+|> \s+)',
    );
    final match = prefixRegex.firstMatch(lineText);
    if (match != null) {
      final prefixLen = match.group(0)!.length;
      final newLine = lineText.substring(prefixLen);
      final newText = text.replaceRange(actualStart, actualEnd, newLine);
      final newOffset = (cursor - prefixLen).clamp(0, newText.length);
      return TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    }
    return value;
  }

  /// Replaces any existing line prefix with the new prefix cleanly.
  static TextEditingValue setLinePrefix(
    TextEditingValue value,
    String newPrefix,
  ) {
    final cleared = clearLinePrefix(value);
    return toggleLinePrefix(cleared, newPrefix);
  }

  /// Inserts a Markdown table template.
  static TextEditingValue insertTable(TextEditingValue value) {
    const tableTemplate = '''

| Column 1 | Column 2 | Column 3 |
| :--- | :--- | :--- |
| Item 1 | Detail | Value |
| Item 2 | Detail | Value |

''';
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.baseOffset >= 0
        ? selection.baseOffset
        : text.length;
    final newText = text.replaceRange(cursor, cursor, tableTemplate);
    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + tableTemplate.length),
    );
  }

  /// Inserts internal note link syntax [[Note Title]].
  static TextEditingValue insertNoteLink(
    TextEditingValue value, [
    String? title,
  ]) {
    final target = title ?? 'Note Title';
    final linkText = '[[$target]]';
    final text = value.text;
    final selection = value.selection;
    final cursor = selection.baseOffset >= 0
        ? selection.baseOffset
        : text.length;
    final newText = text.replaceRange(cursor, cursor, linkText);
    return TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + linkText.length),
    );
  }

  /// Cleans and formats markdown text for clean visual previews on cards and snippets.
  /// Completely strips raw markdown syntax tokens (#, ##, ###, **, *, ~~, ==, `, etc.)
  /// so that no markdown symbols leak into the UI.
  static String cleanPreviewText(String text) {
    if (text.isEmpty) return '';

    final lines = text.split(RegExp(r'\r?\n'));
    final cleanedLines = <String>[];

    for (final rawLine in lines) {
      var line = rawLine.trim();
      if (line.isEmpty) continue;

      // 1. Remove markdown headings: #, ##, ###, ####, #####, ######
      line = line.replaceFirst(RegExp(r'^#{1,6}\s*'), '');

      // 2. Convert markdown checklists: - [ ] or - [x] to clean visual symbols
      line = line.replaceFirst(RegExp(r'^- \[[xX]\]\s*'), '☑ ');
      line = line.replaceFirst(RegExp(r'^- \[\s*\]\s*'), '☐ ');

      // 3. Convert bullet lists and numbered lists: - or * or 1.
      line = line.replaceFirst(RegExp(r'^[-*•]\s+'), '• ');
      line = line.replaceFirst(RegExp(r'^\d+\.\s+'), '');

      // 4. Remove blockquotes: >
      line = line.replaceFirst(RegExp(r'^>+\s*'), '');

      // 5. Remove image embeds: ![alt](url) -> ''
      line = line.replaceAll(RegExp(r'!\[.*?\]\(.*?\)'), '');

      // 6. Convert markdown links: [text](url) -> text
      line = line.replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^\)]+\)'),
        (m) => m.group(1) ?? '',
      );

      // 7. Convert internal wiki links: [[text]] -> text
      line = line.replaceAllMapped(
        RegExp(r'\[\[([^\]]+)\]\]'),
        (m) => m.group(1) ?? '',
      );

      // 8. Remove inline formatting: **bold**, *italic*, ~~strikethrough~~, ==highlight==, `code`
      line = line.replaceAll(RegExp(r'\*\*(.*?)\*\*'), r'$1');
      line = line.replaceAll(RegExp(r'\*(.*?)\*'), r'$1');
      line = line.replaceAll(RegExp(r'~~(.*?)~~'), r'$1');
      line = line.replaceAll(RegExp(r'==(.*?)=='), r'$1');
      line = line.replaceAll(RegExp(r'`{1,3}(.*?)`{1,3}'), r'$1');

      // 9. Remove horizontal rules: --- or ***
      if (RegExp(r'^[-*_]{3,}$').hasMatch(line)) continue;

      line = line.trim();
      if (line.isNotEmpty) {
        cleanedLines.add(line);
      }
    }

    return cleanedLines.join('\n');
  }
}

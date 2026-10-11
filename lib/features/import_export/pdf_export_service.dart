import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../notes/models/note_model.dart';

/// Offline service providing beautifully styled PDF document generation from notes.
class PdfExportService {
  /// Generates a styled PDF file for the given [NoteModel] and saves it to local temporary storage.
  static Future<File> generatePdf(NoteModel note) async {
    final pdf = pw.Document();

    final safeTitle = note.title.trim().isEmpty
        ? 'Untitled'
        : note.title.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 36),
        footer: (pw.Context context) {
          return pw.Container(
            padding: const pw.EdgeInsets.only(top: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Project Notes - 100% Offline & Private',
                  style: const pw.TextStyle(
                    color: PdfColors.grey600,
                    fontSize: 8,
                  ),
                ),
                pw.Text(
                  'Page ${context.pageNumber} of ${context.pagesCount}',
                  style: const pw.TextStyle(
                    color: PdfColors.grey600,
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          );
        },
        build: (pw.Context context) {
          final widgets = <pw.Widget>[];

          // 1. Note Title
          widgets.add(
            pw.Text(
              note.title.trim().isEmpty ? 'Untitled Note' : note.title.trim(),
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.blueGrey900,
              ),
            ),
          );
          widgets.add(pw.SizedBox(height: 6));

          // 2. Metadata: Dates & Status
          final dateFormat = DateFormat('MMM d, y  |  h:mm a');
          final createdStr = dateFormat.format(note.createdAt);
          final updatedStr = dateFormat.format(note.updatedAt);

          widgets.add(
            pw.Row(
              children: [
                pw.Text(
                  'Created: $createdStr',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
                pw.SizedBox(width: 12),
                pw.Text(
                  'Updated: $updatedStr',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
                if (note.isVault) ...[
                  pw.SizedBox(width: 12),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.green50,
                      borderRadius: pw.BorderRadius.circular(3),
                      border: pw.Border.all(
                        color: PdfColors.green700,
                        width: 0.5,
                      ),
                    ),
                    child: pw.Text(
                      'SECURE VAULT',
                      style: pw.TextStyle(
                        fontSize: 7,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.green800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );

          // 3. Tags
          if (note.tags.isNotEmpty) {
            widgets.add(pw.SizedBox(height: 8));
            widgets.add(
              pw.Wrap(
                spacing: 4,
                runSpacing: 4,
                children: note.tags.map((tag) {
                  return pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey200,
                      borderRadius: pw.BorderRadius.circular(3),
                    ),
                    child: pw.Text(
                      '#${tag.name}',
                      style: const pw.TextStyle(
                        fontSize: 8,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }

          widgets.add(pw.SizedBox(height: 10));
          widgets.add(
            pw.Divider(color: PdfColors.grey300, thickness: 1, height: 1),
          );
          widgets.add(pw.SizedBox(height: 14));

          // 4. Checklist Items (if checklist mode)
          if (note.isChecklist && note.checklistItems.isNotEmpty) {
            for (final item in note.checklistItems) {
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Container(
                        width: 12,
                        height: 12,
                        margin: const pw.EdgeInsets.only(top: 2, right: 8),
                        decoration: pw.BoxDecoration(
                          color: item.isCompleted
                              ? PdfColors.blue600
                              : PdfColors.white,
                          borderRadius: pw.BorderRadius.circular(2),
                          border: pw.Border.all(
                            color: item.isCompleted
                                ? PdfColors.blue600
                                : PdfColors.grey500,
                            width: 1,
                          ),
                        ),
                        child: item.isCompleted
                            ? pw.Center(
                                child: pw.Container(
                                  width: 6,
                                  height: 6,
                                  decoration: pw.BoxDecoration(
                                    color: PdfColors.white,
                                    borderRadius: pw.BorderRadius.circular(1),
                                  ),
                                ),
                              )
                            : null,
                      ),
                      pw.Expanded(
                        child: pw.Text(
                          item.title,
                          style: pw.TextStyle(
                            fontSize: 10.5,
                            color: item.isCompleted
                                ? PdfColors.grey500
                                : PdfColors.blueGrey900,
                            decoration: item.isCompleted
                                ? pw.TextDecoration.lineThrough
                                : pw.TextDecoration.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (note.content.isNotEmpty) {
              widgets.add(pw.SizedBox(height: 12));
            }
          }

          // 5. Rich Body Content Parsing
          if (note.content.isNotEmpty) {
            final lines = note.content.split(RegExp(r'\r?\n'));
            bool inCodeBlock = false;
            final codeBuffer = StringBuffer();

            for (final rawLine in lines) {
              final trimmed = rawLine.trim();

              // Code block toggle
              if (trimmed.startsWith('```')) {
                if (inCodeBlock) {
                  // End code block
                  widgets.add(
                    pw.Container(
                      width: double.infinity,
                      margin: const pw.EdgeInsets.symmetric(vertical: 4),
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: pw.BorderRadius.circular(4),
                        border: pw.Border.all(
                          color: PdfColors.grey300,
                          width: 0.5,
                        ),
                      ),
                      child: pw.Text(
                        codeBuffer.toString().trimRight(),
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.blueGrey900,
                        ),
                      ),
                    ),
                  );
                  codeBuffer.clear();
                  inCodeBlock = false;
                } else {
                  inCodeBlock = true;
                }
                continue;
              }

              if (inCodeBlock) {
                codeBuffer.writeln(rawLine);
                continue;
              }

              // Empty line
              if (trimmed.isEmpty) {
                widgets.add(pw.SizedBox(height: 6));
                continue;
              }

              // Heading 1
              if (trimmed.startsWith('# ')) {
                final hText = trimmed
                    .substring(2)
                    .replaceAll(RegExp(r'[\*_~`=]'), '')
                    .trim();
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 12, bottom: 4),
                    child: pw.Text(
                      hText,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey900,
                      ),
                    ),
                  ),
                );
                continue;
              }

              // Heading 2
              if (trimmed.startsWith('## ')) {
                final hText = trimmed
                    .substring(3)
                    .replaceAll(RegExp(r'[\*_~`=]'), '')
                    .trim();
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
                    child: pw.Text(
                      hText,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                  ),
                );
                continue;
              }

              // Heading 3
              if (trimmed.startsWith('### ')) {
                final hText = trimmed
                    .substring(4)
                    .replaceAll(RegExp(r'[\*_~`=]'), '')
                    .trim();
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(top: 8, bottom: 3),
                    child: pw.Text(
                      hText,
                      style: pw.TextStyle(
                        fontSize: 11.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blueGrey800,
                      ),
                    ),
                  ),
                );
                continue;
              }

              // Blockquotes / Callouts
              if (trimmed.startsWith('> ')) {
                final quoteText = trimmed.substring(2).trim();
                widgets.add(
                  pw.Container(
                    margin: const pw.EdgeInsets.symmetric(vertical: 3),
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey100,
                      border: pw.Border(
                        left: pw.BorderSide(color: PdfColors.blue500, width: 3),
                      ),
                    ),
                    child: pw.Text(
                      quoteText,
                      style: pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.blueGrey800,
                        fontStyle: pw.FontStyle.italic,
                      ),
                    ),
                  ),
                );
                continue;
              }

              // Bullet list
              if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
                final itemText = trimmed
                    .substring(2)
                    .replaceAll(RegExp(r'[\*_~`=]'), '')
                    .trim();
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(
                      left: 10,
                      top: 2,
                      bottom: 2,
                    ),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Container(
                          width: 4,
                          height: 4,
                          margin: const pw.EdgeInsets.only(top: 4, right: 6),
                          decoration: const pw.BoxDecoration(
                            shape: pw.BoxShape.circle,
                            color: PdfColors.blueGrey800,
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            itemText,
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: PdfColors.blueGrey900,
                              lineSpacing: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                continue;
              }

              // Numbered list
              final numMatch = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed);
              if (numMatch != null) {
                final numVal = numMatch.group(1)!;
                final itemText = numMatch
                    .group(2)!
                    .replaceAll(RegExp(r'[\*_~`=]'), '')
                    .trim();
                widgets.add(
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(
                      left: 10,
                      top: 2,
                      bottom: 2,
                    ),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          '$numVal. ',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blueGrey900,
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Text(
                            itemText,
                            style: const pw.TextStyle(
                              fontSize: 10,
                              color: PdfColors.blueGrey900,
                              lineSpacing: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
                continue;
              }

              // Standard paragraph
              final cleanParagraph = trimmed
                  .replaceAll(RegExp(r'[\*_~`=]'), '')
                  .trim();
              widgets.add(
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                  child: pw.Text(
                    cleanParagraph,
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.blueGrey900,
                      lineSpacing: 2,
                    ),
                  ),
                ),
              );
            }
          }

          return widgets;
        },
      ),
    );

    final bytes = await pdf.save();
    String targetDir;
    try {
      final dir = await getTemporaryDirectory();
      targetDir = dir.path;
    } catch (_) {
      targetDir = Directory.systemTemp.path;
    }
    final file = File('$targetDir/$safeTitle.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }
}

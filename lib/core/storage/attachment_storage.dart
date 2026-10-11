import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// App-private storage manager for note attachments, media, and files.
class AttachmentStorage {
  static final AttachmentStorage instance = AttachmentStorage._internal();
  AttachmentStorage._internal();

  Directory? _attachmentsDir;

  Future<Directory> get attachmentsDirectory async {
    if (_attachmentsDir != null && await _attachmentsDir!.exists()) {
      return _attachmentsDir!;
    }
    final baseDir = await _getBaseDir();
    final dir = Directory(p.join(baseDir.path, 'attachments'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _attachmentsDir = dir;
    return dir;
  }

  Future<Directory> _getBaseDir() async {
    if (Platform.isAndroid || Platform.isIOS) {
      return await getApplicationDocumentsDirectory();
    }
    return await getApplicationSupportDirectory().catchError((_) async {
      return Directory.systemTemp;
    });
  }

  /// Copies an external file into the app-private attachments directory.
  /// Returns the relative file path within the attachments directory.
  Future<String> saveFileFromPath(String sourcePath) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Source file does not exist', sourcePath);
    }

    final ext = p.extension(sourcePath);
    final safeFileName = '${const Uuid().v4()}$ext';
    final targetDir = await attachmentsDirectory;
    final targetPath = p.join(targetDir.path, safeFileName);

    await sourceFile.copy(targetPath);
    return safeFileName;
  }

  /// Saves raw bytes into the attachments directory.
  Future<String> saveBytes(Uint8List bytes, String extension) async {
    final ext = extension.startsWith('.') ? extension : '.$extension';
    final safeFileName = '${const Uuid().v4()}$ext';
    final targetDir = await attachmentsDirectory;
    final file = File(p.join(targetDir.path, safeFileName));
    await file.writeAsBytes(bytes);
    return safeFileName;
  }

  /// Returns the absolute [File] for a stored relative file path.
  Future<File> getFile(String relativePath) async {
    final dir = await attachmentsDirectory;
    return File(p.join(dir.path, relativePath));
  }

  /// Deletes an attachment file from disk.
  Future<void> deleteFile(String relativePath) async {
    try {
      final file = await getFile(relativePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Ignore deletion errors for missing files
    }
  }

  /// Calculates total bytes used by attachments in storage.
  Future<int> getTotalStorageUsed() async {
    try {
      final dir = await attachmentsDirectory;
      if (!await dir.exists()) return 0;
      int total = 0;
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}

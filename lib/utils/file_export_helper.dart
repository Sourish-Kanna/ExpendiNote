import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';

import 'logger.dart';

class FileExportHelper {
  static const String folderName = 'ExpendiNote';

  /// Saves content to Downloads/ExpendiNote.
  ///
  /// Returns the saved file URI or path.
  /// Throws an exception if saving fails.
  static Future<String> saveToDownloads(String fileName, String content) async {
    late final Uint8List bytes;
    try {
      bytes = Uint8List.fromList(utf8.encode(content));
    } catch (e, stack) {
      AppLogger.error('Failed to save file to Downloads/$folderName', e, stack);
      rethrow;
    }

    return saveBytesToDownloads(fileName, bytes);
  }

  /// Saves raw bytes to Downloads/ExpendiNote.
  ///
  /// Returns the saved file URI or path.
  /// Throws an exception if saving fails.
  static Future<String> saveBytesToDownloads(
    String fileName,
    Uint8List bytes, {
    String mimeType = 'application/octet-stream',
  }) async {
    try {
      // Separate the filename and extension.
      final extensionIndex = fileName.lastIndexOf('.');
      final hasExtension = extensionIndex > 0;

      final name = hasExtension
          ? fileName.substring(0, extensionIndex)
          : fileName;

      final extension = hasExtension
          ? fileName.substring(extensionIndex + 1)
          : '';

      String? savedLocation;

      if (Platform.isIOS) {
        // iOS does not support a shared Downloads folder.
        savedLocation = await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: extension,
          includeExtension: hasExtension,
          mimeType: _resolveMimeType(mimeType),
        );
      } else {
        savedLocation = await FileSaver.instance.saveToDownloads(
          name: name,
          bytes: bytes,
          fileExtension: extension,
          includeExtension: hasExtension,
          mimeType: _resolveMimeType(mimeType),
          subfolder: folderName,
        );
      }

      if (savedLocation == null || savedLocation.isEmpty) {
        throw const FileSystemException(
          'File saver did not return a valid saved location.',
        );
      }

      AppLogger.info('Saved file successfully to $savedLocation');

      return savedLocation;
    } catch (e, stack) {
      AppLogger.error('Failed to save file to Downloads/$folderName', e, stack);
      rethrow;
    }
  }

  static MimeType _resolveMimeType(String contentType) {
    return MimeType.values.firstWhere(
      (mimeType) => mimeType.type == contentType,
      orElse: () => MimeType.other,
    );
  }
}

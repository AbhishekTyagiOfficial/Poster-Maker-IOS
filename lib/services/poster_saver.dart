import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Abstraction over device gallery saving for unit testing.
abstract class GalleryWriter {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<void> putImageBytes(
    Uint8List bytes, {
    required String album,
    required String name,
  });
}

/// Abstraction over the OS share sheet for unit testing.
abstract class ShareSheetLauncher {
  Future<bool> shareImageBytes(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  });
}

class GalGalleryWriter implements GalleryWriter {
  const GalGalleryWriter();

  @override
  Future<bool> hasPermission() => Gal.hasPermission(toAlbum: true);

  @override
  Future<bool> requestPermission() => Gal.requestPermission(toAlbum: true);

  @override
  Future<void> putImageBytes(
    Uint8List bytes, {
    required String album,
    required String name,
  }) {
    return Gal.putImageBytes(bytes, album: album, name: name);
  }
}

class SharePlusLauncher implements ShareSheetLauncher {
  const SharePlusLauncher({this.shareOriginProvider});

  final Rect? Function()? shareOriginProvider;

  @override
  Future<bool> shareImageBytes(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) async {
    final tmpDir = await getTemporaryDirectory();
    final tmpFile = File('${tmpDir.path}${Platform.pathSeparator}$filename');
    await tmpFile.writeAsBytes(bytes, flush: true);

    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(tmpFile.path, mimeType: mimeType)],
        fileNameOverrides: [filename],
        sharePositionOrigin: shareOriginProvider?.call(),
      ),
    );
    return result.status == ShareResultStatus.success;
  }
}

/// Decodes base64 poster images and saves them to the Photos library
/// (`Squad Poster` album), falling back to the native Share sheet if denied.
class PosterSaver {
  PosterSaver({
    GalleryWriter? galleryWriter,
    ShareSheetLauncher? shareLauncher,
  })  : _gallery = galleryWriter ?? const GalGalleryWriter(),
        _share = shareLauncher ?? const SharePlusLauncher();

  static const String albumName = 'Squad Poster';

  final GalleryWriter _gallery;
  final ShareSheetLauncher _share;

  static String _sanitizeFilename(String filename) {
    var cleaned = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (cleaned.isEmpty || RegExp(r'^\.+$').hasMatch(cleaned)) {
      return 'Squad_Poster.png';
    }
    cleaned = cleaned.replaceAllMapped(
      RegExp(r'\.{2,}'),
      (m) => '_' * m.group(0)!.length,
    );
    if (cleaned.startsWith('.')) {
      cleaned = '_${cleaned.substring(1)}';
    }
    return cleaned;
  }

  Future<String> _shareFallback(
    Uint8List bytes,
    String safeName,
    String mimeType,
  ) async {
    final shared = await _share.shareImageBytes(
      bytes,
      filename: safeName,
      mimeType: mimeType,
    );
    return shared ? 'shared' : 'permission';
  }

  Future<String> saveBase64Poster({
    required String base64Data,
    required String filename,
    required String mimeType,
  }) async {
    final Uint8List bytes;
    try {
      if (base64Data.isEmpty) {
        return 'error';
      }
      bytes = base64Decode(base64Data);
      if (bytes.isEmpty) {
        return 'error';
      }
    } catch (_) {
      return 'error';
    }

    final safeName = _sanitizeFilename(filename);

    try {
      var permitted = await _gallery.hasPermission();
      if (!permitted) {
        permitted = await _gallery.requestPermission();
      }
      if (permitted) {
        try {
          await _gallery.putImageBytes(
            bytes,
            album: albumName,
            name: safeName,
          );
          return 'ok';
        } on GalException catch (e) {
          if (e.type == GalExceptionType.permissionDenied) {
            return await _shareFallback(bytes, safeName, mimeType);
          }
          return 'error';
        }
      }

      return await _shareFallback(bytes, safeName, mimeType);
    } catch (_) {
      return 'error';
    }
  }
}

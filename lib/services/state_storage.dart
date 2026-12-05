import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Persists serialized Squad Poster state JSON in the app's documents folder
/// using serialized writes and atomic write-then-rename semantics.
class StateStorage {
  StateStorage({Future<Directory> Function()? directoryProvider})
      : _directoryProvider =
            directoryProvider ?? getApplicationDocumentsDirectory;

  static const String _fileName = 'squadposter_state.json';

  final Future<Directory> Function() _directoryProvider;
  Future<void> _writeTail = Future<void>.value();
  int _writeSeq = 0;

  Future<String?> loadStateJson() async {
    try {
      final dir = await _directoryProvider();
      final file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      if (!await file.exists()) {
        return null;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return null;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      return raw;
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveStateJson(String payload) {
    final next = _writeTail.then((_) => _writeAtomically(payload));
    _writeTail = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<bool> _writeAtomically(String payload) async {
    File? tmpFile;
    try {
      final dir = await _directoryProvider();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final seq = _writeSeq++;
      final targetPath = '${dir.path}${Platform.pathSeparator}$_fileName';
      tmpFile = File(
        '${dir.path}${Platform.pathSeparator}squadposter_state.json.$seq.tmp',
      );
      await tmpFile.writeAsString(payload, flush: true);
      await tmpFile.rename(targetPath);
      return true;
    } catch (_) {
      try {
        if (tmpFile != null && await tmpFile.exists()) {
          await tmpFile.delete();
        }
      } catch (_) {}
      return false;
    }
  }
}

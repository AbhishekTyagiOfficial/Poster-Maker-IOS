import 'dart:convert';

/// Actions supported by the `FlutterStorage` JavaScript channel.
enum StorageAction { load, save }

/// Parsed export request sent from `index.html` over `FlutterSaver`.
class FlutterSaverRequest {
  const FlutterSaverRequest({
    required this.id,
    required this.base64,
    required this.filename,
    required this.mimeType,
  });

  final String id;
  final String base64;
  final String filename;
  final String mimeType;

  /// Parses a raw JSON string into a [FlutterSaverRequest], or returns `null`
  /// when malformed or missing required non-empty `id`, `base64`, or `filename`.
  static FlutterSaverRequest? tryParse(String raw) {
    final map = _decodeJsonMap(raw);
    if (map == null) return null;

    final id = _nonEmptyString(map['id']);
    final base64 = _nonEmptyString(map['base64']);
    final filename = _nonEmptyString(map['filename']);
    if (id == null || base64 == null || filename == null) {
      return null;
    }

    final mimeType = _nonEmptyString(map['mimeType']) ?? 'image/png';
    return FlutterSaverRequest(
      id: id,
      base64: base64,
      filename: filename,
      mimeType: mimeType,
    );
  }
}

/// Parsed persistence request sent from `index.html` over `FlutterStorage`.
class FlutterStorageRequest {
  const FlutterStorageRequest({
    required this.id,
    required this.action,
    this.payload,
  });

  final String id;
  final StorageAction action;
  final String? payload;

  /// Parses a raw JSON string into a [FlutterStorageRequest], or returns `null`
  /// when malformed, missing `id`, using an unknown action, or missing `payload`
  /// on `save`.
  static FlutterStorageRequest? tryParse(String raw) {
    final map = _decodeJsonMap(raw);
    if (map == null) return null;

    final id = _nonEmptyString(map['id']);
    final actionRaw = _nonEmptyString(map['action']);
    if (id == null || actionRaw == null) return null;

    switch (actionRaw) {
      case 'load':
        return FlutterStorageRequest(id: id, action: StorageAction.load);
      case 'save':
        final payload = map['payload'];
        if (payload is! String) return null;
        return FlutterStorageRequest(
          id: id,
          action: StorageAction.save,
          payload: payload,
        );
      default:
        return null;
    }
  }
}

/// Extracts a non-empty `id` field from raw bridge JSON when full request
/// validation fails, allowing Dart to reject the pending JS promise cleanly.
String? tryExtractBridgeId(String raw) {
  final map = _decodeJsonMap(raw);
  if (map == null) return null;
  return _nonEmptyString(map['id']);
}

/// Builds a safe JavaScript snippet that resolves a pending bridge promise.
String buildJsBridgeResolveScript(String id, String? result) {
  return 'window.__flutterBridgeResolve && '
      'window.__flutterBridgeResolve(${jsonEncode(id)}, ${jsonEncode(result)});';
}

Map<String, dynamic>? _decodeJsonMap(String raw) {
  if (raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    return null;
  } catch (_) {
    return null;
  }
}

String? _nonEmptyString(Object? value) {
  if (value is String && value.isNotEmpty) {
    return value;
  }
  return null;
}

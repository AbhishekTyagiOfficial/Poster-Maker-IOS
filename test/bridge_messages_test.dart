import 'package:flutter_test/flutter_test.dart';
import 'package:squad_poster_flutter/bridge/bridge_messages.dart';

void main() {
  group('FlutterSaverRequest.tryParse', () {
    test('parses valid saver payload', () {
      const raw =
          '{"id":"b1","base64":"ZmFrZQ==","filename":"Elite_Strikers_Squad.png","mimeType":"image/png"}';
      final req = FlutterSaverRequest.tryParse(raw);

      expect(req, isNotNull);
      expect(req!.id, equals('b1'));
      expect(req.base64, equals('ZmFrZQ=='));
      expect(req.filename, equals('Elite_Strikers_Squad.png'));
      expect(req.mimeType, equals('image/png'));
    });

    test('returns null on malformed JSON or non-map payload', () {
      expect(FlutterSaverRequest.tryParse('{broken'), isNull);
      expect(FlutterSaverRequest.tryParse('["not","a","map"]'), isNull);
      expect(FlutterSaverRequest.tryParse(''), isNull);
    });

    test('returns null when id, base64, or filename is missing or blank', () {
      expect(
        FlutterSaverRequest.tryParse(
          '{"id":"","base64":"ZmFrZQ==","filename":"a.png"}',
        ),
        isNull,
      );
      expect(
        FlutterSaverRequest.tryParse(
          '{"id":"b1","base64":"","filename":"a.png"}',
        ),
        isNull,
      );
      expect(
        FlutterSaverRequest.tryParse(
          '{"id":"b1","base64":"ZmFrZQ==","filename":""}',
        ),
        isNull,
      );
    });

    test('defaults mimeType to image/png when omitted', () {
      final req = FlutterSaverRequest.tryParse(
        '{"id":"b2","base64":"ZmFrZQ==","filename":"a.png"}',
      );
      expect(req, isNotNull);
      expect(req!.mimeType, equals('image/png'));
    });
  });

  group('FlutterStorageRequest.tryParse', () {
    test('parses load action', () {
      final req = FlutterStorageRequest.tryParse('{"id":"b3","action":"load"}');
      expect(req, isNotNull);
      expect(req!.id, equals('b3'));
      expect(req.action, equals(StorageAction.load));
      expect(req.payload, isNull);
    });

    test('parses save action with payload', () {
      final req = FlutterStorageRequest.tryParse(
        '{"id":"b4","action":"save","payload":"{\\"team\\":\\"XI\\"}"}',
      );
      expect(req, isNotNull);
      expect(req!.id, equals('b4'));
      expect(req.action, equals(StorageAction.save));
      expect(req.payload, equals('{"team":"XI"}'));
    });

    test('returns null for unknown action or missing id', () {
      expect(
        FlutterStorageRequest.tryParse('{"id":"b5","action":"delete"}'),
        isNull,
      );
      expect(
        FlutterStorageRequest.tryParse('{"action":"load"}'),
        isNull,
      );
      expect(
        FlutterStorageRequest.tryParse('{"id":"b6","action":"save"}'),
        isNull,
      );
    });
  });

  group('buildJsBridgeResolveScript', () {
    test('encodes string result and special characters safely', () {
      final script = buildJsBridgeResolveScript('b"1', 'ok\n"test"');
      expect(
        script,
        equals(
          'window.__flutterBridgeResolve && window.__flutterBridgeResolve("b\\"1", "ok\\n\\"test\\"");',
        ),
      );
    });

    test('encodes null result as JSON null', () {
      final script = buildJsBridgeResolveScript('b2', null);
      expect(
        script,
        equals(
          'window.__flutterBridgeResolve && window.__flutterBridgeResolve("b2", null);',
        ),
      );
    });
  });

  group('tryExtractBridgeId', () {
    test('extracts id even when saver fields are invalid', () {
      expect(
        tryExtractBridgeId('{"id":"b9","base64":"","filename":""}'),
        equals('b9'),
      );
      expect(tryExtractBridgeId('{broken'), isNull);
    });
  });
}

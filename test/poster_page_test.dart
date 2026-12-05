import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// Keep core material import to preserve Flutter >=3.41.0 constraint compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:squad_poster_flutter/main.dart';
import 'package:squad_poster_flutter/poster_page.dart';
import 'package:squad_poster_flutter/services/poster_saver.dart';
import 'package:squad_poster_flutter/services/state_storage.dart';

class _StubGalleryWriter implements GalleryWriter {
  const _StubGalleryWriter();

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> putImageBytes(
    Uint8List bytes, {
    required String album,
    required String name,
  }) async {}
}

class _StubShareLauncher implements ShareSheetLauncher {
  @override
  Future<bool> shareImageBytes(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) async =>
      true;
}

class _FailingStateStorage extends StateStorage {
  @override
  Future<bool> saveStateJson(String payload) async => false;
}

void main() {
  group('PosterBridgeHandler', () {
    late Directory tempDir;
    late PosterBridgeHandler handler;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('squad_bridge_');
      handler = PosterBridgeHandler(
        posterSaver: PosterSaver(
          galleryWriter: _StubGalleryWriter(),
          shareLauncher: _StubShareLauncher(),
        ),
        stateStorage: StateStorage(directoryProvider: () async => tempDir),
      );
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('resolves FlutterSaver success callback script', () async {
      final scripts = <String>[];
      final b64 = base64Encode([1, 2, 3, 4]);
      await handler.handleSaverMessage(
        '{"id":"b1","base64":"$b64","filename":"Elite_Squad.png","mimeType":"image/png"}',
        (script) async => scripts.add(script),
      );

      expect(scripts, hasLength(1));
      expect(scripts.single, contains('"b1"'));
      expect(scripts.single, contains('"ok"'));
    });

    test('resolves FlutterSaver error script when payload invalid but id present', () async {
      final scripts = <String>[];
      await handler.handleSaverMessage(
        '{"id":"b2","base64":"","filename":""}',
        (script) async => scripts.add(script),
      );

      expect(scripts, hasLength(1));
      expect(scripts.single, contains('"b2"'));
      expect(scripts.single, contains('"error"'));
    });

    test('handles FlutterStorage save and load round-trip via JS callbacks', () async {
      final scripts = <String>[];
      await handler.handleStorageMessage(
        jsonEncode({
          'id': 'b3',
          'action': 'save',
          'payload': '{"team":"Test XI"}',
        }),
        (script) async => scripts.add(script),
      );
      expect(scripts.last, contains('"ok"'));

      await handler.handleStorageMessage(
        '{"id":"b4","action":"load"}',
        (script) async => scripts.add(script),
      );
      expect(scripts.last, contains('"b4"'));
      expect(scripts.last, contains('Test XI'));
    });

    test('ignores malformed non-JSON messages without throwing', () async {
      final scripts = <String>[];
      await handler.handleSaverMessage('not-json', (s) async => scripts.add(s));
      await handler.handleStorageMessage('not-json', (s) async => scripts.add(s));
      expect(scripts, isEmpty);
    });

    test('resolves FlutterStorage error when saveStateJson fails', () async {
      final failingHandler = PosterBridgeHandler(
        posterSaver: PosterSaver(
          galleryWriter: _StubGalleryWriter(),
          shareLauncher: _StubShareLauncher(),
        ),
        stateStorage: _FailingStateStorage(),
      );
      final scripts = <String>[];
      await failingHandler.handleStorageMessage(
        '{"id":"b5","action":"save","payload":"{}"}',
        (s) async => scripts.add(s),
      );
      expect(scripts.single, contains('"b5"'));
      expect(scripts.single, contains('"error"'));
    });
  });

  group('PosterHomePage widget', () {
    testWidgets('renders inside SafeArea and hides spinner when webview ready', (
      WidgetTester tester,
    ) async {
      VoidCallback? triggerReady;
      await tester.pumpWidget(
        SquadPosterApp(
          home: PosterHomePage(
            webViewBuilder: (context, onReady) {
              triggerReady = onReady;
              return const SizedBox(key: Key('mock_webview'));
            },
          ),
        ),
      );

      expect(find.byType(SafeArea), findsOneWidget);
      expect(find.byKey(const Key('mock_webview')), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      triggerReady?.call();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}

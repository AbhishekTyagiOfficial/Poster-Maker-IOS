import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:squad_poster_flutter/services/state_storage.dart';

void main() {
  group('StateStorage', () {
    late Directory tempDir;
    late StateStorage storage;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('squad_poster_storage_');
      storage = StateStorage(directoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('loadStateJson returns null when state file does not exist', () async {
      expect(await storage.loadStateJson(), isNull);
    });

    test('loadStateJson returns null for empty or corrupt JSON', () async {
      final file = File('${tempDir.path}/squadposter_state.json');
      await file.writeAsString('   ');
      expect(await storage.loadStateJson(), isNull);

      await file.writeAsString('{broken-json');
      expect(await storage.loadStateJson(), isNull);

      await file.writeAsString('["not-an-object"]');
      expect(await storage.loadStateJson(), isNull);
    });

    test('saveStateJson and loadStateJson round-trip multi-MB payload atomically', () async {
      final largePhoto = 'A' * (2 * 1024 * 1024);
      final payload = '{"team":"Elite Strikers","photo":"$largePhoto"}';

      final ok = await storage.saveStateJson(payload);
      expect(ok, isTrue);

      final loaded = await storage.loadStateJson();
      expect(loaded, equals(payload));

      final tmpFile = File('${tempDir.path}/squadposter_state.json.tmp');
      expect(await tmpFile.exists(), isFalse);
    });

    test('saveStateJson overwrites previous state cleanly', () async {
      expect(await storage.saveStateJson('{"team":"First"}'), isTrue);
      expect(await storage.saveStateJson('{"team":"Second"}'), isTrue);
      expect(await storage.loadStateJson(), equals('{"team":"Second"}'));
    });

    test('concurrent saveStateJson calls serialize cleanly without tmp leftovers', () async {
      final results = await Future.wait(
        List.generate(
          5,
          (i) => storage.saveStateJson('{"team":"Team_$i","pad":"${'X' * 50000}"}'),
        ),
      );

      expect(results, everyElement(isTrue));
      final loaded = await storage.loadStateJson();
      expect(loaded, isNotNull);
      expect(loaded, contains('"team":"Team_'));

      final leftovers = tempDir
          .listSync()
          .where((e) => e.path.endsWith('.tmp'))
          .toList();
      expect(leftovers, isEmpty);
    });
  });
}

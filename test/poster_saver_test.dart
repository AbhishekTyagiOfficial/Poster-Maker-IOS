import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gal/gal.dart';
import 'package:squad_poster_flutter/services/poster_saver.dart';

class _FakeGalleryWriter implements GalleryWriter {
  _FakeGalleryWriter({
    this.hasPerm = true,
    this.requestResult = true,
    this.throwOnPut,
  });

  bool hasPerm;
  bool requestResult;
  Object? throwOnPut;
  Uint8List? savedBytes;
  String? savedAlbum;
  String? savedName;
  int requestCalls = 0;

  @override
  Future<bool> hasPermission() async => hasPerm;

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    return requestResult;
  }

  @override
  Future<void> putImageBytes(
    Uint8List bytes, {
    required String album,
    required String name,
  }) async {
    if (throwOnPut != null) {
      throw throwOnPut!;
    }
    savedBytes = bytes;
    savedAlbum = album;
    savedName = name;
  }
}

class _FakeShareLauncher implements ShareSheetLauncher {
  _FakeShareLauncher({this.result = true, this.throwOnShare = false});

  bool result;
  bool throwOnShare;
  int calls = 0;
  Uint8List? sharedBytes;
  String? sharedFilename;
  String? sharedMimeType;

  @override
  Future<bool> shareImageBytes(
    Uint8List bytes, {
    required String filename,
    required String mimeType,
  }) async {
    calls++;
    if (throwOnShare) {
      throw Exception('share failed');
    }
    sharedBytes = bytes;
    sharedFilename = filename;
    sharedMimeType = mimeType;
    return result;
  }
}

void main() {
  final sampleB64 = base64Encode(Uint8List.fromList([137, 80, 78, 71]));

  group('PosterSaver', () {
    test('returns error for invalid base64 or empty bytes', () async {
      final gallery = _FakeGalleryWriter();
      final share = _FakeShareLauncher();
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      expect(
        await saver.saveBase64Poster(
          base64Data: '%%%not-base64%%%',
          filename: 'a.png',
          mimeType: 'image/png',
        ),
        equals('error'),
      );
      expect(
        await saver.saveBase64Poster(
          base64Data: '',
          filename: 'a.png',
          mimeType: 'image/png',
        ),
        equals('error'),
      );
      expect(gallery.savedBytes, isNull);
      expect(share.calls, equals(0));
    });

    test('saves directly to Squad Poster album when permission granted', () async {
      final gallery = _FakeGalleryWriter(hasPerm: true);
      final share = _FakeShareLauncher();
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Elite_Strikers_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('ok'));
      expect(gallery.requestCalls, equals(0));
      expect(gallery.savedAlbum, equals('Squad Poster'));
      expect(gallery.savedName, equals('Elite_Strikers_Squad.png'));
      expect(gallery.savedBytes, equals(Uint8List.fromList([137, 80, 78, 71])));
      expect(share.calls, equals(0));
    });

    test('requests permission when missing and saves if allowed', () async {
      final gallery = _FakeGalleryWriter(hasPerm: false, requestResult: true);
      final share = _FakeShareLauncher();
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.jpg',
        mimeType: 'image/jpeg',
      );

      expect(result, equals('ok'));
      expect(gallery.requestCalls, equals(1));
      expect(gallery.savedName, equals('Team_Squad.jpg'));
    });

    test('falls back to share sheet when gallery permission denied', () async {
      final gallery = _FakeGalleryWriter(hasPerm: false, requestResult: false);
      final share = _FakeShareLauncher(result: true);
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('shared'));
      expect(share.calls, equals(1));
      expect(share.sharedFilename, equals('Team_Squad.png'));
      expect(share.sharedMimeType, equals('image/png'));
    });

    test('returns permission when gallery denied and share sheet dismissed', () async {
      final gallery = _FakeGalleryWriter(hasPerm: false, requestResult: false);
      final share = _FakeShareLauncher(result: false);
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('permission'));
      expect(share.calls, equals(1));
    });

    test('returns error when gallery write throws unexpected exception', () async {
      final gallery = _FakeGalleryWriter(
        hasPerm: true,
        throwOnPut: Exception('disk full'),
      );
      final share = _FakeShareLauncher();
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('error'));
    });

    test('falls back to share sheet when GalException permissionDenied thrown', () async {
      final gallery = _FakeGalleryWriter(
        hasPerm: true,
        throwOnPut: const GalException(
          type: GalExceptionType.permissionDenied,
          platformException: PlatformException(
            code: 'ACCESS_DENIED',
            message: 'denied',
          ),
          stackTrace: StackTrace.empty,
        ),
      );
      final share = _FakeShareLauncher(result: true);
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('shared'));
      expect(share.calls, equals(1));
    });

    test('returns error when share sheet throws unexpected error', () async {
      final gallery = _FakeGalleryWriter(hasPerm: false, requestResult: false);
      final share = _FakeShareLauncher(throwOnShare: true);
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      final result = await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: 'Team_Squad.png',
        mimeType: 'image/png',
      );

      expect(result, equals('error'));
    });

    test('sanitizes unsafe filenames uniformly across gallery and share', () async {
      final gallery = _FakeGalleryWriter(hasPerm: true);
      final share = _FakeShareLauncher();
      final saver = PosterSaver(galleryWriter: gallery, shareLauncher: share);

      await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: '..',
        mimeType: 'image/png',
      );
      expect(gallery.savedName, equals('Squad_Poster.png'));

      await saver.saveBase64Poster(
        base64Data: sampleB64,
        filename: '../My Team?.jpg',
        mimeType: 'image/jpeg',
      );
      expect(gallery.savedName, equals('___My_Team_.jpg'));
    });
  });
}

import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
// Keep core material import to preserve Flutter >=3.41.0 constraint compatibility.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:squad_poster_flutter/bridge/bridge_messages.dart';
import 'package:squad_poster_flutter/services/poster_saver.dart';
import 'package:squad_poster_flutter/services/state_storage.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// Bridges `FlutterSaver` and `FlutterStorage` messages from the WebView
/// to native services and evaluates promise-resolution callbacks in JS.
class PosterBridgeHandler {
  PosterBridgeHandler({
    required this.posterSaver,
    required this.stateStorage,
  });

  final PosterSaver posterSaver;
  final StateStorage stateStorage;

  Future<void> handleSaverMessage(
    String raw,
    Future<void> Function(String script) evalJs,
  ) async {
    final req = FlutterSaverRequest.tryParse(raw);
    if (req == null) {
      final id = tryExtractBridgeId(raw);
      if (id != null) {
        await _safeEval(evalJs, buildJsBridgeResolveScript(id, 'error'));
      }
      return;
    }

    var result = 'error';
    try {
      result = await posterSaver.saveBase64Poster(
        base64Data: req.base64,
        filename: req.filename,
        mimeType: req.mimeType,
      );
    } catch (_) {
      result = 'error';
    }
    await _safeEval(evalJs, buildJsBridgeResolveScript(req.id, result));
  }

  Future<void> handleStorageMessage(
    String raw,
    Future<void> Function(String script) evalJs,
  ) async {
    final req = FlutterStorageRequest.tryParse(raw);
    if (req == null) {
      final id = tryExtractBridgeId(raw);
      if (id != null) {
        await _safeEval(evalJs, buildJsBridgeResolveScript(id, null));
      }
      return;
    }

    String? result;
    try {
      switch (req.action) {
        case StorageAction.load:
          result = await stateStorage.loadStateJson();
        case StorageAction.save:
          final saved = await stateStorage.saveStateJson(req.payload!);
          result = saved ? 'ok' : 'error';
      }
    } catch (_) {
      result = req.action == StorageAction.load ? null : 'error';
    }
    await _safeEval(evalJs, buildJsBridgeResolveScript(req.id, result));
  }

  Future<void> _safeEval(
    Future<void> Function(String script) evalJs,
    String script,
  ) async {
    try {
      await evalJs(script);
    } catch (_) {
      // WebView may have been disposed before async work completed.
    }
  }
}

typedef WebViewPlaceholderBuilder = Widget Function(
  BuildContext context,
  VoidCallback onReady,
);

class PosterHomePage extends StatefulWidget {
  const PosterHomePage({
    super.key,
    this.posterSaver,
    this.stateStorage,
    this.webViewBuilder,
  });

  final PosterSaver? posterSaver;
  final StateStorage? stateStorage;
  final WebViewPlaceholderBuilder? webViewBuilder;

  @override
  State<PosterHomePage> createState() => _PosterHomePageState();
}

class _PosterHomePageState extends State<PosterHomePage> {
  static const Color _lightBg = Color(0xFFEEF2F9);
  static const Color _darkBg = Color(0xFF060B18);

  late final PosterBridgeHandler _bridge;
  ImagePicker? _imagePicker;
  WebViewController? _controller;
  bool _isLoading = true;
  bool _controllerInitialized = false;

  @override
  void initState() {
    super.initState();
    final saver = widget.posterSaver ??
        PosterSaver(
          shareLauncher: SharePlusLauncher(
            shareOriginProvider: _sharePositionOrigin,
          ),
        );
    final storage = widget.stateStorage ?? StateStorage();
    _bridge = PosterBridgeHandler(
      posterSaver: saver,
      stateStorage: storage,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controllerInitialized && widget.webViewBuilder == null) {
      _controllerInitialized = true;
      _initWebViewController();
    }
  }

  Rect? _sharePositionOrigin() {
    if (!mounted) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || box.size.isEmpty) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _initWebViewController() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(isDark ? _darkBg : _lightBg)
      ..addJavaScriptChannel(
        'FlutterSaver',
        onMessageReceived: (JavaScriptMessage message) {
          _bridge.handleSaverMessage(
            message.message,
            (script) => _evalInWebView(script),
          );
        },
      )
      ..addJavaScriptChannel(
        'FlutterStorage',
        onMessageReceived: (JavaScriptMessage message) {
          _bridge.handleStorageMessage(
            message.message,
            (script) => _evalInWebView(script),
          );
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) => _markReady(),
          onWebResourceError: (_) => _markReady(),
        ),
      );

    if (!kIsWeb && Platform.isAndroid) {
      final platform = controller.platform;
      if (platform is AndroidWebViewController) {
        platform.setOnShowFileSelector(_pickAndroidImage);
      }
    }

    controller.loadFlutterAsset('assets/web/index.html');
    _controller = controller;
  }

  Future<void> _evalInWebView(String script) async {
    final controller = _controller;
    if (!mounted || controller == null) return;
    await controller.runJavaScript(script);
  }

  Future<List<String>> _pickAndroidImage(FileSelectorParams params) async {
    try {
      final picker = _imagePicker ??= ImagePicker();
      final picked = await picker.pickImage(source: ImageSource.gallery);
      if (picked != null && picked.path.isNotEmpty) {
        return [File(picked.path).uri.toString()];
      }
    } catch (_) {
      // User cancelled or picker unavailable.
    }
    return const [];
  }

  void _markReady() {
    if (mounted && _isLoading) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? _darkBg : _lightBg;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: widget.webViewBuilder != null
                  ? widget.webViewBuilder!(context, _markReady)
                  : WebViewWidget(controller: _controller!),
            ),
            if (_isLoading)
              ColoredBox(
                color: bgColor,
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:app_links/app_links.dart';

typedef LinkStream = Stream<Uri>;

class DeepLinkService {
  DeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;
  final StreamController<String> _boardCodes = StreamController.broadcast();
  StreamSubscription<Uri>? _subscription;

  Stream<String> get boardCodes => _boardCodes.stream;

  Future<void> start() async {
    final initial = await _appLinks.getInitialLink();
    _emitBoardCode(initial);
    _subscription = _appLinks.uriLinkStream.listen(_emitBoardCode);
  }

  static String? parseBoardCode(Uri? uri) {
    if (uri == null) return null;

    final boardQuery = uri.queryParameters['board']?.trim();
    if (_isValidCode(boardQuery)) return boardQuery;

    final segments = uri.pathSegments;
    if (segments.length >= 2 &&
        (segments.first == 'room' || segments.first == 'board')) {
      final code = segments[1].trim();
      if (_isValidCode(code)) return code;
    }

    if (uri.scheme == 'traceball') {
      final code = uri.host == 'board'
          ? (segments.isNotEmpty ? segments.first : '')
          : (segments.length >= 2 && segments.first == 'board'
                ? segments[1]
                : '');
      final normalized = code.toString().trim();
      if (_isValidCode(normalized)) return normalized;
    }

    return null;
  }

  static bool _isValidCode(String? code) {
    if (code == null || code.isEmpty) return false;
    return RegExp(r'^[A-Za-z0-9_-]{6,32}$').hasMatch(code);
  }

  void _emitBoardCode(Uri? uri) {
    final code = parseBoardCode(uri);
    if (code != null) {
      _boardCodes.add(code);
    }
  }

  void dispose() {
    unawaited(_subscription?.cancel());
    unawaited(_boardCodes.close());
  }
}

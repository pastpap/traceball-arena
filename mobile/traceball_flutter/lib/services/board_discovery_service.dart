import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/board_summary.dart';

class BoardDiscoveryService {
  BoardDiscoveryService({required String baseUrl, http.Client? httpClient})
    : _baseUri = Uri.parse(baseUrl),
      _httpClient = httpClient ?? http.Client(),
      _ownsHttpClient = httpClient == null;

  final Uri _baseUri;
  final http.Client _httpClient;
  final bool _ownsHttpClient;

  Future<List<BoardSummary>> fetchBoards({String? clientId}) async {
    final params = <String, String>{};
    final trimmedClientId = clientId?.trim();
    if (trimmedClientId != null && trimmedClientId.isNotEmpty) {
      params['clientId'] = trimmedClientId;
    }

    final response = await _httpClient.get(
      _baseUri.replace(path: '/api/rooms', queryParameters: params),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Unable to load boards (${response.statusCode}). Please try again.',
      );
    }

    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    final rooms = payload['rooms'] as List<dynamic>? ?? const <dynamic>[];
    return rooms
        .map(
          (entry) => BoardSummary.fromJson(
            (entry as Map<Object?, Object?>).cast<String, dynamic>(),
          ),
        )
        .toList(growable: false);
  }

  void dispose() {
    if (_ownsHttpClient) {
      _httpClient.close();
    }
  }
}

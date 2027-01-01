import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:traceball_flutter/services/board_discovery_service.dart';

void main() {
  test('fetches and decodes board summaries from /api/rooms', () async {
    final service = BoardDiscoveryService(
      baseUrl: 'https://traceball.example',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/rooms');
        expect(request.url.queryParameters['clientId'], 'flutter-client');
        return http.Response(
          jsonEncode({
            'rooms': [
              {
                'roomId': 'ABC12345',
                'url': 'https://traceball.example/?board=ABC12345',
                'state': 'SessionActive',
                'status': 'playing',
                'players': {
                  'p1': {'name': 'Blue', 'status': 'active'},
                  'p2': {'name': 'Red', 'status': 'active'},
                },
                'occupancy': {
                  'activeCount': 2,
                  'occupiedCount': 2,
                  'vacantCount': 0,
                },
                'score': {'p1': 3, 'p2': 1},
                'moveCount': 18,
                'lastActivityAt': 1000,
                'expiresAt': 2000,
              },
            ],
          }),
          200,
          headers: const {'content-type': 'application/json'},
        );
      }),
    );

    final boards = await service.fetchBoards(clientId: 'flutter-client');
    expect(boards, hasLength(1));
    expect(boards.single.roomId, 'ABC12345');
    expect(boards.single.state, 'SessionActive');
    expect(boards.single.isFull, isTrue);
    expect(boards.single.blueScore, 3);
    expect(boards.single.redScore, 1);
  });
}

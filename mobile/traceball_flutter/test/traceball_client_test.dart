import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traceball_flutter/services/traceball_client.dart';

class _FakeSocket implements TraceballSocket {
  final StreamController<dynamic> _inbound = StreamController<dynamic>();
  final List<String> sent = <String>[];
  bool closed = false;

  @override
  Stream<dynamic> get stream => _inbound.stream;

  @override
  Future<void> get ready => Future<void>.value();

  List<Map<String, dynamic>> get sentMessages => sent
      .map((raw) => jsonDecode(raw) as Map<String, dynamic>)
      .toList(growable: false);

  bool get sinkClosed => closed;

  @override
  void send(String message) {
    sent.add(message);
  }

  @override
  Future<void> close() async {
    closed = true;
  }

  void serverMessage(Map<String, dynamic> payload) {
    _inbound.add(jsonEncode(payload));
  }

  Future<void> closeFromServer() => _inbound.close();
}

void main() {
  test(
    'createBoard reads boardCode fallback from production contract',
    () async {
      final client = TraceballClient(
        baseUrl: 'https://traceball.example',
        httpClient: MockClient((request) async {
          expect(request.url.path, '/api/rooms');
          return http.Response(
            jsonEncode({'boardCode': 'AbCdE123', 'inviteUrl': 'https://x'}),
            200,
            headers: const {'content-type': 'application/json'},
          );
        }),
      );

      final code = await client.createBoard(clientId: 'flutter-client');
      expect(code, 'AbCdE123');
      client.dispose();
    },
  );

  test('openBoard keeps server case-sensitive board code', () async {
    final channels = <_FakeSocket>[];
    final client = TraceballClient(
      baseUrl: 'https://traceball.example',
      socketConnector: (_) {
        final channel = _FakeSocket();
        channels.add(channel);
        return channel;
      },
    );

    await client.openBoard(
      boardCode: 'aBcD12xY',
      clientId: 'flutter-client',
      name: 'Stefan',
    );

    expect(channels.single.sentMessages.first['roomId'], 'aBcD12xY');
    client.dispose();
  });

  test('supports waiting-list commands and ack state', () async {
    final channels = <_FakeSocket>[];
    final client = TraceballClient(
      baseUrl: 'https://traceball.example',
      socketConnector: (_) {
        final channel = _FakeSocket();
        channels.add(channel);
        return channel;
      },
    );

    await client.openBoard(
      boardCode: 'ABCDEF12',
      clientId: 'flutter-client',
      name: 'Stefan',
    );

    expect(channels.single.sentMessages.first['type'], 'watch');

    client.joinWaitingList();
    expect(channels.single.sentMessages.last['type'], 'joinWaitingList');
    channels.single.serverMessage({'type': 'waitingListJoined'});
    await Future<void>.delayed(Duration.zero);
    expect(client.waitingListMember, isTrue);

    client.leaveWaitingList();
    expect(channels.single.sentMessages.last['type'], 'leaveWaitingList');
    channels.single.serverMessage({'type': 'waitingListLeft'});
    await Future<void>.delayed(Duration.zero);
    expect(client.waitingListMember, isFalse);

    client.dispose();
  });

  test('reconnects after websocket close while app is active', () async {
    final channels = <_FakeSocket>[];
    final client = TraceballClient(
      baseUrl: 'https://traceball.example',
      reconnectBaseDelay: const Duration(milliseconds: 20),
      reconnectMaxDelay: const Duration(milliseconds: 40),
      socketConnector: (_) {
        final channel = _FakeSocket();
        channels.add(channel);
        return channel;
      },
    );

    await client.openBoard(
      boardCode: 'ABCDEF12',
      clientId: 'flutter-client',
      name: 'Stefan',
    );
    await channels.first.closeFromServer();

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(channels.length, greaterThanOrEqualTo(2));
    expect(channels[1].sentMessages.first['type'], 'watch');

    client.dispose();
  });

  test('pauses reconnect in background and resumes on foreground', () async {
    final channels = <_FakeSocket>[];
    final client = TraceballClient(
      baseUrl: 'https://traceball.example',
      reconnectBaseDelay: const Duration(milliseconds: 20),
      reconnectMaxDelay: const Duration(milliseconds: 40),
      socketConnector: (_) {
        final channel = _FakeSocket();
        channels.add(channel);
        return channel;
      },
    );

    await client.openBoard(
      boardCode: 'ABCDEF12',
      clientId: 'flutter-client',
      name: 'Stefan',
    );

    client.setAppActive(false);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(client.connected, isFalse);
    expect(channels.first.sinkClosed, isTrue);

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(channels.length, 1);

    client.setAppActive(true);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(channels.length, greaterThanOrEqualTo(2));

    client.dispose();
  });

  test('local game runtime supports play controls and legal moves', () async {
    final client = TraceballClient.localGame(blueName: 'Blue', redName: 'Red');
    await client.openBoard(boardCode: 'LOCAL', clientId: 'local', name: 'Blue');

    final start = client.snapshot!;
    expect(client.isLocalGame, isTrue);
    expect(start.status, 'playing');
    expect(start.legalMoves, isNotEmpty);

    client.pause();
    expect(client.snapshot!.status, 'paused');
    client.resume();
    expect(client.snapshot!.status, 'playing');

    final firstMove = start.legalMoves.first;
    client.moveTo(firstMove);
    final afterMove = client.snapshot!;
    expect(afterMove.version, greaterThan(start.version));
    expect(afterMove.moves.length, 1);
    expect(client.error, isNull);
    client.nextRound();
    expect(client.error, 'Round is still in progress.');

    client.dispose();
  });
}

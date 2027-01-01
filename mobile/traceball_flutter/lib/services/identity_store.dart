import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

class AnonymousIdentity {
  const AnonymousIdentity({required this.clientId, required this.name});

  final String clientId;
  final String name;
}

class IdentityStore {
  static const _clientIdKey = 'traceballFlutterClientId';
  static const _nameKey = 'traceballFlutterPlayerName';

  Future<AnonymousIdentity> load() async {
    final preferences = await SharedPreferences.getInstance();
    var clientId = preferences.getString(_clientIdKey)?.trim() ?? '';
    if (clientId.isEmpty) {
      clientId = _newClientId();
      await preferences.setString(_clientIdKey, clientId);
    }
    return AnonymousIdentity(
      clientId: clientId,
      name: preferences.getString(_nameKey)?.trim() ?? 'Player',
    );
  }

  Future<void> saveName(String name) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _nameKey,
      name.trim().isEmpty ? 'Player' : name.trim(),
    );
  }

  String _newClientId() {
    final random = Random.secure();
    final entropy = List<String>.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
      growable: false,
    ).join();
    return 'flutter-${DateTime.now().millisecondsSinceEpoch}-$entropy';
  }
}

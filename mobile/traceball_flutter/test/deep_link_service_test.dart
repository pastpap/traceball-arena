import 'package:flutter_test/flutter_test.dart';
import 'package:traceball_flutter/services/deep_link_service.dart';

void main() {
  test('parses board code from query parameter link', () {
    final code = DeepLinkService.parseBoardCode(
      Uri.parse(
        'https://traceball-arena-production.up.railway.app/?board=aBc123xY',
      ),
    );
    expect(code, 'aBc123xY');
  });

  test('parses board code from /room path', () {
    final code = DeepLinkService.parseBoardCode(
      Uri.parse(
        'https://traceball-arena-production.up.railway.app/room/rOoM123',
      ),
    );
    expect(code, 'rOoM123');
  });

  test('parses board code from traceball custom scheme', () {
    final code = DeepLinkService.parseBoardCode(
      Uri.parse('traceball://board/aBcD12xY'),
    );
    expect(code, 'aBcD12xY');
  });

  test('parses board code from traceball custom scheme path format', () {
    final code = DeepLinkService.parseBoardCode(
      Uri.parse('traceball://open/board/AaBb12Cc'),
    );
    expect(code, 'AaBb12Cc');
  });

  test('rejects invalid board codes', () {
    final code = DeepLinkService.parseBoardCode(
      Uri.parse('https://traceball-arena-production.up.railway.app/?board=***'),
    );
    expect(code, isNull);
  });
}

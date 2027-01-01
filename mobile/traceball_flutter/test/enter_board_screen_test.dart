import 'package:flutter_test/flutter_test.dart';
import 'package:traceball_flutter/screens/enter_board_screen.dart';

void main() {
  test('manual board code input preserves mixed case', () {
    final code = EnterBoardScreen.parseBoardCodeInput('  aBcD12xY  ');
    expect(code, 'aBcD12xY');
  });

  test('manual board code input rejects invalid characters', () {
    final code = EnterBoardScreen.parseBoardCodeInput('bad***code');
    expect(code, isNull);
  });
}

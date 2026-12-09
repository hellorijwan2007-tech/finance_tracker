import 'package:flutter_test/flutter_test.dart';
import 'package:finance_tracker/core/utils/currency_formatter.dart';

void main() {
  group('formatNprAmount', () {
    test('formats paisa as Nepalese rupees with Indian digit grouping', () {
      expect(formatNprAmount(12345678), 'रु 1,23,456.78');
    });

    test('formats zero correctly', () {
      expect(formatNprAmount(0), 'रु 0.00');
    });

    test('formats negative balances correctly', () {
      expect(formatNprAmount(-12550), '-रु 125.50');
    });
  });
}

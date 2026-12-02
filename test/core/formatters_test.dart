import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sat_cashback/core/format/formatters.dart';
import 'package:sat_cashback/core/network/api_client.dart';

String _plain(String value) => value.replaceAll(' ', ' ');

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  group('parseMoneyToCents (mesma regra do React)', () {
    test('aceita vírgula, ponto decimal e milhar', () {
      expect(parseMoneyToCents('12,34'), 1234);
      expect(parseMoneyToCents('12.34'), 1234);
      expect(parseMoneyToCents('1.234,56'), 123456);
      expect(parseMoneyToCents(' 10 '), 1000);
      expect(parseMoneyToCents('0,5'), 50);
    });

    test('rejeita valores inválidos, zero e mais de 2 casas', () {
      expect(parseMoneyToCents(''), isNull);
      expect(parseMoneyToCents('abc'), isNull);
      expect(parseMoneyToCents('0'), isNull);
      expect(parseMoneyToCents('-5'), isNull);
      expect(parseMoneyToCents('1,234'), isNull);
    });
  });

  test('formata reais e centavos', () {
    expect(_plain(money(1234.5)), r'R$ 1.234,50');
    expect(_plain(money('99.9')), r'R$ 99,90');
    expect(_plain(cents('123456')), r'R$ 1.234,56');
    expect(money(null), '—');
    expect(cents(null), '—');
    expect(percentPoints(2.5), '2,5%');
  });

  test('datas da API', () {
    expect(brDate('2026-11-28'), '28/11/2026');
    expect(brDate('2026-11-28T10:00:00.000Z'), '28/11/2026');
    expect(brDate(null), '—');
    expect(apiDate(DateTime(2026, 1, 5)), '2026-01-05');
    expect(parseApiDate('2026-02-30'), isNotNull);
    expect(parseApiDate('28/11/2026'), isNull);
  });

  test('isoUtcMillis atende ao formato validado em /campaigns', () {
    final value = isoUtcMillis(DateTime.utc(2026, 11, 28, 15, 4, 5, 123, 456));
    expect(value, '2026-11-28T15:04:05.123Z');
    expect(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{3})?Z$').hasMatch(isoUtcMillis(DateTime.now())), isTrue);
  });

  test('aniversário no mês e iniciais', () {
    final today = DateTime(2026, 11, 28);
    expect(birthdayThisMonth('1990-11-03', today: today), isTrue);
    expect(birthdayThisMonth('03/11/1990', today: today), isTrue);
    expect(birthdayThisMonth('1990-10-03', today: today), isFalse);
    expect(birthdayThisMonth(null, today: today), isFalse);
    expect(initials('maria da silva'), 'MD');
    expect(initials(null), '?');
  });

  test('conversões tolerantes a texto do ERP', () {
    expect(asNum('12.5'), 12.5);
    expect(asNum(3), 3);
    expect(asNum(''), isNull);
    expect(asInt('42'), 42);
    expect(asText(''), isNull);
  });

  test('cleanQuery remove filtros vazios e mantém zero', () {
    expect(cleanQuery({'q': '', 'city': '  ', 'offset': 0, 'branch': null, 'sort': 'recent'}), {'offset': '0', 'sort': 'recent'});
  });
}

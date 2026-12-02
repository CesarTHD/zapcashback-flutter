import 'package:intl/intl.dart';

/// Linha genérica devolvida pela API (as consultas ao ERP retornam colunas em
/// maiúsculas, e valores exatos podem vir como texto).
typedef Json = Map<String, dynamic>;

final NumberFormat _currency = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$');
final NumberFormat _integer = NumberFormat.decimalPattern('pt_BR');
final NumberFormat _decimal = NumberFormat.decimalPattern('pt_BR')..maximumFractionDigits = 3;
final NumberFormat _percent = NumberFormat.percentPattern('pt_BR')..maximumFractionDigits = 1;
final NumberFormat _compact = NumberFormat.compact(locale: 'pt_BR');

/// Converte número ou texto numérico vindo da API. Devolve `null` quando vazio ou inválido.
num? asNum(dynamic value) {
  if (value == null) return null;
  if (value is num) return value;
  if (value is String) return num.tryParse(value.trim());
  return null;
}

int? asInt(dynamic value) => asNum(value)?.toInt();

String? asText(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

Json asJson(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Json> asJsonList(dynamic value) => value is List ? value.map(asJson).toList() : <Json>[];

/// Valor em reais. `null` vira "—".
String money(dynamic value) {
  if (value == null) return '—';
  final number = asNum(value);
  return number == null ? '—' : _currency.format(number);
}

/// Valor em centavos exibido em reais.
String cents(dynamic value) {
  if (value == null) return '—';
  final number = asNum(value);
  return number == null ? '—' : _currency.format(number / 100);
}

String integer(dynamic value) {
  final number = asNum(value);
  return number == null ? '—' : _integer.format(number);
}

String decimal(dynamic value) {
  final number = asNum(value);
  return number == null ? '—' : _decimal.format(number);
}

String percent(num? ratio) => ratio == null ? '—' : _percent.format(ratio);

String compact(num value) => _compact.format(value);

/// Percentual já expresso em pontos (ex.: 5 → "5%").
String percentPoints(dynamic value) {
  final number = asNum(value);
  return number == null ? '—' : '${_decimal.format(number)}%';
}

/// "2026-11-28" (ou ISO com hora) → "28/11/2026".
String brDate(dynamic value) {
  final text = asText(value);
  if (text == null) return '—';
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (match == null) return text;
  return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
}

/// Data e hora ISO → "28/11/2026 14:05" no fuso local.
String brDateTime(dynamic value) {
  final text = asText(value);
  if (text == null) return '—';
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return text;
  return DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(parsed.toLocal());
}

/// "12,34", "1.234,56" ou "12.34" → centavos; `null` se inválido ou não positivo.
/// Mesma regra do frontend React (`parseMoney`).
int? parseMoneyToCents(String value) {
  final normalized =
      value.trim().replaceAll(RegExp(r'\s'), '').replaceAllMapped(RegExp(r'\.(?=\d{3}(\D|$))'), (_) => '').replaceFirst(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) return null;
  final number = double.parse(normalized);
  final result = (number * 100).round();
  return result > 0 && result <= 9007199254740991 ? result : null;
}

/// O backend calcula datas no fuso de São Paulo (UTC−3, sem horário de verão).
DateTime saoPauloToday() {
  final now = DateTime.now().toUtc().subtract(const Duration(hours: 3));
  return DateTime(now.year, now.month, now.day);
}

/// Data no formato aceito pela API (`yyyy-MM-dd`).
String apiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

DateTime? parseApiDate(String? value) {
  if (value == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
  return DateTime.tryParse(value);
}

/// Instante em UTC com milissegundos, no formato validado pela API de campanhas
/// (`2026-11-28T15:00:00.000Z`).
String isoUtcMillis(DateTime instant) {
  final utc = instant.toUtc();
  final truncated = DateTime.utc(utc.year, utc.month, utc.day, utc.hour, utc.minute, utc.second, utc.millisecond);
  return truncated.toIso8601String();
}

bool birthdayThisMonth(dynamic value, {DateTime? today}) {
  final text = asText(value) ?? '';
  final month = RegExp(r'^\d{4}-(\d{2})-\d{2}').firstMatch(text)?.group(1) ?? RegExp(r'^\d{2}/(\d{2})/\d{4}').firstMatch(text)?.group(1);
  return month != null && int.parse(month) == (today ?? DateTime.now()).month;
}

String initials(String? name) {
  final parts = (name ?? '?').trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2);
  final result = parts.map((part) => part[0]).join().toUpperCase();
  return result.isEmpty ? '?' : result;
}

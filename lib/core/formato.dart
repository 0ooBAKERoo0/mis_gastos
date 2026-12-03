import 'package:intl/intl.dart';

final _moneda = NumberFormat.currency(locale: 'es_MX', symbol: r'$', decimalDigits: 2);

/// 950000 centavos -> "$9,500.00"
String formatoMoneda(int centavos) => _moneda.format(centavos / 100);

/// "9,500.50" -> 950050 centavos. Regresa null si no es un monto válido.
int? textoACentavos(String texto) {
  final limpio = texto.replaceAll(',', '').replaceAll(r'$', '').trim();
  final valor = double.tryParse(limpio);
  if (valor == null || valor <= 0) return null;
  return (valor * 100).round();
}

/// DateTime(2026, 12) -> "Diciembre de 2026"
String formatoMes(DateTime mes) {
  final texto = DateFormat.yMMMM('es_MX').format(mes);
  return texto[0].toUpperCase() + texto.substring(1);
}

/// DateTime(2026, 12, 3) -> "3 de dic"
String formatoDia(DateTime fecha) => DateFormat("d 'de' MMM", 'es_MX').format(fecha);

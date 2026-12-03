import 'package:flutter/material.dart';

/// Guardamos en la base de datos solo la "clave" del ícono (texto)
/// y aquí la convertimos al ícono real. Así Flutter puede optimizar
/// los íconos al compilar la versión final (release).
const iconosCategoria = <String, IconData>{
  'comida': Icons.restaurant,
  'pasajes': Icons.directions_bus,
  'pagos': Icons.receipt_long,
  'servicios': Icons.bolt,
  'salud': Icons.local_hospital,
  'entretenimiento': Icons.sports_esports,
  'compras': Icons.shopping_bag,
  'otros': Icons.category,
  'sueldo': Icons.work,
  'extra': Icons.attach_money,
  // Metas
  'ahorro': Icons.savings,
  'imprevistos': Icons.health_and_safety,
  'meta': Icons.flag,
};

IconData iconoDe(String clave) => iconosCategoria[clave] ?? Icons.category;

/// Tipos de cuenta: clave -> nombre que ve el usuario.
const tiposCuenta = <String, String>{
  'efectivo': 'Efectivo',
  'debito': 'Débito',
  'credito': 'Crédito',
  'ahorro': 'Ahorro',
};

IconData iconoDeCuenta(String tipo) => switch (tipo) {
      'debito' => Icons.credit_card,
      'credito' => Icons.credit_score,
      'ahorro' => Icons.account_balance,
      _ => Icons.payments,
    };

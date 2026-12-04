import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/data/database.dart';

/// Una sola base de datos para toda la app.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// El mes que estás viendo. Lo comparten Movimientos, Gráficas y Presupuestos.
class MesSeleccionado extends Notifier<DateTime> {
  @override
  DateTime build() {
    final hoy = DateTime.now();
    return DateTime(hoy.year, hoy.month);
  }

  void mover(int meses) => state = DateTime(state.year, state.month + meses);
}

final mesSeleccionadoProvider =
    NotifierProvider<MesSeleccionado, DateTime>(MesSeleccionado.new);

final categoriasProvider =
    StreamProvider.family<List<Categoria>, bool>((ref, esIngreso) {
  return ref.watch(databaseProvider).verCategorias(esIngreso);
});

final cuentasProvider = StreamProvider<List<Cuenta>>((ref) {
  return ref.watch(databaseProvider).verCuentas();
});

final cuentasConSaldoProvider = StreamProvider<List<CuentaConSaldo>>((ref) {
  return ref.watch(databaseProvider).verCuentasConSaldo();
});

final movimientosDelMesProvider =
    StreamProvider.family<List<MovimientoConCategoria>, DateTime>((ref, mes) {
  return ref.watch(databaseProvider).verMovimientosDelMes(mes);
});

final movimientosEntreProvider = StreamProvider.family<List<Movimiento>,
    ({DateTime inicio, DateTime fin})>((ref, rango) {
  return ref.watch(databaseProvider).verMovimientosEntre(rango.inicio, rango.fin);
});

final presupuestosProvider = StreamProvider<List<Presupuesto>>((ref) {
  return ref.watch(databaseProvider).verPresupuestos();
});

final metasProvider = StreamProvider<List<Meta>>((ref) {
  return ref.watch(databaseProvider).verMetas();
});

final recurrentesProvider = StreamProvider<List<RecurrenteConDetalle>>((ref) {
  return ref.watch(databaseProvider).verRecurrentes();
});

/// ¿Hay PIN configurado?
final pinActivoProvider = StreamProvider<bool>((ref) {
  return ref.watch(databaseProvider).verPreferencia('pin_hash').map((v) => v != null);
});

/// ¿Desbloquear también con huella?
final huellaActivaProvider = StreamProvider<bool>((ref) {
  return ref.watch(databaseProvider).verPreferencia('huella').map((v) => v == 'si');
});

/// ¿Recordatorios (notificaciones) encendidos?
final recordatoriosProvider = StreamProvider<bool>((ref) {
  return ref.watch(databaseProvider).verPreferencia('recordatorios').map((v) => v == 'si');
});

/// Tema elegido en Ajustes: sistema (por defecto), claro u oscuro.
final temaProvider = StreamProvider<ThemeMode>((ref) {
  return ref.watch(databaseProvider).verPreferencia('tema').map((valor) => switch (valor) {
        'claro' => ThemeMode.light,
        'oscuro' => ThemeMode.dark,
        _ => ThemeMode.system,
      });
});

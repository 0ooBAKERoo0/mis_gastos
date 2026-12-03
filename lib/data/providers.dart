import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/data/database.dart';

/// Una sola base de datos para toda la app.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Categorías de gasto (false) o de ingreso (true).
final categoriasProvider =
    StreamProvider.family<List<Categoria>, bool>((ref, esIngreso) {
  return ref.watch(databaseProvider).verCategorias(esIngreso);
});

/// Movimientos del mes indicado. Cuando agregas o borras uno,
/// la pantalla se actualiza sola.
final movimientosDelMesProvider =
    StreamProvider.family<List<MovimientoConCategoria>, DateTime>((ref, mes) {
  return ref.watch(databaseProvider).verMovimientosDelMes(mes);
});

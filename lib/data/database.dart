import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

// Este archivo lo genera build_runner. No lo edites a mano.
part 'database.g.dart';

// ─────────────────────────── TABLAS ───────────────────────────

/// Dónde está el dinero (efectivo, débito, tarjeta...).
/// En la fase 1 solo usamos una cuenta: "Efectivo".
@DataClassName('Cuenta')
class Cuentas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 50)();

  /// Saldo con el que empieza la cuenta, en centavos.
  IntColumn get saldoInicial => integer().withDefault(const Constant(0))();
}

/// Categorías de gasto o de ingreso (Comida, Pasajes, Sueldo...).
@DataClassName('Categoria')
class Categorias extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 40)();
  BoolColumn get esIngreso => boolean().withDefault(const Constant(false))();

  /// Clave del ícono. Ver lib/core/iconos.dart.
  TextColumn get icono => text()();

  /// Color en formato 0xAARRGGBB.
  IntColumn get color => integer()();
}

/// Cada gasto o ingreso que registras.
@DataClassName('Movimiento')
class Movimientos extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cuentaId => integer().references(Cuentas, #id)();
  IntColumn get categoriaId => integer().references(Categorias, #id)();
  BoolColumn get esIngreso => boolean()();

  /// Monto en CENTAVOS y siempre positivo. 9500 pesos = 950000.
  /// Se guarda como entero para evitar errores de redondeo.
  IntColumn get monto => integer()();
  DateTimeColumn get fecha => dateTime()();
  TextColumn get nota => text().nullable()();
}

/// Un movimiento junto con su categoría, para mostrarlo en la lista.
class MovimientoConCategoria {
  const MovimientoConCategoria(this.movimiento, this.categoria);
  final Movimiento movimiento;
  final Categoria categoria;
}

// ─────────────────────────── BASE DE DATOS ───────────────────────────

@DriftDatabase(tables: [Cuentas, Categorias, Movimientos])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'mis_gastos'));

  /// Súbelo a 2, 3... cada vez que cambies las tablas (y agrega una migración).
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _cargarDatosIniciales();
        },
        beforeOpen: (details) async {
          // Hace que SQLite respete las relaciones entre tablas.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Solo se ejecuta la primera vez que se crea la base de datos.
  Future<void> _cargarDatosIniciales() async {
    await into(cuentas).insert(CuentasCompanion.insert(nombre: 'Efectivo'));

    await batch((b) {
      b.insertAll(categorias, [
        // Gastos
        CategoriasCompanion.insert(nombre: 'Comida', icono: 'comida', color: 0xFFEF6C00),
        CategoriasCompanion.insert(nombre: 'Pasajes', icono: 'pasajes', color: 0xFF1E88E5),
        CategoriasCompanion.insert(nombre: 'Pagos', icono: 'pagos', color: 0xFF8E24AA),
        CategoriasCompanion.insert(nombre: 'Servicios', icono: 'servicios', color: 0xFFF9A825),
        CategoriasCompanion.insert(nombre: 'Salud', icono: 'salud', color: 0xFFE53935),
        CategoriasCompanion.insert(nombre: 'Entretenimiento', icono: 'entretenimiento', color: 0xFF00897B),
        CategoriasCompanion.insert(nombre: 'Compras', icono: 'compras', color: 0xFFD81B60),
        CategoriasCompanion.insert(nombre: 'Otros', icono: 'otros', color: 0xFF757575),
        // Ingresos
        CategoriasCompanion.insert(
            nombre: 'Sueldo', icono: 'sueldo', color: 0xFF2E7D32, esIngreso: const Value(true)),
        CategoriasCompanion.insert(
            nombre: 'Extra', icono: 'extra', color: 0xFF00ACC1, esIngreso: const Value(true)),
      ]);
    });
  }

  // ─────────── Consultas ───────────

  /// Categorías de gasto (false) o de ingreso (true). Se actualiza sola.
  Stream<List<Categoria>> verCategorias(bool esIngreso) {
    return (select(categorias)
          ..where((c) => c.esIngreso.equals(esIngreso))
          ..orderBy([(c) => OrderingTerm.asc(c.id)]))
        .watch();
  }

  /// Movimientos de un mes, del más reciente al más antiguo. Se actualiza sola.
  Stream<List<MovimientoConCategoria>> verMovimientosDelMes(DateTime mes) {
    final inicio = DateTime(mes.year, mes.month, 1);
    final fin = DateTime(mes.year, mes.month + 1, 1);

    final consulta = select(movimientos).join([
      innerJoin(categorias, categorias.id.equalsExp(movimientos.categoriaId)),
    ])
      ..where(movimientos.fecha.isBiggerOrEqualValue(inicio) &
          movimientos.fecha.isSmallerThanValue(fin))
      ..orderBy([
        OrderingTerm.desc(movimientos.fecha),
        OrderingTerm.desc(movimientos.id),
      ]);

    return consulta.watch().map((filas) => filas
        .map((f) => MovimientoConCategoria(
              f.readTable(movimientos),
              f.readTable(categorias),
            ))
        .toList());
  }

  Future<Cuenta> cuentaPrincipal() => (select(cuentas)..limit(1)).getSingle();

  Future<int> agregarMovimiento(MovimientosCompanion movimiento) =>
      into(movimientos).insert(movimiento);

  Future<int> borrarMovimiento(int id) =>
      (delete(movimientos)..where((t) => t.id.equals(id))).go();

  /// Para el botón "Deshacer" después de borrar.
  Future<int> restaurarMovimiento(Movimiento movimiento) =>
      into(movimientos).insert(movimiento);
}

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

// Este archivo lo genera build_runner. No lo edites a mano.
part 'database.g.dart';

// ─────────────────────────── TABLAS ───────────────────────────

/// Dónde está el dinero (efectivo, débito, crédito, ahorro).
@DataClassName('Cuenta')
class Cuentas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 50)();

  /// Saldo con el que empieza la cuenta, en centavos.
  IntColumn get saldoInicial => integer().withDefault(const Constant(0))();

  /// efectivo, debito, credito o ahorro. (Nueva en la versión 2)
  TextColumn get tipo => text().withDefault(const Constant('efectivo'))();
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
  IntColumn get monto => integer()();
  DateTimeColumn get fecha => dateTime()();
  TextColumn get nota => text().nullable()();
}

/// Dinero que pasas de una cuenta a otra. No cuenta como gasto ni ingreso.
/// (Nueva en la versión 2)
@DataClassName('Transferencia')
class Transferencias extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get origenId => integer().references(Cuentas, #id)();
  IntColumn get destinoId => integer().references(Cuentas, #id)();
  IntColumn get monto => integer()();
  DateTimeColumn get fecha => dateTime()();
  TextColumn get nota => text().nullable()();
}

/// Límite mensual de gasto por categoría. Una fila por categoría.
/// (Nueva en la versión 2)
@DataClassName('Presupuesto')
class Presupuestos extends Table {
  IntColumn get categoriaId => integer().references(Categorias, #id)();
  IntColumn get montoLimite => integer()();

  @override
  Set<Column> get primaryKey => {categoriaId};
}

/// Metas de ahorro y apartados (Ahorros, Imprevistos...).
/// (Nueva en la versión 2)
@DataClassName('Meta')
class Metas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 40)();
  IntColumn get objetivo => integer()();
  IntColumn get ahorrado => integer().withDefault(const Constant(0))();
  TextColumn get icono => text().withDefault(const Constant('meta'))();
  IntColumn get color => integer().withDefault(const Constant(0xFF00897B))();
}

// ─────────────────────── CLASES DE APOYO ───────────────────────

/// Un movimiento con su categoría y su cuenta, para mostrarlo en la lista.
class MovimientoConCategoria {
  const MovimientoConCategoria(this.movimiento, this.categoria, this.cuenta);
  final Movimiento movimiento;
  final Categoria categoria;
  final Cuenta cuenta;
}

/// Una cuenta con su saldo actual ya calculado.
class CuentaConSaldo {
  const CuentaConSaldo({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.saldo,
  });
  final int id;
  final String nombre;
  final String tipo;
  final int saldo;
}

/// Primer día del mes y primer día del mes siguiente.
({DateTime inicio, DateTime fin}) rangoDelMes(DateTime fecha) => (
      inicio: DateTime(fecha.year, fecha.month, 1),
      fin: DateTime(fecha.year, fecha.month + 1, 1),
    );

// ─────────────────────────── BASE DE DATOS ───────────────────────────

@DriftDatabase(
  tables: [Cuentas, Categorias, Movimientos, Transferencias, Presupuestos, Metas],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'mis_gastos'));

  /// Versión 1 = Fase 1. Versión 2 = Fase 2 (cuentas con tipo,
  /// transferencias, presupuestos y metas).
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        // Instalación nueva: crea todo desde cero.
        onCreate: (m) async {
          await m.createAll();
          await _cuentaYCategoriasIniciales();
          await _metasIniciales();
        },
        // Ya tenías la app instalada: agrega solo lo nuevo, sin borrar tus datos.
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(cuentas, cuentas.tipo);
            await m.createTable(transferencias);
            await m.createTable(presupuestos);
            await m.createTable(metas);
            await _metasIniciales();
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _cuentaYCategoriasIniciales() async {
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

  /// Las dos metas de tu Excel: Ahorros ($1,500) e Imprevistos ($1,000).
  Future<void> _metasIniciales() async {
    await batch((b) {
      b.insertAll(metas, [
        MetasCompanion.insert(
          nombre: 'Ahorros',
          objetivo: 150000,
          icono: const Value('ahorro'),
          color: const Value(0xFF2E7D32),
        ),
        MetasCompanion.insert(
          nombre: 'Imprevistos',
          objetivo: 100000,
          icono: const Value('imprevistos'),
          color: const Value(0xFFEF6C00),
        ),
      ]);
    });
  }

  // ─────────── Cuentas ───────────

  Stream<List<Cuenta>> verCuentas() =>
      (select(cuentas)..orderBy([(c) => OrderingTerm.asc(c.id)])).watch();

  /// Saldo = saldo inicial + ingresos − gastos − lo que sale + lo que entra.
  Stream<List<CuentaConSaldo>> verCuentasConSaldo() {
    return customSelect(
      'SELECT c.id, c.nombre, c.tipo, c.saldo_inicial '
      '+ COALESCE((SELECT SUM(CASE WHEN m.es_ingreso = 1 THEN m.monto ELSE -m.monto END) '
      'FROM movimientos m WHERE m.cuenta_id = c.id), 0) '
      '- COALESCE((SELECT SUM(t.monto) FROM transferencias t WHERE t.origen_id = c.id), 0) '
      '+ COALESCE((SELECT SUM(t.monto) FROM transferencias t WHERE t.destino_id = c.id), 0) '
      'AS saldo FROM cuentas c ORDER BY c.id',
      readsFrom: {cuentas, movimientos, transferencias},
    ).watch().map((filas) => [
          for (final f in filas)
            CuentaConSaldo(
              id: f.read<int>('id'),
              nombre: f.read<String>('nombre'),
              tipo: f.read<String>('tipo'),
              saldo: f.read<int>('saldo'),
            ),
        ]);
  }

  Future<Cuenta> cuentaPrincipal() => (select(cuentas)..limit(1)).getSingle();

  Future<int> crearCuenta({
    required String nombre,
    required String tipo,
    required int saldoInicial,
  }) {
    return into(cuentas).insert(CuentasCompanion.insert(
      nombre: nombre,
      tipo: Value(tipo),
      saldoInicial: Value(saldoInicial),
    ));
  }

  Future<int> transferir({
    required int origenId,
    required int destinoId,
    required int monto,
    required DateTime fecha,
    String? nota,
  }) {
    return into(transferencias).insert(TransferenciasCompanion.insert(
      origenId: origenId,
      destinoId: destinoId,
      monto: monto,
      fecha: fecha,
      nota: Value(nota),
    ));
  }

  // ─────────── Categorías y movimientos ───────────

  Stream<List<Categoria>> verCategorias(bool esIngreso) {
    return (select(categorias)
          ..where((c) => c.esIngreso.equals(esIngreso))
          ..orderBy([(c) => OrderingTerm.asc(c.id)]))
        .watch();
  }

  Stream<List<MovimientoConCategoria>> verMovimientosDelMes(DateTime mes) {
    final r = rangoDelMes(mes);
    final consulta = select(movimientos).join([
      innerJoin(categorias, categorias.id.equalsExp(movimientos.categoriaId)),
      innerJoin(cuentas, cuentas.id.equalsExp(movimientos.cuentaId)),
    ])
      ..where(movimientos.fecha.isBiggerOrEqualValue(r.inicio) &
          movimientos.fecha.isSmallerThanValue(r.fin))
      ..orderBy([
        OrderingTerm.desc(movimientos.fecha),
        OrderingTerm.desc(movimientos.id),
      ]);

    return consulta.watch().map((filas) => filas
        .map((f) => MovimientoConCategoria(
              f.readTable(movimientos),
              f.readTable(categorias),
              f.readTable(cuentas),
            ))
        .toList());
  }

  /// Para la gráfica de barras de varios meses.
  Stream<List<Movimiento>> verMovimientosEntre(DateTime inicio, DateTime fin) {
    return (select(movimientos)
          ..where((t) => t.fecha.isBiggerOrEqualValue(inicio) & t.fecha.isSmallerThanValue(fin)))
        .watch();
  }

  Future<int> agregarMovimiento(MovimientosCompanion movimiento) =>
      into(movimientos).insert(movimiento);

  Future<int> borrarMovimiento(int id) =>
      (delete(movimientos)..where((t) => t.id.equals(id))).go();

  Future<int> restaurarMovimiento(Movimiento movimiento) =>
      into(movimientos).insert(movimiento);

  // ─────────── Presupuestos ───────────

  Stream<List<Presupuesto>> verPresupuestos() => select(presupuestos).watch();

  Future<void> guardarPresupuesto(int categoriaId, int limite) async {
    await into(presupuestos).insertOnConflictUpdate(
        PresupuestosCompanion.insert(categoriaId: Value(categoriaId), montoLimite: limite),
    );
  }

  Future<void> quitarPresupuesto(int categoriaId) async {
    await (delete(presupuestos)..where((t) => t.categoriaId.equals(categoriaId))).go();
  }

  Future<int?> limiteDe(int categoriaId) async {
    final p = await (select(presupuestos)..where((t) => t.categoriaId.equals(categoriaId)))
        .getSingleOrNull();
    return p?.montoLimite;
  }

  /// Total gastado en una categoría durante el mes de [fecha].
  Future<int> gastadoEnCategoria(int categoriaId, DateTime fecha) async {
    final r = rangoDelMes(fecha);
    final suma = movimientos.monto.sum();
    final consulta = selectOnly(movimientos)
      ..addColumns([suma])
      ..where(movimientos.categoriaId.equals(categoriaId) &
          movimientos.esIngreso.equals(false) &
          movimientos.fecha.isBiggerOrEqualValue(r.inicio) &
          movimientos.fecha.isSmallerThanValue(r.fin));
    return await consulta.map((fila) => fila.read(suma)).getSingle() ?? 0;
  }

  // ─────────── Metas ───────────

  Stream<List<Meta>> verMetas() =>
      (select(metas)..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();

  Future<int> crearMeta(String nombre, int objetivo) =>
      into(metas).insert(MetasCompanion.insert(nombre: nombre, objetivo: objetivo));

  /// [cambio] positivo = agregar dinero, negativo = retirar. Nunca baja de 0.
  Future<void> moverEnMeta(Meta meta, int cambio) async {
    final suma = meta.ahorrado + cambio;
    final nuevo = suma < 0 ? 0 : suma;
    await (update(metas)..where((t) => t.id.equals(meta.id)))
        .write(MetasCompanion(ahorrado: Value(nuevo)));
  }

  Future<void> cambiarObjetivo(Meta meta, int objetivo) async {
    await (update(metas)..where((t) => t.id.equals(meta.id)))
        .write(MetasCompanion(objetivo: Value(objetivo)));
  }

  Future<void> borrarMeta(int id) async {
    await (delete(metas)..where((t) => t.id.equals(id))).go();
  }
}

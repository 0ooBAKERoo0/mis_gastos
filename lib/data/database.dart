import 'dart:convert';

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
  /// En tarjetas de crédito es negativo: lo que debías al darla de alta.
  IntColumn get saldoInicial => integer().withDefault(const Constant(0))();

  /// efectivo, debito, credito o ahorro. (Versión 2)
  TextColumn get tipo => text().withDefault(const Constant('efectivo'))();

  /// Solo para tarjetas de crédito. (Versión 3)
  IntColumn get limiteCredito => integer().nullable()();
  IntColumn get diaCorte => integer().nullable()();
  IntColumn get diaPago => integer().nullable()();
}

/// Categorías de gasto o de ingreso (Comida, Pasajes, Sueldo...).
@DataClassName('Categoria')
class Categorias extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 40)();
  BoolColumn get esIngreso => boolean().withDefault(const Constant(false))();
  TextColumn get icono => text()();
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

/// Dinero que pasas de una cuenta a otra. (Versión 2)
@DataClassName('Transferencia')
class Transferencias extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get origenId => integer().references(Cuentas, #id)();
  IntColumn get destinoId => integer().references(Cuentas, #id)();
  IntColumn get monto => integer()();
  DateTimeColumn get fecha => dateTime()();
  TextColumn get nota => text().nullable()();
}

/// Límite mensual de gasto por categoría. (Versión 2)
@DataClassName('Presupuesto')
class Presupuestos extends Table {
  IntColumn get categoriaId => integer().references(Categorias, #id)();
  IntColumn get montoLimite => integer()();

  @override
  Set<Column> get primaryKey => {categoriaId};
}

/// Metas de ahorro y apartados. (Versión 2)
@DataClassName('Meta')
class Metas extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 40)();
  IntColumn get objetivo => integer()();
  IntColumn get ahorrado => integer().withDefault(const Constant(0))();
  TextColumn get icono => text().withDefault(const Constant('meta'))();
  IntColumn get color => integer().withDefault(const Constant(0xFF00897B))();
}

/// Pagos o ingresos que se repiten solos (renta, internet, sueldo). (Versión 3)
@DataClassName('Recurrente')
class Recurrentes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 50)();
  IntColumn get cuentaId => integer().references(Cuentas, #id)();
  IntColumn get categoriaId => integer().references(Categorias, #id)();
  BoolColumn get esIngreso => boolean()();
  IntColumn get monto => integer()();

  /// semanal, quincenal o mensual.
  TextColumn get frecuencia => text()();

  /// Día del mes original (para pagos mensuales el día 31, por ejemplo).
  IntColumn get diaBase => integer()();

  /// Cuándo toca registrar el siguiente.
  DateTimeColumn get proximaFecha => dateTime()();
  BoolColumn get activo => boolean().withDefault(const Constant(true))();
}

/// Ajustes de la app (tema, etc.) como pares clave-valor. (Versión 3)
@DataClassName('Preferencia')
class Preferencias extends Table {
  TextColumn get clave => text()();
  TextColumn get valor => text()();

  @override
  Set<Column> get primaryKey => {clave};
}

// ─────────────────────── CLASES DE APOYO ───────────────────────

class MovimientoConCategoria {
  const MovimientoConCategoria(this.movimiento, this.categoria, this.cuenta);
  final Movimiento movimiento;
  final Categoria categoria;
  final Cuenta cuenta;
}

class RecurrenteConDetalle {
  const RecurrenteConDetalle(this.recurrente, this.categoria, this.cuenta);
  final Recurrente recurrente;
  final Categoria categoria;
  final Cuenta cuenta;
}

/// Una cuenta con su saldo actual ya calculado.
class CuentaConSaldo {
  const CuentaConSaldo({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.saldoInicial,
    required this.saldo,
    this.limiteCredito,
    this.diaCorte,
    this.diaPago,
  });
  final int id;
  final String nombre;
  final String tipo;
  final int saldoInicial;
  final int saldo;
  final int? limiteCredito;
  final int? diaCorte;
  final int? diaPago;

  bool get esCredito => tipo == 'credito';

  /// Lo que debes en una tarjeta de crédito (positivo).
  int get deuda => saldo < 0 ? -saldo : 0;
}

/// Primer día del mes y primer día del mes siguiente.
({DateTime inicio, DateTime fin}) rangoDelMes(DateTime fecha) => (
      inicio: DateTime(fecha.year, fecha.month, 1),
      fin: DateTime(fecha.year, fecha.month + 1, 1),
    );

int _ultimoDia(int anio, int mes) => DateTime(anio, mes + 1, 0).day;

/// La próxima fecha (hoy o después) que cae en el [dia] del mes.
/// Si el mes no tiene ese día (ej. 31 en febrero), usa el último día.
DateTime proximoDiaDelMes(int dia, [DateTime? desde]) {
  final hoy = desde ?? DateTime.now();
  final base = DateTime(hoy.year, hoy.month, hoy.day);
  DateTime enMes(int anio, int mes) {
    final normal = DateTime(anio, mes, 1); // normaliza mes 13 -> enero
    final ultimo = _ultimoDia(normal.year, normal.month);
    return DateTime(normal.year, normal.month, dia > ultimo ? ultimo : dia);
  }

  final esteMes = enMes(hoy.year, hoy.month);
  return esteMes.isBefore(base) ? enMes(hoy.year, hoy.month + 1) : esteMes;
}

/// Calcula la fecha siguiente de un pago recurrente.
DateTime siguienteFecha(DateTime fecha, String frecuencia, int diaBase) {
  switch (frecuencia) {
    case 'semanal':
      return DateTime(fecha.year, fecha.month, fecha.day + 7);
    case 'quincenal':
      // Quincenas a la mexicana: día 15 y último día del mes.
      final ultimo = _ultimoDia(fecha.year, fecha.month);
      if (fecha.day < 15) return DateTime(fecha.year, fecha.month, 15);
      if (fecha.day < ultimo) return DateTime(fecha.year, fecha.month, ultimo);
      return DateTime(fecha.year, fecha.month + 1, 15);
    default: // mensual
      final siguiente = DateTime(fecha.year, fecha.month + 1, 1);
      final ultimo = _ultimoDia(siguiente.year, siguiente.month);
      return DateTime(siguiente.year, siguiente.month, diaBase > ultimo ? ultimo : diaBase);
  }
}

// ─────────────────────────── BASE DE DATOS ───────────────────────────

@DriftDatabase(
  tables: [
    Cuentas,
    Categorias,
    Movimientos,
    Transferencias,
    Presupuestos,
    Metas,
    Recurrentes,
    Preferencias,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'mis_gastos'));

  /// 1 = Fase 1 · 2 = Fase 2 · 3 = Fase 3A (crédito, recurrentes, preferencias).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _cuentaYCategoriasIniciales();
          await _metasIniciales();
        },
        // Cada bloque agrega lo de su versión, sin borrar tus datos.
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(cuentas, cuentas.tipo);
            await m.createTable(transferencias);
            await m.createTable(presupuestos);
            await m.createTable(metas);
            await _metasIniciales();
          }
          if (from < 3) {
            await m.addColumn(cuentas, cuentas.limiteCredito);
            await m.addColumn(cuentas, cuentas.diaCorte);
            await m.addColumn(cuentas, cuentas.diaPago);
            await m.createTable(recurrentes);
            await m.createTable(preferencias);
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
        CategoriasCompanion.insert(nombre: 'Comida', icono: 'comida', color: 0xFFEF6C00),
        CategoriasCompanion.insert(nombre: 'Pasajes', icono: 'pasajes', color: 0xFF1E88E5),
        CategoriasCompanion.insert(nombre: 'Pagos', icono: 'pagos', color: 0xFF8E24AA),
        CategoriasCompanion.insert(nombre: 'Servicios', icono: 'servicios', color: 0xFFF9A825),
        CategoriasCompanion.insert(nombre: 'Salud', icono: 'salud', color: 0xFFE53935),
        CategoriasCompanion.insert(nombre: 'Entretenimiento', icono: 'entretenimiento', color: 0xFF00897B),
        CategoriasCompanion.insert(nombre: 'Compras', icono: 'compras', color: 0xFFD81B60),
        CategoriasCompanion.insert(nombre: 'Otros', icono: 'otros', color: 0xFF757575),
        CategoriasCompanion.insert(
            nombre: 'Sueldo', icono: 'sueldo', color: 0xFF2E7D32, esIngreso: const Value(true)),
        CategoriasCompanion.insert(
            nombre: 'Extra', icono: 'extra', color: 0xFF00ACC1, esIngreso: const Value(true)),
      ]);
    });
  }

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
      'SELECT c.id, c.nombre, c.tipo, c.saldo_inicial, c.limite_credito, '
      'c.dia_corte, c.dia_pago, c.saldo_inicial '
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
              saldoInicial: f.read<int>('saldo_inicial'),
              saldo: f.read<int>('saldo'),
              limiteCredito: f.readNullable<int>('limite_credito'),
              diaCorte: f.readNullable<int>('dia_corte'),
              diaPago: f.readNullable<int>('dia_pago'),
            ),
        ]);
  }

  Future<Cuenta> cuentaPrincipal() => (select(cuentas)..limit(1)).getSingle();

  Future<int> crearCuenta({
    required String nombre,
    required String tipo,
    required int saldoInicial,
    int? limiteCredito,
    int? diaCorte,
    int? diaPago,
  }) {
    return into(cuentas).insert(CuentasCompanion.insert(
      nombre: nombre,
      tipo: Value(tipo),
      saldoInicial: Value(saldoInicial),
      limiteCredito: Value(limiteCredito),
      diaCorte: Value(diaCorte),
      diaPago: Value(diaPago),
    ));
  }

  Future<void> actualizarCuenta({
    required int id,
    required String nombre,
    required String tipo,
    required int saldoInicial,
    int? limiteCredito,
    int? diaCorte,
    int? diaPago,
  }) async {
    await (update(cuentas)..where((t) => t.id.equals(id))).write(CuentasCompanion(
      nombre: Value(nombre),
      tipo: Value(tipo),
      saldoInicial: Value(saldoInicial),
      limiteCredito: Value(limiteCredito),
      diaCorte: Value(diaCorte),
      diaPago: Value(diaPago),
    ));
  }

  /// Regresa null si se borró, o el motivo por el que no se pudo.
  Future<String?> borrarCuenta(int id) async {
    final todas = await select(cuentas).get();
    if (todas.length <= 1) return 'Debe quedar al menos una cuenta';

    final enMovimientos =
        await (select(movimientos)..where((t) => t.cuentaId.equals(id))..limit(1)).get();
    final enTransferencias = await (select(transferencias)
          ..where((t) => t.origenId.equals(id) | t.destinoId.equals(id))
          ..limit(1))
        .get();
    final enRecurrentes =
        await (select(recurrentes)..where((t) => t.cuentaId.equals(id))..limit(1)).get();
    if (enMovimientos.isNotEmpty || enTransferencias.isNotEmpty || enRecurrentes.isNotEmpty) {
      return 'No se puede borrar: tiene movimientos, transferencias o pagos recurrentes';
    }

    await (delete(cuentas)..where((t) => t.id.equals(id))).go();
    return null;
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

  /// Movimientos con su categoría y cuenta, opcionalmente entre dos fechas.
  JoinedSelectStatement<HasResultSet, dynamic> _conDetalle({
    DateTime? inicio,
    DateTime? fin,
  }) {
    final consulta = select(movimientos).join([
      innerJoin(categorias, categorias.id.equalsExp(movimientos.categoriaId)),
      innerJoin(cuentas, cuentas.id.equalsExp(movimientos.cuentaId)),
    ]);
    if (inicio != null && fin != null) {
      consulta.where(movimientos.fecha.isBiggerOrEqualValue(inicio) &
          movimientos.fecha.isSmallerThanValue(fin));
    }
    consulta.orderBy([
      OrderingTerm.desc(movimientos.fecha),
      OrderingTerm.desc(movimientos.id),
    ]);
    return consulta;
  }

  List<MovimientoConCategoria> _mapear(List<TypedResult> filas) => [
        for (final f in filas)
          MovimientoConCategoria(
            f.readTable(movimientos),
            f.readTable(categorias),
            f.readTable(cuentas),
          ),
      ];

  Stream<List<MovimientoConCategoria>> verMovimientosDelMes(DateTime mes) {
    final r = rangoDelMes(mes);
    return _conDetalle(inicio: r.inicio, fin: r.fin).watch().map(_mapear);
  }

  /// Para exportar. Sin fechas = todos los movimientos.
  Future<List<MovimientoConCategoria>> movimientosConDetalle({
    DateTime? inicio,
    DateTime? fin,
  }) async {
    return _mapear(await _conDetalle(inicio: inicio, fin: fin).get());
  }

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

  // ─────────── Pagos recurrentes ───────────

  Stream<List<RecurrenteConDetalle>> verRecurrentes() {
    final consulta = select(recurrentes).join([
      innerJoin(categorias, categorias.id.equalsExp(recurrentes.categoriaId)),
      innerJoin(cuentas, cuentas.id.equalsExp(recurrentes.cuentaId)),
    ])
      ..orderBy([OrderingTerm.asc(recurrentes.proximaFecha)]);
    return consulta.watch().map((filas) => [
          for (final f in filas)
            RecurrenteConDetalle(
              f.readTable(recurrentes),
              f.readTable(categorias),
              f.readTable(cuentas),
            ),
        ]);
  }

  Future<int> crearRecurrente({
    required String nombre,
    required int cuentaId,
    required int categoriaId,
    required bool esIngreso,
    required int monto,
    required String frecuencia,
    required DateTime primeraFecha,
  }) {
    final fecha = DateTime(primeraFecha.year, primeraFecha.month, primeraFecha.day);
    return into(recurrentes).insert(RecurrentesCompanion.insert(
      nombre: nombre,
      cuentaId: cuentaId,
      categoriaId: categoriaId,
      esIngreso: esIngreso,
      monto: monto,
      frecuencia: frecuencia,
      diaBase: fecha.day,
      proximaFecha: fecha,
    ));
  }

  Future<void> activarRecurrente(int id, bool activo) async {
    await (update(recurrentes)..where((t) => t.id.equals(id)))
        .write(RecurrentesCompanion(activo: Value(activo)));
  }

  Future<void> borrarRecurrente(int id) async {
    await (delete(recurrentes)..where((t) => t.id.equals(id))).go();
  }

  /// Registra todos los pagos recurrentes que ya tocaban (hoy o antes).
  /// Se llama al abrir la app. Regresa cuántos movimientos creó.
  Future<int> generarRecurrentes() async {
    final ahora = DateTime.now();
    final pendientes = await (select(recurrentes)
          ..where((r) => r.activo.equals(true) & r.proximaFecha.isSmallerOrEqualValue(ahora)))
        .get();

    var creados = 0;
    await transaction(() async {
      for (final r in pendientes) {
        var fecha = r.proximaFecha;
        var vueltas = 0; // por seguridad, máximo 60 de golpe
        while (!fecha.isAfter(ahora) && vueltas < 60) {
          await into(movimientos).insert(MovimientosCompanion.insert(
            cuentaId: r.cuentaId,
            categoriaId: r.categoriaId,
            esIngreso: r.esIngreso,
            monto: r.monto,
            fecha: fecha,
            nota: Value(r.nombre),
          ));
          creados++;
          vueltas++;
          fecha = siguienteFecha(fecha, r.frecuencia, r.diaBase);
        }
        await (update(recurrentes)..where((t) => t.id.equals(r.id)))
            .write(RecurrentesCompanion(proximaFecha: Value(fecha)));
      }
    });
    return creados;
  }

  // ─────────── Preferencias ───────────

  Stream<String?> verPreferencia(String clave) =>
      (select(preferencias)..where((p) => p.clave.equals(clave)))
          .watchSingleOrNull()
          .map((p) => p?.valor);

  Future<void> guardarPreferencia(String clave, String valor) async {
    await into(preferencias).insertOnConflictUpdate(
      PreferenciasCompanion.insert(clave: clave, valor: valor),
    );
  }

  Future<String?> leerPreferencia(String clave) async {
    final p = await (select(preferencias)..where((t) => t.clave.equals(clave)))
        .getSingleOrNull();
    return p?.valor;
  }

  Future<void> borrarPreferencia(String clave) async {
    await (delete(preferencias)..where((t) => t.clave.equals(clave))).go();
  }

  // ─────────── Para los recordatorios (Fase 3B) ───────────

  Future<List<Recurrente>> recurrentesActivos() =>
      (select(recurrentes)..where((r) => r.activo.equals(true))).get();

  Future<List<CuentaConSaldo>> cuentasConSaldo() => verCuentasConSaldo().first;

  // ─────────── Respaldo y restauración (Fase 3B) ───────────

  /// Claves que NO viajan en el respaldo, para no quedarte bloqueado
  /// al restaurar en otro celular.
  static const _preferenciasPrivadas = {'pin_hash', 'huella'};

  /// Todos tus datos en un texto JSON.
  Future<String> respaldoJson() async {
    final prefs = await select(preferencias).get();
    final datos = <String, dynamic>{
      'app': 'mis_gastos',
      'version': schemaVersion,
      'fecha': DateTime.now().toIso8601String(),
      'cuentas': [for (final x in await select(cuentas).get()) x.toJson()],
      'categorias': [for (final x in await select(categorias).get()) x.toJson()],
      'movimientos': [for (final x in await select(movimientos).get()) x.toJson()],
      'transferencias': [for (final x in await select(transferencias).get()) x.toJson()],
      'presupuestos': [for (final x in await select(presupuestos).get()) x.toJson()],
      'metas': [for (final x in await select(metas).get()) x.toJson()],
      'recurrentes': [for (final x in await select(recurrentes).get()) x.toJson()],
      'preferencias': [
        for (final x in prefs)
          if (!_preferenciasPrivadas.contains(x.clave)) x.toJson(),
      ],
    };
    return jsonEncode(datos);
  }

  /// Reemplaza TODOS los datos por los del respaldo.
  /// Si algo falla, no se cambia nada (todo va en una transacción).
  Future<void> restaurarJson(String texto) async {
    final datos = jsonDecode(texto);
    if (datos is! Map<String, dynamic> || datos['app'] != 'mis_gastos') {
      throw const FormatException('Este archivo no es un respaldo de Mis gastos');
    }
    final version = datos['version'];
    if (version is! int || version > schemaVersion) {
      throw const FormatException(
          'El respaldo es de una versión más nueva de la app. Actualiza la app primero.');
    }

    List<Map<String, dynamic>> lista(String clave) => [
          for (final e in (datos[clave] as List? ?? const []))
            Map<String, dynamic>.from(e as Map),
        ];

    await transaction(() async {
      await customStatement('PRAGMA defer_foreign_keys = ON');

      // Borrar: primero las tablas que dependen de otras.
      await delete(recurrentes).go();
      await delete(presupuestos).go();
      await delete(transferencias).go();
      await delete(movimientos).go();
      await delete(metas).go();
      await delete(categorias).go();
      await delete(cuentas).go();
      await (delete(preferencias)
            ..where((t) => t.clave.isNotIn(_preferenciasPrivadas.toList())))
          .go();

      // Insertar: primero las tablas de las que dependen otras.
      await batch((b) {
        b.insertAll(cuentas, [for (final j in lista('cuentas')) Cuenta.fromJson(j)]);
        b.insertAll(categorias, [for (final j in lista('categorias')) Categoria.fromJson(j)]);
        b.insertAll(movimientos, [for (final j in lista('movimientos')) Movimiento.fromJson(j)]);
        b.insertAll(
            transferencias, [for (final j in lista('transferencias')) Transferencia.fromJson(j)]);
        b.insertAll(
            presupuestos, [for (final j in lista('presupuestos')) Presupuesto.fromJson(j)]);
        b.insertAll(metas, [for (final j in lista('metas')) Meta.fromJson(j)]);
        b.insertAll(recurrentes, [for (final j in lista('recurrentes')) Recurrente.fromJson(j)]);
        b.insertAll(
          preferencias,
          [
            for (final j in lista('preferencias'))
              if (!_preferenciasPrivadas.contains(j['clave'])) Preferencia.fromJson(j),
          ],
          mode: InsertMode.insertOrReplace,
        );
      });
    });
  }
}

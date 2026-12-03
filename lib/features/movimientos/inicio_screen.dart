import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/movimientos/agregar_movimiento_screen.dart';

/// Pantalla principal: mes, resumen (ingresos, gastos, saldo) y lista.
class InicioScreen extends ConsumerStatefulWidget {
  const InicioScreen({super.key});

  @override
  ConsumerState<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends ConsumerState<InicioScreen> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);

  void _cambiarMes(int cuantos) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + cuantos));
  }

  @override
  Widget build(BuildContext context) {
    final movimientos = ref.watch(movimientosDelMesProvider(_mes));

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Mes anterior',
              onPressed: () => _cambiarMes(-1),
            ),
            Text(formatoMes(_mes)),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Mes siguiente',
              onPressed: () => _cambiarMes(1),
            ),
          ],
        ),
      ),
      body: movimientos.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (lista) => _Contenido(lista: lista),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AgregarMovimientoScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Agregar'),
      ),
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({required this.lista});
  final List<MovimientoConCategoria> lista;

  @override
  Widget build(BuildContext context) {
    var ingresos = 0;
    var gastos = 0;
    for (final item in lista) {
      if (item.movimiento.esIngreso) {
        ingresos += item.movimiento.monto;
      } else {
        gastos += item.movimiento.monto;
      }
    }

    return Column(
      children: [
        _Resumen(ingresos: ingresos, gastos: gastos),
        Expanded(
          child: lista.isEmpty
              ? const Center(
                  child: Text(
                    'Sin movimientos este mes.\nToca "Agregar" para registrar uno.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88), // espacio para el botón
                  itemCount: lista.length,
                  itemBuilder: (context, i) => _FilaMovimiento(item: lista[i]),
                ),
        ),
      ],
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.ingresos, required this.gastos});
  final int ingresos;
  final int gastos;

  @override
  Widget build(BuildContext context) {
    final saldo = ingresos - gastos;
    final tema = Theme.of(context);

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('Saldo del mes', style: tema.textTheme.labelLarge),
            const SizedBox(height: 4),
            Text(
              formatoMoneda(saldo),
              style: tema.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: saldo < 0 ? Colors.red : null,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Dato(titulo: 'Ingresos', monto: ingresos, color: Colors.green),
                _Dato(titulo: 'Gastos', monto: gastos, color: Colors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.monto, required this.color});
  final String titulo;
  final int monto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(titulo, style: Theme.of(context).textTheme.bodySmall),
        Text(
          formatoMoneda(monto),
          style: TextStyle(fontWeight: FontWeight.w600, color: color, fontSize: 16),
        ),
      ],
    );
  }
}

/// Una fila de la lista. Desliza a la izquierda para borrar.
class _FilaMovimiento extends ConsumerWidget {
  const _FilaMovimiento({required this.item});
  final MovimientoConCategoria item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = item.movimiento;
    final c = item.categoria;
    final color = Color(c.color);
    final nota = m.nota;

    return Dismissible(
      key: ValueKey(m.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) async {
        // Se leen antes del await porque la fila desaparece al borrarse.
        final db = ref.read(databaseProvider);
        final avisos = ScaffoldMessenger.of(context);
        await db.borrarMovimiento(m.id);
        avisos.showSnackBar(
          SnackBar(
            content: const Text('Movimiento borrado'),
            action: SnackBarAction(
              label: 'Deshacer',
              onPressed: () => db.restaurarMovimiento(m),
            ),
          ),
        );
      },
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(iconoDe(c.icono), color: color),
        ),
        title: Text(c.nombre),
        subtitle: Text(
          [formatoDia(m.fecha), if (nota != null && nota.isNotEmpty) nota].join(' · '),
        ),
        trailing: Text(
          '${m.esIngreso ? '+' : '-'}${formatoMoneda(m.monto)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: m.esIngreso ? Colors.green : Colors.red,
          ),
        ),
      ),
    );
  }
}

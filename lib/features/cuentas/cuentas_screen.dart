import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/cuentas/transferencia_screen.dart';

/// Pestaña Cuentas: saldo de cada cuenta, total y lo disponible.
class CuentasScreen extends ConsumerWidget {
  const CuentasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cuentas = ref.watch(cuentasConSaldoProvider);
    final metas = ref.watch(metasProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuentas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Transferir entre cuentas',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const TransferenciaScreen()),
            ),
          ),
        ],
      ),
      body: cuentas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (lista) {
          final total = lista.fold<int>(0, (suma, c) => suma + c.saldo);
          final apartado =
              (metas.value ?? const <Meta>[]).fold<int>(0, (suma, m) => suma + m.ahorrado);
          final tema = Theme.of(context);

          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('Total en cuentas', style: tema.textTheme.labelLarge),
                      Text(
                        formatoMoneda(total),
                        style: tema.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: total < 0 ? Colors.red : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Apartado en metas: ${formatoMoneda(apartado)}'),
                      Text(
                        'Disponible para gastar: ${formatoMoneda(total - apartado)}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              for (final c in lista)
                ListTile(
                  leading: CircleAvatar(child: Icon(iconoDeCuenta(c.tipo))),
                  title: Text(c.nombre),
                  subtitle: Text(tiposCuenta[c.tipo] ?? c.tipo),
                  trailing: Text(
                    formatoMoneda(c.saldo),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: c.saldo < 0 ? Colors.red : null,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const _DialogoNuevaCuenta(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Cuenta'),
      ),
    );
  }
}

class _DialogoNuevaCuenta extends ConsumerStatefulWidget {
  const _DialogoNuevaCuenta();

  @override
  ConsumerState<_DialogoNuevaCuenta> createState() => _DialogoNuevaCuentaState();
}

class _DialogoNuevaCuentaState extends ConsumerState<_DialogoNuevaCuenta> {
  final _nombreCtrl = TextEditingController();
  final _saldoCtrl = TextEditingController();
  String _tipo = 'debito';

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _saldoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) return;
    await ref.read(databaseProvider).crearCuenta(
          nombre: nombre,
          tipo: _tipo,
          saldoInicial: textoACentavos(_saldoCtrl.text) ?? 0,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva cuenta'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nombreCtrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre (ej. BBVA, Nu)'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _tipo,
            decoration: const InputDecoration(labelText: 'Tipo'),
            items: [
              for (final t in tiposCuenta.entries)
                DropdownMenuItem(value: t.key, child: Text(t.value)),
            ],
            onChanged: (valor) => setState(() => _tipo = valor ?? _tipo),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _saldoCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Saldo actual',
              prefixText: r'$ ',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

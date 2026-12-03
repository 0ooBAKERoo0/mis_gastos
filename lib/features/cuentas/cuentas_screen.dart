import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';
import 'package:mis_gastos/features/cuentas/dialogo_cuenta.dart';
import 'package:mis_gastos/features/cuentas/transferencia_screen.dart';

/// Pestaña Cuentas: saldo de cada cuenta, total y lo disponible.
/// Toca una cuenta para editarla o borrarla.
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
            tooltip: 'Transferir o pagar tarjeta',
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
              for (final c in lista) _FilaCuenta(cuenta: c),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => showDialog<void>(
          context: context,
          builder: (_) => const DialogoCuenta(),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Cuenta'),
      ),
    );
  }
}

class _FilaCuenta extends StatelessWidget {
  const _FilaCuenta({required this.cuenta});
  final CuentaConSaldo cuenta;

  @override
  Widget build(BuildContext context) {
    final c = cuenta;

    // Tarjeta de crédito: lo que debes, cuánto te queda y cuándo pagar.
    if (c.esCredito) {
      final partes = <String>[
        if (c.limiteCredito != null) 'Disponible ${formatoMoneda(c.limiteCredito! - c.deuda)}',
        if (c.diaCorte != null) 'corte ${formatoDia(proximoDiaDelMes(c.diaCorte!))}',
        if (c.diaPago != null) 'pagar antes del ${formatoDia(proximoDiaDelMes(c.diaPago!))}',
      ];
      return ListTile(
        leading: CircleAvatar(child: Icon(iconoDeCuenta(c.tipo))),
        title: Text(c.nombre),
        subtitle: Text(partes.isEmpty ? 'Crédito' : partes.join(' · ')),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text('Debes', style: TextStyle(fontSize: 11)),
            Text(
              formatoMoneda(c.deuda),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: c.deuda > 0 ? Colors.red : null,
              ),
            ),
          ],
        ),
        onTap: () => _editar(context),
      );
    }

    return ListTile(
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
      onTap: () => _editar(context),
    );
  }

  void _editar(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => DialogoCuenta(cuenta: cuenta),
    );
  }
}

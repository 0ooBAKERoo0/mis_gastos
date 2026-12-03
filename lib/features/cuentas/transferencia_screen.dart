import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/data/providers.dart';

/// Pasar dinero de una cuenta a otra (ej. retirar del cajero: Débito -> Efectivo).
class TransferenciaScreen extends ConsumerStatefulWidget {
  const TransferenciaScreen({super.key});

  @override
  ConsumerState<TransferenciaScreen> createState() => _TransferenciaScreenState();
}

class _TransferenciaScreenState extends ConsumerState<TransferenciaScreen> {
  final _montoCtrl = TextEditingController();
  final _notaCtrl = TextEditingController();
  int? _origenId;
  int? _destinoId;

  @override
  void dispose() {
    _montoCtrl.dispose();
    _notaCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final centavos = textoACentavos(_montoCtrl.text);
    final origen = _origenId;
    final destino = _destinoId;
    if (origen == null || destino == null) {
      _avisar('Elige las dos cuentas');
      return;
    }
    if (origen == destino) {
      _avisar('Las cuentas deben ser diferentes');
      return;
    }
    if (centavos == null) {
      _avisar('Escribe un monto mayor a 0');
      return;
    }
    final nota = _notaCtrl.text.trim();
    await ref.read(databaseProvider).transferir(
          origenId: origen,
          destinoId: destino,
          monto: centavos,
          fecha: DateTime.now(),
          nota: nota.isEmpty ? null : nota,
        );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _avisar(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  @override
  Widget build(BuildContext context) {
    final cuentas = ref.watch(cuentasProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Transferir')),
      body: cuentas.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (lista) {
          if (lista.length < 2) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Necesitas al menos 2 cuentas.\nAgrega otra en la pestaña Cuentas.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final opciones = [
            for (final c in lista) DropdownMenuItem(value: c.id, child: Text(c.nombre)),
          ];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                initialValue: _origenId,
                decoration: const InputDecoration(
                  labelText: 'Sale de',
                  border: OutlineInputBorder(),
                ),
                items: opciones,
                onChanged: (v) => setState(() => _origenId = v),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _destinoId,
                decoration: const InputDecoration(
                  labelText: 'Entra a',
                  border: OutlineInputBorder(),
                ),
                items: opciones,
                onChanged: (v) => setState(() => _destinoId = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _montoCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monto',
                  prefixText: r'$ ',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _notaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nota (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _guardar,
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Transferir'),
              ),
            ],
          );
        },
      ),
    );
  }
}

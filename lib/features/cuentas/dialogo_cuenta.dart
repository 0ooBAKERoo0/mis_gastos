import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/core/iconos.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:mis_gastos/data/providers.dart';

/// Crear una cuenta nueva o editar una existente ([cuenta] != null).
class DialogoCuenta extends ConsumerStatefulWidget {
  const DialogoCuenta({super.key, this.cuenta});
  final CuentaConSaldo? cuenta;

  @override
  ConsumerState<DialogoCuenta> createState() => _DialogoCuentaState();
}

class _DialogoCuentaState extends ConsumerState<DialogoCuenta> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _saldoCtrl;
  late final TextEditingController _limiteCtrl;
  late final TextEditingController _corteCtrl;
  late final TextEditingController _pagoCtrl;
  late String _tipo;
  String? _error;

  bool get _editando => widget.cuenta != null;
  bool get _esCredito => _tipo == 'credito';

  @override
  void initState() {
    super.initState();
    final c = widget.cuenta;
    _tipo = c?.tipo ?? 'debito';
    String pesos(int? centavos) =>
        centavos == null || centavos == 0 ? '' : (centavos.abs() / 100).toStringAsFixed(2);
    _nombreCtrl = TextEditingController(text: c?.nombre ?? '');
    _saldoCtrl = TextEditingController(text: pesos(c?.saldoInicial));
    _limiteCtrl = TextEditingController(text: pesos(c?.limiteCredito));
    _corteCtrl = TextEditingController(text: c?.diaCorte?.toString() ?? '');
    _pagoCtrl = TextEditingController(text: c?.diaPago?.toString() ?? '');
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _saldoCtrl.dispose();
    _limiteCtrl.dispose();
    _corteCtrl.dispose();
    _pagoCtrl.dispose();
    super.dispose();
  }

  /// "15" -> 15. Regresa null si está vacío o no es un día del 1 al 31.
  int? _dia(String texto) {
    final n = int.tryParse(texto.trim());
    return n != null && n >= 1 && n <= 31 ? n : null;
  }

  Future<void> _guardar() async {
    final nombre = _nombreCtrl.text.trim();
    if (nombre.isEmpty) {
      setState(() => _error = 'Escribe un nombre');
      return;
    }
    final monto = textoACentavos(_saldoCtrl.text) ?? 0;
    // En crédito guardamos la deuda como saldo negativo.
    final saldoInicial = _esCredito ? -monto : monto;
    final limite = _esCredito ? textoACentavos(_limiteCtrl.text) : null;
    final corte = _esCredito ? _dia(_corteCtrl.text) : null;
    final pago = _esCredito ? _dia(_pagoCtrl.text) : null;

    final db = ref.read(databaseProvider);
    final c = widget.cuenta;
    if (c == null) {
      await db.crearCuenta(
        nombre: nombre,
        tipo: _tipo,
        saldoInicial: saldoInicial,
        limiteCredito: limite,
        diaCorte: corte,
        diaPago: pago,
      );
    } else {
      await db.actualizarCuenta(
        id: c.id,
        nombre: nombre,
        tipo: _tipo,
        saldoInicial: saldoInicial,
        limiteCredito: limite,
        diaCorte: corte,
        diaPago: pago,
      );
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _borrar() async {
    final c = widget.cuenta;
    if (c == null) return;
    final error = await ref.read(databaseProvider).borrarCuenta(c.id);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final etiquetaSaldo = _esCredito
        ? 'Deuda al darla de alta'
        : _editando
            ? 'Saldo inicial'
            : 'Saldo actual';

    return AlertDialog(
      title: Text(_editando ? 'Editar cuenta' : 'Nueva cuenta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nombreCtrl,
              autofocus: !_editando,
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
              decoration: InputDecoration(labelText: etiquetaSaldo, prefixText: r'$ '),
            ),
            if (_esCredito) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _limiteCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Límite de crédito',
                  prefixText: r'$ ',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _corteCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Día de corte'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _pagoCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Día límite de pago'),
                    ),
                  ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        if (_editando)
          TextButton(
            onPressed: _borrar,
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Borrar'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:mis_gastos/core/formato.dart';

/// Muestra un cuadro para escribir un monto.
/// Regresa los centavos, null si cancelas, o 0 si tocas "Quitar".
Future<int?> pedirMonto(
  BuildContext context, {
  required String titulo,
  int? inicial,
  bool permitirQuitar = false,
}) {
  final ctrl = TextEditingController(
    text: inicial == null ? '' : (inicial / 100).toStringAsFixed(2),
  );

  return showDialog<int>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Monto', prefixText: r'$ '),
      ),
      actions: [
        if (permitirQuitar)
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            child: const Text('Quitar'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final centavos = textoACentavos(ctrl.text);
            if (centavos != null) Navigator.pop(context, centavos);
          },
          child: const Text('Aceptar'),
        ),
      ],
    ),
  );
}

import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:mis_gastos/core/formato.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

/// Pone un texto entre comillas para CSV (por si trae comas).
String _csv(String texto) => '"${texto.replaceAll('"', '""')}"';

/// Crea un CSV con todos los movimientos y abre el menú de compartir
/// (para mandarlo a Drive, WhatsApp, correo...).
Future<void> exportarCsv(AppDatabase db) async {
  final lista = await db.movimientosConDetalle();

  // ﻿ (BOM) hace que Excel lea bien los acentos.
  final b = StringBuffer('﻿');
  b.writeln('Fecha,Tipo,Categoría,Cuenta,Monto,Nota');
  for (final i in lista) {
    final m = i.movimiento;
    final monto = (m.esIngreso ? m.monto : -m.monto) / 100;
    b.writeln([
      DateFormat('yyyy-MM-dd').format(m.fecha),
      m.esIngreso ? 'Ingreso' : 'Gasto',
      _csv(i.categoria.nombre),
      _csv(i.cuenta.nombre),
      monto.toStringAsFixed(2),
      _csv(m.nota ?? ''),
    ].join(','));
  }

  final carpeta = await getTemporaryDirectory();
  final hoy = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final archivo = File('${carpeta.path}/mis_gastos_$hoy.csv');
  await archivo.writeAsString(b.toString(), encoding: utf8);

  await SharePlus.instance.share(ShareParams(
    files: [XFile(archivo.path)],
    subject: 'Mis gastos (CSV)',
  ));
}

/// Crea un PDF con el resumen del mes y abre el menú de compartir.
Future<void> exportarPdf(AppDatabase db, DateTime mes) async {
  final r = rangoDelMes(mes);
  final lista = await db.movimientosConDetalle(inicio: r.inicio, fin: r.fin);

  var ingresos = 0;
  var gastos = 0;
  final porCategoria = <String, int>{};
  for (final i in lista) {
    if (i.movimiento.esIngreso) {
      ingresos += i.movimiento.monto;
    } else {
      gastos += i.movimiento.monto;
      porCategoria.update(
        i.categoria.nombre,
        (v) => v + i.movimiento.monto,
        ifAbsent: () => i.movimiento.monto,
      );
    }
  }
  final categorias = porCategoria.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  final negritas = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  final chico = pw.TextStyle(fontSize: 9);

  pw.Widget dato(String titulo, int centavos, PdfColor color) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(titulo, style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(
            formatoMoneda(centavos),
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: color),
          ),
        ],
      );

  final doc = pw.Document(title: 'Mis gastos ${formatoMes(mes)}');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: pw.EdgeInsets.all(32),
      build: (context) => [
        pw.Text('Mis gastos', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.Text(formatoMes(mes), style: pw.TextStyle(fontSize: 14, color: PdfColors.grey700)),
        pw.SizedBox(height: 16),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            dato('Ingresos', ingresos, PdfColors.green700),
            dato('Gastos', gastos, PdfColors.red700),
            dato('Saldo del mes', ingresos - gastos, PdfColors.black),
          ],
        ),
        pw.SizedBox(height: 20),
        pw.Text('Gastos por categoría', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (categorias.isEmpty)
          pw.Text('Sin gastos este mes')
        else
          pw.TableHelper.fromTextArray(
            headers: ['Categoría', 'Monto', '% del gasto'],
            data: [
              for (final c in categorias)
                [
                  c.key,
                  formatoMoneda(c.value),
                  '${(c.value * 100 / gastos).toStringAsFixed(1)}%',
                ],
            ],
            headerStyle: negritas,
            cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight},
          ),
        pw.SizedBox(height: 20),
        pw.Text('Movimientos', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (lista.isEmpty)
          pw.Text('Sin movimientos este mes')
        else
          pw.TableHelper.fromTextArray(
            headers: ['Fecha', 'Categoría', 'Cuenta', 'Nota', 'Monto'],
            data: [
              for (final i in lista)
                [
                  DateFormat('dd/MM/yyyy').format(i.movimiento.fecha),
                  i.categoria.nombre,
                  i.cuenta.nombre,
                  i.movimiento.nota ?? '',
                  '${i.movimiento.esIngreso ? '+' : '-'}${formatoMoneda(i.movimiento.monto)}',
                ],
            ],
            headerStyle: negritas,
            cellStyle: chico,
            cellAlignments: {4: pw.Alignment.centerRight},
          ),
      ],
    ),
  );

  final carpeta = await getTemporaryDirectory();
  final nombre = 'mis_gastos_${DateFormat('yyyy-MM').format(mes)}.pdf';
  final archivo = File('${carpeta.path}/$nombre');
  await archivo.writeAsBytes(await doc.save());

  await SharePlus.instance.share(ShareParams(
    files: [XFile(archivo.path)],
    subject: 'Mis gastos ${formatoMes(mes)}',
  ));
}

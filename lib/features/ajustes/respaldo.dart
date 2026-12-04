import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:mis_gastos/data/database.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Crea un archivo .json con todos tus datos y abre el menú de compartir.
/// Guárdalo en Google Drive (gratis) para no perder nada si cambias de celular.
Future<void> crearRespaldo(AppDatabase db) async {
  final texto = await db.respaldoJson();
  final carpeta = await getTemporaryDirectory();
  final hoy = DateFormat('yyyy-MM-dd').format(DateTime.now());
  final archivo = File('${carpeta.path}/mis_gastos_respaldo_$hoy.json');
  await archivo.writeAsString(texto, encoding: utf8);

  await SharePlus.instance.share(ShareParams(
    files: [XFile(archivo.path)],
    subject: 'Respaldo de Mis gastos ($hoy)',
  ));
}

/// Abre el selector de archivos y restaura el respaldo elegido.
/// Regresa false si cancelaste.
Future<bool> restaurarRespaldo(AppDatabase db) async {
  final archivo = await FilePicker.pickFile();
  if (archivo == null) return false;
  final bytes = await archivo.readAsBytes();
  await db.restaurarJson(utf8.decode(bytes));
  return true;
}

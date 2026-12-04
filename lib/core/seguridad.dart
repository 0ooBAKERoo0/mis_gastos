import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

/// Nunca guardamos el PIN tal cual: guardamos su "huella digital" (hash SHA-256).
/// Así, aunque alguien abriera la base de datos, no vería tu PIN.
String hashPin(String pin) => sha256.convert(utf8.encode('mis_gastos:$pin')).toString();

final _auth = LocalAuthentication();

/// ¿El celular tiene huella (o rostro) configurada?
Future<bool> huellaDisponible() async {
  try {
    return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
  } catch (_) {
    return false;
  }
}

/// Muestra el diálogo de huella del sistema. true = desbloqueado.
Future<bool> autenticarConHuella() async {
  try {
    return await _auth.authenticate(
      localizedReason: 'Desbloquea Mis gastos',
      biometricOnly: true,
      persistAcrossBackgrounding: true,
    );
  } catch (_) {
    // Cancelado, bloqueado por muchos intentos, sin huella registrada...
    return false;
  }
}

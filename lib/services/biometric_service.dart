import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class ResultadoAuth {
  const ResultadoAuth(this.exito, this.mensaje);
  final bool exito;
  final String mensaje;
}

/// RF-01: autenticación por huella dactilar.
class BiometricService {
  final _auth = LocalAuthentication();

  /// true si el dispositivo tiene sensor y al menos una huella registrada.
  Future<bool> disponible() async {
    try {
      final soportado = await _auth.isDeviceSupported();
      final puede = await _auth.canCheckBiometrics;
      if (!soportado || !puede) return false;
      final tipos = await _auth.getAvailableBiometrics();
      return tipos.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<ResultadoAuth> autenticar(String razon) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: razon,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      return ok
          ? const ResultadoAuth(true, 'Huella verificada correctamente')
          : const ResultadoAuth(false, 'No se pudo validar la huella');
    } on PlatformException catch (e) {
      switch (e.code) {
        case 'NotEnrolled':
        case 'notEnrolled':
          return const ResultadoAuth(
              false, 'No hay huellas registradas en el dispositivo');
        case 'NotAvailable':
        case 'notAvailable':
          return const ResultadoAuth(false, 'El sensor de huella no está disponible');
        case 'LockedOut':
        case 'lockedOut':
          return const ResultadoAuth(
              false, 'Demasiados intentos. Intenta de nuevo en unos segundos');
        case 'PermanentlyLockedOut':
        case 'permanentlyLockedOut':
          return const ResultadoAuth(
              false, 'Biometría bloqueada. Desbloquea el teléfono con tu PIN');
        default:
          return ResultadoAuth(false, 'Error de autenticación: ${e.message ?? e.code}');
      }
    } catch (e) {
      return ResultadoAuth(false, 'Error inesperado: $e');
    }
  }
}

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

/// RNF-02: permisos en tiempo de ejecución con diálogo informativo previo.
class PermissionService {
  static Future<bool> ubicacion(BuildContext context) => _pedir(
        context,
        Permission.locationWhenInUse,
        'Permiso de ubicación',
        'Necesitamos tu ubicación para dibujar tu ruta en el mapa y calcular '
            'la distancia y la velocidad de tu entrenamiento.',
      );

  static Future<bool> actividad(BuildContext context) => _pedir(
        context,
        Permission.activityRecognition,
        'Permiso de actividad física',
        'Necesitamos acceso a tu actividad física para contar tus pasos con '
            'el podómetro del dispositivo.',
      );

  static Future<bool> _pedir(BuildContext context, Permission permiso,
      String titulo, String mensaje) async {
    var estado = await permiso.status;
    if (estado.isGranted || estado.isLimited) return true;

    if (!context.mounted) return false;

    if (estado.isPermanentlyDenied) {
      final abrir = await _dialogo(
          context,
          titulo,
          '$mensaje\n\nEl permiso fue denegado permanentemente. '
          'Actívalo desde los Ajustes de la app.',
          aceptar: 'Abrir ajustes');
      if (abrir) await openAppSettings();
      return false;
    }

    final continuar = await _dialogo(context, titulo, mensaje, aceptar: 'Continuar');
    if (!continuar) return false;

    estado = await permiso.request();
    return estado.isGranted || estado.isLimited;
  }

  static Future<bool> _dialogo(BuildContext context, String titulo, String mensaje,
      {required String aceptar}) async {
    final r = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Ahora no')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(aceptar)),
        ],
      ),
    );
    return r ?? false;
  }
}

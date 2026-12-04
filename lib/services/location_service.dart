import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// RF-05: GPS, ruta, distancia y velocidad.
class LocationService extends ChangeNotifier {
  StreamSubscription<Position>? _sub;
  Position? _ultima;

  final List<LatLng> ruta = [];
  double distanciaM = 0;
  double velocidadKmh = 0;
  LatLng? actual;
  bool disponible = true;
  String? error;

  bool get activo => _sub != null;

  /// Posición puntual para centrar el mapa antes de iniciar.
  Future<void> posicionInicial() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        disponible = false;
        error = 'El GPS está desactivado. Actívalo para registrar tu ruta.';
        notifyListeners();
        return;
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      actual = LatLng(p.latitude, p.longitude);
      disponible = true;
      error = null;
    } catch (_) {
      // Sin posición inicial: el mapa usará un centro por defecto.
    }
    notifyListeners();
  }

  Future<void> iniciar() async {
    if (_sub != null) return;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        disponible = false;
        error = 'El GPS está desactivado. Actívalo para registrar tu ruta.';
        notifyListeners();
        return;
      }
      disponible = true;
      error = null;
      _ultima = null; // evita "saltos" de distancia tras una pausa
      _sub = Geolocator.getPositionStream(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.best,
          distanceFilter: 5,
          intervalDuration: const Duration(seconds: 2),
        ),
      ).listen(_onPos, onError: (e) {
        disponible = false;
        error = 'Error de GPS: $e';
        notifyListeners();
      });
    } catch (e) {
      disponible = false;
      error = 'No se pudo iniciar el GPS: $e';
    }
    notifyListeners();
  }

  void _onPos(Position p) {
    if (p.accuracy > 35) return; // descarta lecturas imprecisas
    if (_ultima != null) {
      final d = Geolocator.distanceBetween(
          _ultima!.latitude, _ultima!.longitude, p.latitude, p.longitude);
      if (d >= 2) distanciaM += d; // filtra ruido cuando estás quieto
    }
    _ultima = p;
    velocidadKmh = p.speed < 0 ? 0 : p.speed * 3.6;
    actual = LatLng(p.latitude, p.longitude);
    ruta.add(actual!);
    notifyListeners();
  }

  void pausar({bool notificar = true}) {
    _sub?.cancel();
    _sub = null;
    _ultima = null;
    velocidadKmh = 0;
    if (notificar) notifyListeners();
  }

  @override
  void dispose() {
    pausar(notificar: false);
    super.dispose();
  }
}

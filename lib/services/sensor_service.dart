import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import 'package:sensors_plus/sensors_plus.dart';

enum Intensidad {
  descanso('Descanso'),
  caminata('Caminata'),
  trote('Trote');

  const Intensidad(this.etiqueta);
  final String etiqueta;
}

/// Maneja podómetro, acelerómetro y giroscopio (RF-02, RF-03, RF-04).
/// Los listeners se cancelan en [pausar] (RNF-01).
/// La UI se actualiza a 4 Hz con un Timer para no saturar el hilo principal.
class SensorService extends ChangeNotifier {
  StreamSubscription<StepCount>? _stepSub;
  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  Timer? _uiTimer;
  bool _activo = false;

  // ---- Podómetro ----
  bool podometroDisponible = true;
  bool _pedRecibio = false;
  int _pedAcum = 0; // pasos acumulados de tramos anteriores (pausas)
  int? _pedBase;
  int _pedUltimo = 0;

  // Fallback: pasos estimados con acelerómetro (RNF-04)
  int _fallback = 0;
  bool _sobreUmbral = false;
  DateTime _ultimoPaso = DateTime.fromMillisecondsSinceEpoch(0);

  bool get usandoFallback =>
      !podometroDisponible || (!_pedRecibio && _fallback >= 15);

  int get pasos {
    if (usandoFallback) return _fallback;
    return _pedAcum + (_pedBase == null ? 0 : _pedUltimo - _pedBase!);
  }

  // ---- Acelerómetro ----
  bool acelerometroDisponible = true;
  double ax = 0, ay = 0, az = 0;
  double _ema = 0; // promedio móvil de |magnitud - gravedad|
  Intensidad intensidad = Intensidad.descanso;
  final List<double> historialIntensidad = [];

  double get nivelMovimiento => _ema;

  // ---- Giroscopio ----
  bool giroscopioDisponible = true;
  double gx = 0, gy = 0, gz = 0; // rad/s

  double get velocidadAngular => math.sqrt(gx * gx + gy * gy + gz * gz);

  /// Inclinación calculada con la gravedad (grados).
  double get cabeceo =>
      math.atan2(-ax, math.sqrt(ay * ay + az * az)) * 180 / math.pi;
  double get alabeo => math.atan2(ay, az) * 180 / math.pi;

  bool get activo => _activo;

  void iniciar() {
    if (_activo) return;
    _activo = true;
    _pedBase = null;

    try {
      _stepSub = Pedometer.stepCountStream.listen(
        (e) {
          _pedRecibio = true;
          _pedBase ??= e.steps;
          _pedUltimo = e.steps;
        },
        onError: (_) {
          podometroDisponible = false;
        },
      );
    } catch (_) {
      podometroDisponible = false;
    }

    try {
      _accSub = accelerometerEventStream(
              samplingPeriod: SensorInterval.gameInterval)
          .listen(_onAcc, onError: (_) => acelerometroDisponible = false);
    } catch (_) {
      acelerometroDisponible = false;
    }

    try {
      _gyroSub = gyroscopeEventStream(samplingPeriod: SensorInterval.uiInterval)
          .listen((e) {
        gx = e.x;
        gy = e.y;
        gz = e.z;
      }, onError: (_) => giroscopioDisponible = false);
    } catch (_) {
      giroscopioDisponible = false;
    }

    _uiTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      historialIntensidad.add(_ema);
      if (historialIntensidad.length > 60) historialIntensidad.removeAt(0);
      notifyListeners();
    });
    notifyListeners();
  }

  void _onAcc(AccelerometerEvent e) {
    ax = e.x;
    ay = e.y;
    az = e.z;
    final mag = math.sqrt(ax * ax + ay * ay + az * az);
    final dev = (mag - 9.81).abs();
    _ema = _ema * 0.95 + dev * 0.05;

    // Umbrales ajustables según el dispositivo
    if (_ema < 0.5) {
      intensidad = Intensidad.descanso;
    } else if (_ema < 2.5) {
      intensidad = Intensidad.caminata;
    } else {
      intensidad = Intensidad.trote;
    }

    // Detección de zancada (flanco de subida) para el fallback del podómetro
    final sobre = mag > 11.5;
    final ahora = DateTime.now();
    if (sobre &&
        !_sobreUmbral &&
        ahora.difference(_ultimoPaso).inMilliseconds > 300) {
      _fallback++;
      _ultimoPaso = ahora;
    }
    _sobreUmbral = sobre;
  }

  /// Cancela TODOS los listeners (batería). Conserva los pasos acumulados.
  void pausar({bool notificar = true}) {
    if (!_activo) return;
    if (_pedBase != null) _pedAcum += _pedUltimo - _pedBase!;
    _pedBase = null;
    _stepSub?.cancel();
    _accSub?.cancel();
    _gyroSub?.cancel();
    _uiTimer?.cancel();
    _stepSub = null;
    _accSub = null;
    _gyroSub = null;
    _uiTimer = null;
    _activo = false;
    gx = gy = gz = 0;
    _ema = 0;
    intensidad = Intensidad.descanso;
    if (notificar) notifyListeners();
  }

  @override
  void dispose() {
    pausar(notificar: false);
    super.dispose();
  }
}

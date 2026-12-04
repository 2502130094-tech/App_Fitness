import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/workout.dart';
import '../services/location_service.dart';
import '../services/permission_service.dart';
import '../services/sensor_service.dart';
import '../services/workout_storage.dart';
import '../utils/formato.dart';

/// Pantalla de entrenamiento: dashboard en tiempo real + mapa.
/// Los sensores y el GPS se activan SOLO aquí y se liberan al pausar,
/// mandar la app a segundo plano o salir de la pantalla (RNF-01).
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen>
    with WidgetsBindingObserver {
  static const double _longitudZancadaM = 0.762;
  static const _centroDefault = LatLng(19.4326, -99.1332);

  final _sensores = SensorService();
  final _gps = LocationService();
  final _cron = Stopwatch();
  final _mapCtl = MapController();
  final _store = WorkoutStorage();

  bool _listo = false;
  bool _iniciado = false;
  bool _corriendo = false;
  bool _pausadoPorSistema = false;
  bool _mapaListo = false;
  bool _permUbi = false;
  bool _permAct = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _gps.addListener(_seguirUsuario);
    WidgetsBinding.instance.addPostFrameCallback((_) => _preparar());
  }

  // ---------------- Permisos ----------------
  Future<void> _preparar() async {
    _permAct = await PermissionService.actividad(context);
    if (!mounted) return;
    _permUbi = await PermissionService.ubicacion(context);
    if (!mounted) return;
    if (_permUbi) await _gps.posicionInicial();
    if (!mounted) return;
    setState(() => _listo = true);
  }

  // ---------------- Ciclo de vida (batería) ----------------
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _corriendo) {
      _pausadoPorSistema = true;
      _pausar();
    } else if (state == AppLifecycleState.resumed && _pausadoPorSistema) {
      _pausadoPorSistema = false;
      _iniciar();
    }
  }

  // ---------------- Control ----------------
  Future<void> _iniciar() async {
    if (!_permAct || !_permUbi) {
      await _preparar();
      if (!mounted) return;
    }
    _sensores.iniciar();
    if (_permUbi) await _gps.iniciar();
    _cron.start();
    if (!mounted) return;
    setState(() {
      _iniciado = true;
      _corriendo = true;
    });
  }

  void _pausar() {
    _sensores.pausar();
    _gps.pausar();
    _cron.stop();
    if (mounted) setState(() => _corriendo = false);
  }

  Future<bool> _confirmar(String titulo, String msg, String si) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: Text(msg),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(si)),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _finalizar() async {
    final ok = await _confirmar(
        'Finalizar entrenamiento', '¿Deseas finalizar y guardar la sesión?', 'Guardar');
    if (!ok || !mounted) return;

    _pausar();
    final seg = _cron.elapsed.inSeconds;
    final pasos = _sensores.pasos;
    final w = Workout(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      fecha: DateTime.now().subtract(Duration(seconds: seg)),
      duracionSeg: seg,
      pasos: pasos,
      distanciaGpsM: _gps.distanciaM,
      distanciaPasosM: pasos * _longitudZancadaM,
      ruta: List.of(_gps.ruta),
    );
    await _store.guardar(w);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Entrenamiento guardado')));
    Navigator.pop(context);
  }

  void _seguirUsuario() {
    final p = _gps.actual;
    if (_mapaListo && p != null) {
      _mapCtl.move(p, 17);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gps.removeListener(_seguirUsuario);
    _sensores.dispose(); // cancela listeners de sensores
    _gps.dispose(); // cancela el stream del GPS
    _mapCtl.dispose();
    super.dispose();
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_iniciado,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final salir = await _confirmar('Salir',
            'Si sales ahora se perderá el entrenamiento en curso.', 'Salir');
        if (salir && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Entrenamiento')),
        body: !_listo
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _avisos(),
                  _mapa(),
                  const SizedBox(height: 12),
                  _metricas(),
                  const SizedBox(height: 12),
                  _tarjetaIntensidad(),
                  const SizedBox(height: 12),
                  _tarjetaSensores(),
                  const SizedBox(height: 12),
                ],
              ),
        bottomNavigationBar: _listo ? _controles() : null,
      ),
    );
  }

  Widget _avisos() {
    return AnimatedBuilder(
      animation: Listenable.merge([_sensores, _gps]),
      builder: (_, __) {
        final msgs = <String>[
          if (!_permUbi) 'Sin permiso de ubicación: no se trazará la ruta.',
          if (_gps.error != null) _gps.error!,
          if (!_permAct) 'Sin permiso de actividad física: pasos estimados con el acelerómetro.',
          if (_permAct && _sensores.usandoFallback)
            'Podómetro no disponible: pasos estimados con el acelerómetro.',
          if (!_sensores.acelerometroDisponible) 'Acelerómetro no disponible en este dispositivo.',
          if (!_sensores.giroscopioDisponible) 'Giroscopio no disponible en este dispositivo.',
        ];
        if (msgs.isEmpty) return const SizedBox.shrink();
        return Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final m in msgs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      const Icon(Icons.warning_amber, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(m)),
                    ]),
                  ),
                if (!_permUbi || !_permAct)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                        onPressed: _preparar, child: const Text('Conceder permisos')),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _mapa() {
    return SizedBox(
      height: 260,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AnimatedBuilder(
          animation: _gps,
          builder: (_, __) => FlutterMap(
            mapController: _mapCtl,
            options: MapOptions(
              initialCenter: _gps.actual ?? _centroDefault,
              initialZoom: 16,
              onMapReady: () {
                _mapaListo = true;
                _seguirUsuario();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.fitness_app',
              ),
              if (_gps.ruta.length >= 2)
                PolylineLayer(polylines: [
                  Polyline(
                      points: List.of(_gps.ruta),
                      strokeWidth: 5,
                      color: Colors.teal),
                ]),
              if (_gps.actual != null)
                MarkerLayer(markers: [
                  Marker(
                    point: _gps.actual!,
                    width: 40,
                    height: 40,
                    child: const Icon(Icons.my_location, color: Colors.blue, size: 32),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricas() {
    return AnimatedBuilder(
      animation: Listenable.merge([_sensores, _gps]),
      builder: (_, __) {
        final pasos = _sensores.pasos;
        final items = <_Metrica>[
          _Metrica(Icons.timer, formatoDuracion(_cron.elapsed.inSeconds), 'Tiempo'),
          _Metrica(Icons.directions_walk, '$pasos', 'Pasos'),
          _Metrica(Icons.route, '${formatoKm(_gps.distanciaM)} km', 'Distancia GPS'),
          _Metrica(Icons.straighten,
              '${formatoKm(pasos * _longitudZancadaM)} km', 'Dist. por pasos'),
          _Metrica(Icons.speed, '${_gps.velocidadKmh.toStringAsFixed(1)} km/h', 'Velocidad'),
          _Metrica(Icons.local_fire_department,
              '${(pasos * 0.04).toStringAsFixed(0)} kcal', 'Calorías (est.)'),
        ];
        return GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            mainAxisExtent: 92,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          children: [for (final m in items) _MetricCard(m)],
        );
      },
    );
  }

  Color _colorIntensidad(Intensidad i) => switch (i) {
        Intensidad.descanso => Colors.blueGrey,
        Intensidad.caminata => Colors.green,
        Intensidad.trote => Colors.deepOrange,
      };

  IconData _iconoIntensidad(Intensidad i) => switch (i) {
        Intensidad.descanso => Icons.self_improvement,
        Intensidad.caminata => Icons.directions_walk,
        Intensidad.trote => Icons.directions_run,
      };

  Widget _tarjetaIntensidad() {
    return AnimatedBuilder(
      animation: _sensores,
      builder: (_, __) {
        final i = _sensores.intensidad;
        final color = _colorIntensidad(i);
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(_iconoIntensidad(i), color: color, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(i.etiqueta,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(color: color)),
                        Text(
                            'Nivel de movimiento: ${_sensores.nivelMovimiento.toStringAsFixed(2)} m/s²  •  '
                            '${_sensores.nivelMovimiento >= 0.5 ? "Activo" : "Inactivo"}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  height: 60,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final v in _sensores.historialIntensidad)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 0.5),
                            child: FractionallySizedBox(
                              heightFactor: (v / 4).clamp(0.03, 1.0),
                              child: ColoredBox(color: color.withValues(alpha: 0.8)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text('Actividad (últimos segundos)',
                    style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tarjetaSensores() {
    String f(double v) => v.toStringAsFixed(2);
    return AnimatedBuilder(
      animation: _sensores,
      builder: (_, __) {
        final s = _sensores;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Transform.rotate(
                  angle: s.alabeo * 3.14159265 / 180,
                  child: const Icon(Icons.phone_android, size: 56),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Acelerómetro (m/s²)',
                          style: Theme.of(context).textTheme.labelLarge),
                      Text('X ${f(s.ax)}   Y ${f(s.ay)}   Z ${f(s.az)}'),
                      const SizedBox(height: 8),
                      Text('Giroscopio (rad/s)',
                          style: Theme.of(context).textTheme.labelLarge),
                      Text('X ${f(s.gx)}   Y ${f(s.gy)}   Z ${f(s.gz)}'),
                      const SizedBox(height: 8),
                      Text('Orientación',
                          style: Theme.of(context).textTheme.labelLarge),
                      Text(
                          'Cabeceo ${s.cabeceo.toStringAsFixed(0)}°   Alabeo ${s.alabeo.toStringAsFixed(0)}°'),
                      Text('Vel. angular ${f(s.velocidadAngular)} rad/s'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _controles() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: !_iniciado
            ? FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: _iniciar,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Iniciar'),
              )
            : Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56)),
                    onPressed: _corriendo ? _pausar : _iniciar,
                    icon: Icon(_corriendo ? Icons.pause : Icons.play_arrow),
                    label: Text(_corriendo ? 'Pausar' : 'Reanudar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: Colors.red),
                    onPressed: _finalizar,
                    icon: const Icon(Icons.stop),
                    label: const Text('Finalizar'),
                  ),
                ),
              ]),
      ),
    );
  }
}

class _Metrica {
  const _Metrica(this.icono, this.valor, this.etiqueta);
  final IconData icono;
  final String valor;
  final String etiqueta;
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(this.m);
  final _Metrica m;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(m.icono, size: 18),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(m.etiqueta,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium)),
            ]),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(m.valor,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

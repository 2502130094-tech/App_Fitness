import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../models/workout.dart';
import '../utils/formato.dart';

class WorkoutDetailScreen extends StatelessWidget {
  const WorkoutDetailScreen({super.key, required this.workout});

  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final ruta = workout.ruta;
    final hayRuta = ruta.length >= 2 && ruta.any((p) => p != ruta.first);

    return Scaffold(
      appBar: AppBar(title: Text(formatoFecha(workout.fecha))),
      body: Column(
        children: [
          Expanded(
            child: hayRuta
                ? FlutterMap(
                    options: MapOptions(
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: ruta,
                        padding: const EdgeInsets.all(40),
                      ),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.fitness_app',
                      ),
                      PolylineLayer(polylines: [
                        Polyline(points: ruta, strokeWidth: 5, color: Colors.teal),
                      ]),
                      MarkerLayer(markers: [
                        Marker(
                            point: ruta.first,
                            width: 36,
                            height: 36,
                            child: const Icon(Icons.flag, color: Colors.green, size: 30)),
                        Marker(
                            point: ruta.last,
                            width: 36,
                            height: 36,
                            child: const Icon(Icons.location_on, color: Colors.red, size: 34)),
                      ]),
                    ],
                  )
                : const Center(child: Text('Esta sesión no registró una ruta GPS')),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: 24,
                runSpacing: 12,
                children: [
                  _Dato(Icons.timer, formatoDuracion(workout.duracionSeg), 'Duración'),
                  _Dato(Icons.directions_walk, '${workout.pasos}', 'Pasos'),
                  _Dato(Icons.route, '${formatoKm(workout.distanciaGpsM)} km', 'Distancia GPS'),
                  _Dato(Icons.straighten, '${formatoKm(workout.distanciaPasosM)} km', 'Dist. por pasos'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.icono, this.valor, this.etiqueta);
  final IconData icono;
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono),
          Text(valor, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(etiqueta, style: const TextStyle(fontSize: 12)),
        ],
      );
}

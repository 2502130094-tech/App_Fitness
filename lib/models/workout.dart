import 'package:latlong2/latlong.dart';

class Workout {
  Workout({
    required this.id,
    required this.fecha,
    required this.duracionSeg,
    required this.pasos,
    required this.distanciaGpsM,
    required this.distanciaPasosM,
    required this.ruta,
  });

  final String id;
  final DateTime fecha;
  final int duracionSeg;
  final int pasos;
  final double distanciaGpsM;
  final double distanciaPasosM;
  final List<LatLng> ruta;

  Map<String, dynamic> toJson() => {
        'id': id,
        'fecha': fecha.toIso8601String(),
        'duracionSeg': duracionSeg,
        'pasos': pasos,
        'distanciaGpsM': distanciaGpsM,
        'distanciaPasosM': distanciaPasosM,
        'ruta': ruta.map((p) => [p.latitude, p.longitude]).toList(),
      };

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
        id: j['id'] as String,
        fecha: DateTime.parse(j['fecha'] as String),
        duracionSeg: j['duracionSeg'] as int,
        pasos: j['pasos'] as int,
        distanciaGpsM: (j['distanciaGpsM'] as num).toDouble(),
        distanciaPasosM: (j['distanciaPasosM'] as num).toDouble(),
        ruta: (j['ruta'] as List)
            .map((e) => LatLng((e[0] as num).toDouble(), (e[1] as num).toDouble()))
            .toList(),
      );
}

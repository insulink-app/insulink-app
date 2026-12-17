import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:insulink/src/base/esri_canvas_layer.dart';
import 'package:insulink/src/place/geo_place.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:latlong2/latlong.dart';

/// A map whose middle is the place: the circle stays put and the world moves
/// under it, so a thumb never covers what it is aiming at. The camera follows
/// the radius, so the whole circle is always in view.
class PlaceRadiusMap extends StatefulWidget {
  const PlaceRadiusMap({
    super.key,
    required this.center,
    required this.radiusMeters,
    required this.onMoved,
  });

  final GeoPlace center;
  final int radiusMeters;
  final ValueChanged<GeoPlace> onMoved;

  @override
  State<PlaceRadiusMap> createState() => _PlaceRadiusMapState();
}

class _PlaceRadiusMapState extends State<PlaceRadiusMap> {
  final _map = MapController();

  /// How much wider than the circle the view is.
  static const double _margin = 1.35;
  static const double _metersPerDegree = 111320;

  LatLng get _center => LatLng(widget.center.latitude, widget.center.longitude);

  @override
  void didUpdateWidget(PlaceRadiusMap old) {
    super.didUpdateWidget(old);
    if (old.radiusMeters != widget.radiusMeters) {
      _map.fitCamera(_fit);
    }
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  CameraFit get _fit {
    final reach = widget.radiusMeters * _margin / _metersPerDegree;
    final reachEast = reach / cos(_center.latitudeInRad);
    return CameraFit.bounds(
      bounds: LatLngBounds(
        LatLng(_center.latitude - reach, _center.longitude - reachEast),
        LatLng(_center.latitude + reach, _center.longitude + reachEast),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return FlutterMap(
      mapController: _map,
      options: MapOptions(
        backgroundColor: colors.ground,
        initialCameraFit: _fit,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onPositionChanged: (camera, byHand) {
          if (byHand) {
            widget.onMoved(
              GeoPlace(camera.center.latitude, camera.center.longitude),
            );
          }
        },
      ),
      children: [
        const EsriCanvasLayer(),
        CircleLayer(
          circles: [
            CircleMarker(
              point: _center,
              radius: widget.radiusMeters.toDouble(),
              useRadiusInMeter: true,
              color: colors.accent.withValues(alpha: 0.16),
              borderColor: colors.accent,
              borderStrokeWidth: 2,
            ),
          ],
        ),
        const EsriCanvasLayer.labels(),
        MarkerLayer(
          markers: [
            Marker(
              point: _center,
              width: 20,
              height: 20,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.ground, width: 4),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

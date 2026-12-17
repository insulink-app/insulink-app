import 'package:flutter/material.dart';
import 'package:insulink/src/base/esri_canvas_layer.dart';
import 'package:insulink/src/theme/insulink_theme.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:insulink/src/localization/locales.dart';
import 'package:insulink/src/sport/training/cardio_models.dart';
import 'package:insulink/src/sport/training/live_position_dot.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

/// Fit padding for framing the whole route — matches the initial camera fit.
const _routeFitPadding = EdgeInsets.all(40);

/// Basemap with the training route as a polyline. [live] keeps the map
/// viewport controlled by the caller (recenter while recording); otherwise it
/// zooms to the whole route. Shared by the recording and detail pages.
class CardioMap extends StatelessWidget {
  const CardioMap({
    super.key,
    required this.points,
    this.controller,
    this.live = false,
    this.fallbackCenter,
    this.highlight,
    this.initialZoom = 16,
  });

  /// Where the camera starts; a live recording starts further out and zooms
  /// in during its countdown.
  final double initialZoom;

  final List<TrackPoint> points;
  final MapController? controller;
  final bool live;

  /// A position to spotlight on the route (the chart-hover marker) — drawn on
  /// top of the route in a contrasting color.
  final LatLng? highlight;

  /// Where to center when no route point exists yet (e.g. the last-known
  /// position while a live recording waits for its first fix).
  final LatLng? fallbackCenter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final route = [for (final point in points) LatLng(point.lat, point.lng)];
    final center = route.isNotEmpty
        ? route.last
        : (fallbackCenter ?? const LatLng(52.52, 13.405));
    final map = FlutterMap(
      mapController: controller,
      options: MapOptions(
        backgroundColor: context.ink.ground,
        initialCenter: center,
        initialZoom: initialZoom,
        // Larger rotation threshold so a pinch-zoom doesn't tilt the map by
        // accident; programmatic moveAndRotate (live recenter) is unaffected.
        interactionOptions: const InteractionOptions(
          enableMultiFingerGestureRace: true,
        ),
        initialCameraFit: !live && route.length >= 2
            ? CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(route),
                padding: _routeFitPadding,
              )
            : null,
      ),
      children: [
        const EsriCanvasLayer(),
        const EsriCanvasLayer.labels(),
        if (route.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(points: route, strokeWidth: 5, color: primary),
            ],
          ),
        if (live && route.isNotEmpty)
          MarkerLayer(
            markers: [
              Marker(
                point: route.last,
                width: 44,
                height: 44,
                child: const LivePositionDot(),
              ),
            ],
          ),
        if (!live && route.length >= 2)
          MarkerLayer(
            markers: [
              _startMarker(context.ink, route.first),
              _finishMarker(context.ink, route.last),
            ],
          ),
        if (highlight != null) _HoverMarker(position: highlight!),
      ],
    );
    // Zoom + fit-route controls, mirroring the web route map. Only on the static
    // detail map (a live recording drives the camera itself) and only with a
    // route to frame; they need the caller's controller to move the camera.
    final showControls = !live && controller != null && route.length >= 2;
    if (!showControls) {
      return map;
    }
    return Stack(
      children: [
        Positioned.fill(child: map),
        Positioned(
          top: 12,
          left: 12,
          child: _ZoomControls(controller: controller!),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: MapOverlayButton(
            icon: PhosphorIconsBold.cornersOut,
            tooltipKey: 'sport.trainings.reset_view',
            onTap: () => controller!.fitCamera(
              CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(route),
                padding: _routeFitPadding,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The start as a small light dot ringed in the page colour, no icon: the
  /// finish is the route's one marker. Same on every map in the app.
  Marker _startMarker(InsulinkColors colors, LatLng point) {
    return Marker(
      point: point,
      width: 17,
      height: 17,
      child: Container(
        decoration: BoxDecoration(
          color: colors.text,
          shape: BoxShape.circle,
          border: Border.all(color: colors.ground, width: 3),
        ),
      ),
    );
  }

  /// The finish: a light disc with a dark flag, no colour, so neither end of
  /// the route reads as good or bad.
  Marker _finishMarker(InsulinkColors colors, LatLng point) {
    return Marker(
      point: point,
      width: 32,
      height: 32,
      child: Container(
        decoration: BoxDecoration(
          color: colors.text,
          shape: BoxShape.circle,
          border: Border.all(color: colors.ground, width: 2),
        ),
        child: Icon(PhosphorIconsFill.flag, color: colors.ground, size: 16),
      ),
    );
  }
}

/// The stacked zoom-in / zoom-out buttons overlaid on the detail map — each
/// nudges the camera one level.
class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.controller});

  final MapController controller;

  void _zoomBy(double delta) {
    final camera = controller.camera;
    controller.move(camera.center, camera.zoom + delta);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MapOverlayButton(
          icon: PhosphorIconsBold.plus,
          tooltipKey: 'sport.trainings.zoom_in',
          onTap: () => _zoomBy(1),
        ),
        const SizedBox(height: 8),
        MapOverlayButton(
          icon: PhosphorIconsBold.minus,
          tooltipKey: 'sport.trainings.zoom_out',
          onTap: () => _zoomBy(-1),
        ),
      ],
    );
  }
}

/// One round button floating over a map (zoom, fit, and the live training's
/// back and pause): 44 px, the page colour at 85 % so the tiles
/// show faintly through, the glyph in the text colour.
class MapOverlayButton extends StatelessWidget {
  const MapOverlayButton({
    super.key,
    required this.icon,
    required this.tooltipKey,
    required this.onTap,
  });

  final IconData icon;
  final String tooltipKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return Tooltip(
      message: Locales.string(context, tooltipKey),
      child: Material(
        color: colors.ground.withValues(alpha: 0.85),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: InkSpace.minTouch,
            child: Icon(icon, size: 20, color: colors.text),
          ),
        ),
      ),
    );
  }
}

/// The chart-hover position on the route. It glides to each new position
/// instead of jumping, so sweeping a finger along the chart draws a smooth
/// trace on the map. A light disc ringed in the page colour.
class _HoverMarker extends StatelessWidget {
  const _HoverMarker({required this.position});

  final LatLng position;

  @override
  Widget build(BuildContext context) {
    final colors = context.ink;
    return TweenAnimationBuilder<LatLng>(
      tween: _LatLngTween(begin: position, end: position),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      builder: (context, point, _) => MarkerLayer(
        markers: [
          Marker(
            point: point,
            width: 24,
            height: 24,
            child: Container(
              decoration: BoxDecoration(
                color: colors.text,
                shape: BoxShape.circle,
                border: Border.all(color: colors.ground, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: colors.ground.withValues(alpha: 0.5),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interpolates a map position, for [TweenAnimationBuilder].
class _LatLngTween extends Tween<LatLng> {
  _LatLngTween({required LatLng begin, required LatLng end})
    : super(begin: begin, end: end);

  @override
  LatLng lerp(double t) => LatLng(
    begin!.latitude + (end!.latitude - begin!.latitude) * t,
    begin!.longitude + (end!.longitude - begin!.longitude) * t,
  );
}

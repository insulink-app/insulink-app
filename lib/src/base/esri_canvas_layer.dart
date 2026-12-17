import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:insulink/src/theme/insulink_theme.dart';

/// Esri's Gray Canvas basemaps: a quiet grey map with a real dark counterpart,
/// which is what a route line wants behind it. No API key.
///
/// They replaced CartoDB's Positron/Dark Matter, which CARTO now stamps "API
/// KEY REQUIRED" across, and plain OpenStreetMap, whose single busy style had
/// to be inverted into a dark mode that looked like a photo negative. Esri
/// splits a style in two: the [_lightBase] map and the [_lightLabels] place
/// names over it, both drawn UNDER the route.
const _esri = 'https://services.arcgisonline.com/ArcGIS/rest/services/Canvas';
const _lightBase = '$_esri/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}';
const _lightLabels =
    '$_esri/World_Light_Gray_Reference/MapServer/tile/{z}/{y}/{x}';
const _darkBase = '$_esri/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}';
const _darkLabels =
    '$_esri/World_Dark_Gray_Reference/MapServer/tile/{z}/{y}/{x}';

/// The deepest zoom Esri actually draws. Past it the service answers with a
/// placeholder tile reading "Map data not yet available" — so without this the
/// map fills with that text the moment the user zooms in one step too far.
/// [TileLayer.maxNativeZoom] scales the z16 tile up instead.
const _maxNativeZoom = 16;

/// The brightness of a road on Esri's dark canvas (0..1). The tint maps it to
/// the app's line colour; everything darker (land, water) falls between that
/// and the page colour.
const _roadLuminance = 0.45;

/// One tile layer of the basemap, in the theme's own variant. Two of them are
/// stacked under whatever a map shows: the map, then its [labels].
///
/// The dark map is recoloured, and is what the two-layer split buys us: Esri's
/// dark canvas is a mid grey that glows against this app's much darker page,
/// but tinting the whole map would take the place names down with it. Only the
/// base layer is tinted; the labels stay as bright as they were.
class EsriCanvasLayer extends StatelessWidget {
  const EsriCanvasLayer({super.key}) : labels = false;

  const EsriCanvasLayer.labels({super.key}) : labels = true;

  final bool labels;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TileLayer(
      urlTemplate: _url(isDark),
      maxNativeZoom: _maxNativeZoom,
      userAgentPackageName: 'de.insulink.app',
      tileBuilder: isDark && !labels ? _tintTiles : null,
      // Degrade quietly without network (e.g. in the emulator) instead of
      // logging every missing tile as an exception.
      evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
      errorTileCallback: (tile, error, stackTrace) {},
    );
  }

  String _url(bool isDark) {
    if (labels) {
      return isDark ? _darkLabels : _lightLabels;
    }
    return isDark ? _darkBase : _lightBase;
  }

  /// Turns the grey dark canvas into the app's own slate: each pixel's
  /// brightness is laid out from the page colour (black, the water) up to
  /// the line colour (a road), so the map sits in the palette of the panels
  /// around it instead of a neutral grey.
  Widget _tintTiles(BuildContext context, Widget tile, TileImage image) {
    final colors = context.ink;
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(_tintMatrix(colors.ground, colors.line)),
      child: tile,
    );
  }

  List<double> _tintMatrix(Color dark, Color road) {
    List<double> row(double from, double to) {
      final span = (to - from) / _roadLuminance;
      return [0.2126 * span, 0.7152 * span, 0.0722 * span, 0, from * 255];
    }

    return [
      ...row(dark.r, road.r),
      ...row(dark.g, road.g),
      ...row(dark.b, road.b),
      0, 0, 0, 1, 0, //
    ];
  }
}

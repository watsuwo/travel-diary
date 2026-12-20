// 地図 (Google マップ)。行きたい場所の地図・場所の詳細の小さな地図・位置を決める画面・記録の地図で使う。
// 地図はネイティブの部品なので、テストでは mapViewBuilderProvider を差し替えて、代わりの部品を出す。
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';

/// 地図に立てるピン。
class const MapPin({
  required final String id,
  required final String title,
  required final PlaceLocation location,

  /// 吹き出しで題の下に出す文 (記録の地図の行った回数)。
  final String? snippet,
});

/// 地図に出すものと、操作を受けるところ。
class const MapViewConfig({
  /// ピン。全部が入るように地図を合わせる。
  final List<MapPin> pins = const [],

  /// ピンの吹き出しを押したとき (ピンの id)。
  final void Function(String id)? onPinTap,

  /// 地図を押したとき (位置を決める画面)。
  final void Function(PlaceLocation location)? onMapTap,

  /// false なら動かせない (場所の詳細の小さな地図)。
  final bool interactive = true,

  /// ピンがないときの中心。null なら東京駅のあたり。
  final PlaceLocation? fallbackCenter,

  /// 変わったら、地図をこの位置に動かす (位置を決める画面の検索)。
  final PlaceLocation? focus,
});

typedef MapViewBuilder = Widget Function(MapViewConfig config);

/// 地図の部品を作る。テストでは差し替える。
final mapViewBuilderProvider = Provider<MapViewBuilder>(
  (ref) =>
      (config) => GoogleMapView(config: config),
);

/// 東京駅のあたり。ピンがひとつもないときの中心。
const defaultMapCenter = PlaceLocation(35.6812, 139.7671);

/// Google マップで出す地図。
class GoogleMapView extends StatefulWidget {
  const GoogleMapView({super.key, required this.config});

  final MapViewConfig config;

  @override
  State<GoogleMapView> createState() => _GoogleMapViewState();
}

class _GoogleMapViewState extends State<GoogleMapView> {
  GoogleMapController? _controller;

  static LatLng _latLng(PlaceLocation l) => LatLng(l.lat, l.lng);

  @override
  void didUpdateWidget(GoogleMapView old) {
    super.didUpdateWidget(old);
    // 絞り込みでピンが変わったら、全部が入るように合わせ直す
    final before = old.config.pins.map((p) => p.id).toSet();
    final after = widget.config.pins.map((p) => p.id).toSet();
    if (before.length != after.length || !before.containsAll(after)) {
      _fit();
    }
    final focus = widget.config.focus;
    if (focus != null && focus != old.config.focus) {
      _controller?.animateCamera(
        CameraUpdate.newLatLngZoom(_latLng(focus), 16),
      );
    }
  }

  CameraPosition get _initial {
    final pins = widget.config.pins;
    if (pins.length == 1) {
      return CameraPosition(target: _latLng(pins.single.location), zoom: 15);
    }
    return CameraPosition(
      target: _latLng(widget.config.fallbackCenter ?? defaultMapCenter),
      zoom: widget.config.fallbackCenter == null ? 11 : 15,
    );
  }

  /// ピンが 2 つ以上なら、全部が入るように合わせる。
  void _fit() {
    final pins = widget.config.pins;
    final controller = _controller;
    if (controller == null || pins.length < 2) return;
    final lats = pins.map((p) => p.location.lat);
    final lngs = pins.map((p) => p.location.lng);
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(lats.reduce(math.min), lngs.reduce(math.min)),
          northeast: LatLng(lats.reduce(math.max), lngs.reduce(math.max)),
        ),
        48,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.config;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return GoogleMap(
      initialCameraPosition: _initial,
      onMapCreated: (controller) {
        _controller = controller;
        _fit();
      },
      markers: {
        for (final pin in c.pins)
          Marker(
            markerId: MarkerId(pin.id),
            position: _latLng(pin.location),
            // 深い青緑 (DESIGN.md「色」の primary) に近い色相。ローズは日付印などだけに使うので、ピンには使わない
            icon: BitmapDescriptor.defaultMarkerWithHue(192),
            infoWindow: InfoWindow(
              title: pin.title,
              snippet: pin.snippet,
              onTap: c.onPinTap == null ? null : () => c.onPinTap!(pin.id),
            ),
          ),
      },
      onTap: c.onMapTap == null
          ? null
          : (p) => c.onMapTap!(PlaceLocation(p.latitude, p.longitude)),
      colorScheme: dark ? MapColorScheme.dark : MapColorScheme.light,
      zoomGesturesEnabled: c.interactive,
      scrollGesturesEnabled: c.interactive,
      rotateGesturesEnabled: c.interactive,
      tiltGesturesEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      myLocationButtonEnabled: false,
      liteModeEnabled: !c.interactive,
    );
  }
}

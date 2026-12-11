// 写真を撮った位置の近くの施設を探す (思い出にするときの「写真を撮った近くの場所」)。iOS だけ。
// MapKit の MKLocalPointsOfInterestRequest を使う (ios/Runner/AppDelegate.swift の NearbyPlacesPlugin)。
// キーも料金も要らない。位置は Apple の地図サービスに送られる (地図の検索と同じ)。名前や写真は送らない。
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models.dart';

/// 近くの施設 1 つ。[distance] は探した位置からのメートル。
typedef NearbyPlace = ({
  String name,
  PlaceLocation location,
  String address,
  PlaceTag? tag,
  double distance,
});

/// [at] の近く ([radius] メートル以内) の施設を、近い順に。見つからない・使えない環境では空。
typedef NearbyPlaceSearch = Future<List<NearbyPlace>> Function(
  PlaceLocation at, {
  double radius,
});

const _channel = MethodChannel('com.watsuwo.odekake/nearby');

/// 端末の近くの施設の検索。テストでは差し替える。
final nearbyPlaceSearchProvider = Provider<NearbyPlaceSearch>(
  (ref) => Platform.isIOS ? devicePointsOfInterest : noNearbyPlaces,
);

Future<List<NearbyPlace>> noNearbyPlaces(
  PlaceLocation at, {
  double radius = 100,
}) async => const [];

Future<List<NearbyPlace>> devicePointsOfInterest(
  PlaceLocation at, {
  double radius = 100,
}) async {
  final List<Object?> raw;
  try {
    raw =
        await _channel.invokeListMethod<Object?>('pointsOfInterest', {
          'lat': at.lat,
          'lng': at.lng,
          'radius': radius,
        }) ??
        const [];
  } on PlatformException {
    return const [];
  } on MissingPluginException {
    return const [];
  }
  final found = <NearbyPlace>[
    for (final r in raw)
      if (r case {
        'name': final String name,
        'lat': final num lat,
        'lng': final num lng,
        'distance': final num distance,
      })
        (
          name: name,
          location: PlaceLocation(lat.toDouble(), lng.toDouble()),
          address: switch (r['address']) {
            final String a => a,
            _ => '',
          },
          tag: tagForPoiCategory(switch (r['category']) {
            final String c => c,
            _ => '',
          }),
          distance: distance.toDouble(),
        ),
  ]..sort((a, b) => a.distance.compareTo(b.distance));
  return found;
}

/// MapKit の施設の種類 (MKPOICategory…) を、行きたい場所のタグにする。合うものがなければ null (タグなし)。
PlaceTag? tagForPoiCategory(String category) {
  final c = category.replaceFirst('MKPOICategory', '');
  const food = {
    'Restaurant',
    'Cafe',
    'Bakery',
    'Brewery',
    'Winery',
    'Distillery',
    'Nightlife',
  };
  const shop = {'Store', 'FoodMarket'};
  const sightseeing = {
    'Museum',
    'AmusementPark',
    'Aquarium',
    'Zoo',
    'Theater',
    'MovieTheater',
    'Stadium',
    'Landmark',
    'Castle',
    'Planetarium',
    'MusicVenue',
    'Library',
    'Fairground',
    'Spa',
    'Bowling',
    'MiniGolf',
    'GoKart',
  };
  const nature = {
    'Park',
    'NationalPark',
    'Beach',
    'Marina',
    'Campground',
    'NationalMonument',
    'Fishing',
    'Hiking',
  };
  const trip = {'Hotel', 'Airport'};
  if (food.contains(c)) return PlaceTag.food;
  if (shop.contains(c)) return PlaceTag.shop;
  if (sightseeing.contains(c)) return PlaceTag.sightseeing;
  if (nature.contains(c)) return PlaceTag.nature;
  if (trip.contains(c)) return PlaceTag.trip;
  return null;
}

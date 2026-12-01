import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:odekake_techo/data/place_search.dart';
import 'package:odekake_techo/domain/models.dart';

void main() {
  test('一覧の名前は住所の部品を並べる。近くの施設の名前は使わない。部品がなければ探した文字', () {
    expect(
      placemarkLabel(
        Placemark(
          name: '鎌倉市役所',
          administrativeArea: '神奈川県',
          locality: '鎌倉市',
          subLocality: '御成町',
        ),
        fallback: '鎌倉駅',
      ),
      '神奈川県 鎌倉市 御成町',
    );
    expect(placemarkLabel(Placemark(), fallback: '鎌倉駅'), '鎌倉駅');
  });

  test('地域は、都道府県 (administrativeArea) と、市区町村 (locality、なければ subAdministrativeArea)', () {
    expect(
      placemarkArea(Placemark(administrativeArea: '神奈川県', locality: '鎌倉市')),
      const PlaceArea(prefecture: '神奈川県', city: '鎌倉市'),
    );
    expect(
      placemarkArea(
        Placemark(administrativeArea: '東京都', subAdministrativeArea: '大島町'),
      ),
      const PlaceArea(prefecture: '東京都', city: '大島町'),
    );
    expect(
      placemarkArea(Placemark(administrativeArea: '北海道')),
      const PlaceArea(prefecture: '北海道'),
    );
    expect(placemarkArea(Placemark(locality: '鎌倉市')), isNull);
    expect(placemarkArea(Placemark(administrativeArea: ' ')), isNull);
  });
}

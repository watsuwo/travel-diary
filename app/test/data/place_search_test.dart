import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:odekake_techo/data/place_search.dart';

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
}

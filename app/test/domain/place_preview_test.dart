import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:odekake_techo/domain/place_preview.dart';

void main() {
  test('説明文といっしょに届いた URL から、URL だけを取り出す', () {
    expect(
      extractUrl('週末ここ行きたい！ https://www.instagram.com/p/abc/?igsh=x よさそう'),
      'https://www.instagram.com/p/abc/?igsh=x',
    );
    expect(
      extractUrl('喫茶 ふたり\nhttps://maps.app.goo.gl/AbCdEf'),
      'https://maps.app.goo.gl/AbCdEf',
    );
    expect(extractUrl('https://example.com'), 'https://example.com');
  });

  test('末尾の句読点・閉じかっこは含めない。URL の中のかっこは残す', () {
    expect(extractUrl('ここ(https://tabelog.com/a/)。'), 'https://tabelog.com/a/');
    expect(extractUrl('見て https://example.com/x.'), 'https://example.com/x');
    expect(
      extractUrl('https://ja.wikipedia.org/wiki/東京_(都市)'),
      'https://ja.wikipedia.org/wiki/東京_(都市)',
    );
    expect(extractUrl('「https://example.com/y」'), 'https://example.com/y');
  });

  test('URL がなければ null', () {
    expect(extractUrl('海辺のカフェ'), isNull);
    expect(extractUrl('ftp://example.com'), isNull);
    expect(extractUrl('https://'), isNull);
    expect(extractUrl(''), isNull);
  });

  test('関数の返り値を読む。空の文字は null にする', () {
    final p = PlacePreview.fromJson({'title': ' 喫茶 ふたり ', 'siteName': ''});
    expect(p.title, '喫茶 ふたり');
    expect(p.siteName, isNull);
    expect(PlacePreview.fromJson({}).title, isNull);
  });

  test('関数の返り値の位置を読む。形が違えば null', () {
    expect(
      PlacePreview.fromJson({
        'title': 'a',
        'location': {'lat': 35.6, 'lng': 139.7},
      }).location,
      const PlaceLocation(35.6, 139.7),
    );
    expect(PlacePreview.fromJson({'location': null}).location, isNull);
    expect(PlacePreview.fromJson({'location': 'x'}).location, isNull);
    expect(
      PlacePreview.fromJson({
        'location': {'lat': 200, 'lng': 0},
      }).location,
      isNull,
    );
  });

  test('保存元として開くのは http・https の URL だけ (相手が書いた値なので、ほかのアプリを動かす URL は開かない)', () {
    expect(
      webUrl('https://www.instagram.com/p/abc/'),
      Uri.parse('https://www.instagram.com/p/abc/'),
    );
    expect(webUrl(' http://example.com '), Uri.parse('http://example.com'));
    for (final bad in [
      'javascript:alert(1)',
      'intent://scan/#Intent;scheme=zxing;end',
      'tel:0120000000',
      'sms:0120000000',
      'file:///etc/passwd',
      'someapp://pay?amount=1000',
      'https:///nohost',
      '',
      'ただの文',
    ]) {
      expect(webUrl(bad), isNull, reason: bad);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:odekake_techo/data/app_repository.dart';
import 'package:odekake_techo/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('保存したものを読み戻せる', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalAppRepository(await SharedPreferences.getInstance());
    expect(await repo.load(), isNull);
    await repo.save(const AppData(uid: 'me'));
    expect((await repo.load())!.uid, 'me');
  });

  test('読めないデータは消さずに退避して、エラーにする', () async {
    SharedPreferences.setMockInitialValues({LocalAppRepository.key: '{broken'});
    final prefs = await SharedPreferences.getInstance();
    final repo = LocalAppRepository(prefs);
    await expectLater(repo.load(), throwsA(anything));
    expect(prefs.getString(LocalAppRepository.brokenKey), '{broken');
    expect(prefs.getString(LocalAppRepository.key), '{broken');
  });
}

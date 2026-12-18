// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get browseCommonFilter => '絞り込み';

  @override
  String browseCommonResultCount(int count) {
    return '$count件';
  }

  @override
  String browsePlaceMapMissing(int count) {
    return '地図上の位置が未設定の場所が$count件あります。';
  }

  @override
  String get browseCommonList => '一覧で見る';

  @override
  String get appTitle => 'お出かけ手帳';

  @override
  String get appTagline => '行きたい場所を持ち寄って、\n次の休みの計画を。';

  @override
  String get loadError => 'データを読み込めませんでした。通信できる場所で、もう一度読み込んでください。';

  @override
  String get loadRetry => 'もう一度読み込む';

  @override
  String get commonCancel => 'やめる';

  @override
  String get commonDeleteTooltip => '削除';

  @override
  String get commonConfirmDelete => '削除';

  @override
  String get commonSave => '保存';

  @override
  String get commonEditTooltip => '編集';

  @override
  String get listSeparator => '・';

  @override
  String dateWithRelative(String date, String relative) {
    return '$date・$relative';
  }

  @override
  String get relativeToday => '今日';

  @override
  String get relativeTomorrow => '明日';

  @override
  String relativeInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'あと$count日',
    );
    return '$_temp0';
  }

  @override
  String relativeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count日前',
    );
    return '$_temp0';
  }

  @override
  String anniversaryMonthly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか月記念日',
    );
    return '$_temp0';
  }

  @override
  String anniversaryYearly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count周年',
    );
    return '$_temp0';
  }

  @override
  String anniversaryHundredDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count日目',
    );
    return '$_temp0';
  }

  @override
  String get placeTagFood => 'ご飯';

  @override
  String get placeTagShop => 'お店';

  @override
  String get placeTagSightseeing => '観光';

  @override
  String get placeTagNature => '自然';

  @override
  String get placeTagTrip => '旅行';

  @override
  String get tabHome => 'ホーム';

  @override
  String get tabCalendar => 'カレンダー';

  @override
  String get tabPlaces => '行きたい';

  @override
  String get tabMemories => '思い出';

  @override
  String get addPlanTooltip => '予定を追加';

  @override
  String get savePlaceButton => '保存';

  @override
  String get addMemoryTooltip => '思い出を追加';

  @override
  String get homeNextPlanHeading => '次のおでかけ';

  @override
  String homeMakeMemoryPrompt(String title) {
    return '「$title」を思い出にする？';
  }

  @override
  String homeOnThisDay(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years年前の今日',
    );
    return '$_temp0';
  }

  @override
  String get inviteTitle => '相手の招待';

  @override
  String get inviteSendLine => 'LINEで送る';

  @override
  String get inviteCopy => 'コピー';

  @override
  String get inviteCopied => '招待のメッセージをコピーしました';

  @override
  String get inviteServerNote => 'この版では、相手はまだ参加できません。';

  @override
  String get inviteLifetime => '発行から24時間使えます';

  @override
  String get inviteExpired => '招待コードの有効期限が切れました。新しいコードを発行してください。';

  @override
  String get inviteReissue => 'コードを再発行';

  @override
  String get inviteReissued => '新しい招待コードを発行しました';

  @override
  String inviteMessage(String code) {
    return '「お出かけ手帳」で、行きたい場所をいっしょに貯めて。招待コード (写真の鍵つき): $code';
  }

  @override
  String get calendarPrevMonth => '前の月';

  @override
  String get calendarNextMonth => '次の月';

  @override
  String get calendarAddPlanLabel => '予定の名前';

  @override
  String get calendarAddPlanSubmit => '追加';

  @override
  String get calendarNoPlans => '予定はありません。';

  @override
  String get calendarLegendPlan => 'ふたりの予定';

  @override
  String get calendarLegendSpecial => '記念日';

  @override
  String get calendarBirthday => '誕生日';

  @override
  String get calendarOpenMemoryTooltip => '思い出を見る';

  @override
  String get calendarLegendBusy => '予定あり';

  @override
  String get calendarToday => '今日';

  @override
  String get calendarMakeMemoryTooltip => '思い出にする';

  @override
  String calendarDeletePlanTitle(String title) {
    return '「$title」の予定を削除しますか？';
  }

  @override
  String get calendarDeletePlanConfirm => '相手のカレンダーからも消え、元に戻せません。';

  @override
  String get makeMemoryTitle => '思い出にする';

  @override
  String get makeMemoryTitleLabel => 'タイトル';

  @override
  String get makeMemoryPhotosHeading => '残す写真';

  @override
  String get makeMemoryRemovePhoto => '外す';

  @override
  String get makeMemoryPhotosHint => '選んだ写真だけを残します。';

  @override
  String get makeMemorySave => '思い出に残す';

  @override
  String get placesEmptyTitle => '行きたい場所はまだありません。';

  @override
  String get placesEmptyBody => 'Instagram や Google マップで見つけた場所を共有すると、ここに入ります。';

  @override
  String get placesEmptySave => '場所を保存';

  @override
  String get savePlaceNewTitle => '行きたい場所の保存';

  @override
  String get savePlaceEditTitle => '行きたい場所の編集';

  @override
  String get savePlaceNameLabel => '名前(お店・場所)';

  @override
  String get savePlaceTagLabel => 'タグ';

  @override
  String get savePlaceUrlLabel => 'URL';

  @override
  String get savePlaceUrlHint => 'Instagram・Google マップなどのリンク';

  @override
  String get savePlaceReadingUrl => 'URL から名前を読み取っています…';

  @override
  String get savePlaceReadUrlFailed => '名前を読み取れませんでした。手で入力してください。';

  @override
  String get savePlaceLocationLabel => '地図の位置';

  @override
  String get savePlaceLocationUnset => '地図で選ぶ';

  @override
  String get savePlaceLocationSet => '地図で位置を確認';

  @override
  String get savePlaceLocationThisPlace => 'この場所';

  @override
  String get placeDeleted => 'この場所は削除されました';

  @override
  String get placePartnerFallback => '相手';

  @override
  String placeDeleteTitle(String name) {
    return '「$name」を行きたい場所から削除しますか？';
  }

  @override
  String get placeDeleteConfirm => '相手の一覧からも消え、元に戻せません。';

  @override
  String placeDeleteConfirmPlan(String date) {
    return '相手の一覧からも消え、元に戻せません。$dateの予定は残ります。';
  }

  @override
  String placeDeleteConfirmPlans(int count) {
    return '相手の一覧からも消え、元に戻せません。この場所を入れた予定$count件は残ります。';
  }

  @override
  String get placeAddressHeading => '場所';

  @override
  String get placeOpenMap => '地図で見る';

  @override
  String get placeRoute => '経路';

  @override
  String get planDetailPlaces => '行く場所';

  @override
  String get planDeleted => 'この予定は削除されました';

  @override
  String get placeOpenSource => '保存元を開く';

  @override
  String get placeSchedule => 'この日行く';

  @override
  String get datePickTitle => 'いつ行く？';

  @override
  String get datePickFreeDays => '予定の入っていない日';

  @override
  String get datePickOther => 'ほかの日を選ぶ';

  @override
  String datePickScheduled(String date, String name) {
    return '$dateに「$name」を予定に入れました';
  }

  @override
  String get memoriesFirstHint => 'おでかけを、写真といっしょに残せます。';

  @override
  String get memoriesEmpty => 'まだ思い出はありません。';

  @override
  String memoriesPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '写真$count枚',
    );
    return '$_temp0';
  }

  @override
  String get memoriesAddPhotoTooltip => '写真を足す';

  @override
  String get memoryDeleted => 'この思い出は削除されました';

  @override
  String memoryDeleteTitle(String title) {
    return '「$title」の思い出と写真を削除しますか？';
  }

  @override
  String get memoryDeleteConfirm => '相手の思い出からも消え、元に戻せません。';

  @override
  String get memoryPhotoDeleteTitle => 'この写真を削除しますか？';

  @override
  String get memorySavePhotoTooltip => '端末に保存';

  @override
  String memoryPhotoSaved(String date) {
    return '$dateの写真として、端末に保存しました';
  }

  @override
  String get memoryPhotoSaveDenied => '写真を保存できませんでした。端末の設定で、写真への追加を許可してください。';

  @override
  String get memoryPhotoSaveFailed => '写真を保存できませんでした。もう一度試してください。';

  @override
  String memoryPhotoCounter(int index, int count) {
    return '$index / $count';
  }

  @override
  String memoryPhotoLabel(int index, int count) {
    return '写真($count枚中$index枚目)';
  }

  @override
  String get memoryPlaceHeading => '行った場所';

  @override
  String get pairingNameLabel => 'あなたの呼び名';

  @override
  String get pairingBirthdayLabel => 'あなたの誕生日';

  @override
  String get pairingPickBirthday => '誕生日を選ぶ';

  @override
  String pairingStartedOn(String date) {
    return '付き合った日: $date';
  }

  @override
  String get pairingStart => 'はじめる';

  @override
  String get pairingStartHint => 'はじめたら、招待コードを相手に送ります。';

  @override
  String get pairingJoinHint => '相手から届いた招待コードを、写真の鍵つきのまま貼り付けて、相手の手帳に参加します。';

  @override
  String get pairingCodeLabel => '招待コード';

  @override
  String get pairingJoinSubmit => '参加';

  @override
  String get pairJoinServerRequired => 'この版では、招待コードで参加できません。';

  @override
  String get pairJoinNotFound => '招待コードが見つかりません。もう一度確かめてください。';

  @override
  String get pairJoinExpired => 'この招待コードは有効期限が切れています。相手に新しいコードを発行してもらってください。';

  @override
  String get pairJoinPairFull => 'このペアには、すでに2人が参加しています。';

  @override
  String get pairJoinAlreadyPaired => 'すでにペアに参加しています。';

  @override
  String get pairJoinUnavailable => '参加できませんでした。通信できる場所で、もう一度試してください。';

  @override
  String get settingsTitle => '設定';

  @override
  String get settingsGroupPair => 'ふたり';

  @override
  String get settingsGroupApp => 'アカウントとヘルプ';

  @override
  String get settingsMyName => 'あなたの呼び名';

  @override
  String get settingsMyBirthday => 'あなたの誕生日';

  @override
  String get settingsBirthdayUnset => '未設定';

  @override
  String get settingsStartedOnUnset => '未設定';

  @override
  String get settingsStartedOn => '付き合った日';

  @override
  String get settingsUnpaired => 'ペアは解除済みです';

  @override
  String settingsUnpairedOn(String date) {
    return '$dateに解除しました';
  }

  @override
  String get settingsUnpair => 'ペアの解除';

  @override
  String get appLockTitle => 'アプリロック';

  @override
  String get appLockSubtitle => '開くときに Face ID・指紋などで本人確認をします。この端末だけの設定です。';

  @override
  String get appLockEnabled => 'アプリロックをオンにしました';

  @override
  String get appLockEnableFailed => '本人確認ができなかったので、オフのままにしました';

  @override
  String get appLockUnavailableTitle => 'アプリロックを使えません';

  @override
  String get appLockUnavailableBody =>
      'この端末には Face ID・指紋・パスコードなどの画面ロックが設定されていません。端末の設定で画面ロックを設定してから、もう一度オンにしてください。';

  @override
  String get appLockEnableReason => 'アプリロックをオンにするために、本人確認をします';

  @override
  String get appLockUnlockReason => '「お出かけ手帳」のロックを解除します';

  @override
  String get lockScreenLocked => 'ロック中';

  @override
  String get lockScreenUnlock => 'ロックを解除';

  @override
  String get lockScreenFailed => '解除できませんでした。もう一度試してください。';

  @override
  String get lockScreenTurnedOff => '端末に画面ロックがないため、アプリロックをオフにしました';

  @override
  String get unpairTitle => 'ペアの解除';

  @override
  String get unpairIntro => '解除すると、次のようになります。';

  @override
  String get unpairConsequenceSharing => '共有が止まります';

  @override
  String get unpairConsequenceSharingDetail => '「1年前の今日」や「思い出にする？」も出なくなります。';

  @override
  String get unpairConsequenceNoApproval => '元に戻せません';

  @override
  String get unpairConsequenceNoApprovalDetail =>
      'このペアには、あとから戻れません。相手の承認はいりません。';

  @override
  String unpairConsequenceDeletion(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days日後にすべて削除します',
    );
    return '$_temp0';
  }

  @override
  String get unpairConsequenceDeletionDetail => 'ふたりの行きたい場所・予定・思い出・写真を削除します。';

  @override
  String get unpairConsequenceExport => 'それまでは書き出せます';

  @override
  String get unpairConsequenceExportDetail =>
      '自分が作った行きたい場所・予定・思い出と写真です。相手が作ったものは書き出せません。';

  @override
  String get unpairConfirmTitle => 'ペアを解除しますか？';

  @override
  String get unpairConfirmBody => '解除すると元に戻せません。';

  @override
  String get unpairConfirmSubmit => '解除';

  @override
  String get unpairSubmit => 'ペアを解除';

  @override
  String get unpairedTitle => 'ペアを解除しました';

  @override
  String unpairedDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'あと$days日',
    );
    return '$_temp0';
  }

  @override
  String get unpairedDeletingSoon => 'まもなく削除します';

  @override
  String unpairedBody(String date) {
    return '$dateに、ふたりの行きたい場所・予定・思い出・写真を削除します。それまでは、自分が作ったものを書き出せます。';
  }

  @override
  String get unpairedExport => '自分の投稿を書き出す';

  @override
  String get unpairedStartOver => 'はじめからやり直す';

  @override
  String get unpairedStartOverConfirm =>
      'この端末の行きたい場所・予定・思い出・写真をすべて削除して、はじめからやり直します。書き出していない投稿は戻せません。';

  @override
  String exportMissingPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '写真$count枚を読み込めませんでした。通信できる場所で、もう一度書き出してください。',
    );
    return '$_temp0';
  }

  @override
  String get saveFailed => '保存できませんでした。もう一度試してください。';

  @override
  String get exportFailed => '書き出せませんでした。もう一度試してください。';

  @override
  String get placesShowMap => '地図で見る';

  @override
  String get placesShowList => 'リストで見る';

  @override
  String placesMapUnplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件はまだ地図に置かれていません。場所の画面の「地図で位置を決める」から置けます。',
    );
    return '$_temp0';
  }

  @override
  String get placeSetLocation => '地図で位置を決める';

  @override
  String get placeChangeLocation => '位置を変更';

  @override
  String get mapPickTitle => '地図で位置を決める';

  @override
  String mapPickHint(String name) {
    return '「$name」の位置を地図で押してください。';
  }

  @override
  String get mapPickSave => 'この位置にする';

  @override
  String get mapPickClear => '位置を外す';

  @override
  String get calendarSyncTitle => '端末のカレンダーを使う';

  @override
  String get calendarSyncSubtitle => '予定のある日だけを相手と共有し、空き日の提案に使います。名前や時間は送りません。';

  @override
  String get calendarSyncDenied => 'カレンダーへのアクセスが許可されていません';

  @override
  String get calendarSyncOpenSettings => '設定を開く';

  @override
  String get calendarPickTitle => '読むカレンダー';

  @override
  String get calendarPickHint => 'チェックしたカレンダーに予定がある日を「予定あり」にします。';

  @override
  String get calendarPickFailed => 'カレンダーを読めませんでした。時間をおいて、もう一度開いてください。';

  @override
  String get datePickUsesCalendars => 'ふたりの端末のカレンダーで予定がある日は除いています。';

  @override
  String get accountTitle => 'アカウント';

  @override
  String get accountSettingsTile => 'アカウント';

  @override
  String get accountSignedInBody =>
      'このアカウントでログインしています。アプリを入れ直したり機種を変えたりしたときは、同じアカウントでログインするとデータに戻れます。';

  @override
  String get signInBody => 'ふたりの手帳は、アカウントに保存します。機種を変えても、同じアカウントでログインすれば戻れます。';

  @override
  String get accountContinueWithApple => 'Apple で続ける';

  @override
  String get accountContinueWithGoogle => 'Google で続ける';

  @override
  String get accountOtherProvider =>
      'このメールアドレスは、もう一方のログインで使われています。前にログインしたときと同じほう(Apple か Google)で、もう一度試してください。';

  @override
  String get accountSignInFailed => 'ログインできませんでした。通信の状態を確かめて、もう一度試してください。';

  @override
  String specialDayBirthdayLabel(String name) {
    return '$nameの誕生日';
  }

  @override
  String specialDayBirthdayAgeLabel(String name, int age) {
    return '$nameの$age歳の誕生日';
  }

  @override
  String specialDayYearsLabel(String title, int years) {
    return '$title($years周年)';
  }

  @override
  String get homeBirthdayPromptTitle => '誕生日を登録する？';

  @override
  String get homeBirthdayPromptBody =>
      '登録すると、カレンダーに出て、近づくとホームでも分かります。ふたりだけに共有されます。';

  @override
  String get homeBirthdayPromptAction => '登録';

  @override
  String get homeBirthdayPromptLater => 'あとで';

  @override
  String question(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'q001': '子どもの頃の旅行で、いちばん覚えている場所は？',
      'q002': '休みの日の理想の朝ごはんは？',
      'q003': 'もう一度行きたいお店は？',
      'q004': '旅先で必ずすることは？',
      'q005': 'いつか泊まってみたい宿は？',
      'q006': '雨の日に行きたくなる場所は？',
      'q007': '最後の晩ごはんを選ぶなら？',
      'q008': '好きな季節と、その季節にしたいことは？',
      'q009': '地元でいちばん好きな場所は？',
      'q010': 'ひとりの休日は、どう過ごす？',
      'q011': '苦手な食べ物と、その理由は？',
      'q012': '一度は行ってみたい国や町は？',
      'q013': '学生の頃によく行った場所は？',
      'q014': 'おでかけの日は、何時に起きる？',
      'q015': '旅行は計画する派？ 行ってから決める派？',
      'q016': '好きなおやつは？',
      'q017': '最近行って、よかった場所は？',
      'q018': '少し遠くても食べに行きたいものは？',
      'q019': '子どもの頃の夢は？',
      'q020': '疲れたときに行きたい場所は？',
      'q021': 'これまででいちばん楽しかったおでかけは？',
      'q022': '夏になったら行きたい場所は？',
      'q023': 'ドライブや散歩で通りたい道は？',
      'q024': '家でいちばん落ち着く場所は？',
      'q025': '景色がきれいだと思った場所は？',
      'q026': '人にすすめたい本や映画は？',
      'q027': '誕生日にしてみたいことは？',
      'q028': '冬になったら行きたい場所は？',
      'q029': '子どもの頃に好きだった食べ物は？',
      'q030': 'いっしょに行きたいけど、まだ言っていない場所は？',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get questionTodayTitle => '今日の質問';

  @override
  String get questionRevealedTitle => 'お互いの答え';

  @override
  String get questionAnswer => '答える';

  @override
  String questionPartnerAnswered(String name) {
    return '$nameはもう答えました。答えると、$nameの答えを見られます。';
  }

  @override
  String questionWaitingPartner(String name) {
    return '$nameの答えを待っています';
  }

  @override
  String get questionNextTomorrow => '次の質問は明日';

  @override
  String get questionHistory => 'これまでの質問';

  @override
  String get questionHistoryEmpty => 'ふたりとも答えた質問は、まだありません。';

  @override
  String get questionAddToPlaces => '行きたい場所に保存';

  @override
  String get questionAnswerLabel => '答え';

  @override
  String get questionAnswerNote => 'ふたりとも答えると、お互いの答えを見られます。答えはあとから変えられません。';

  @override
  String get notificationsTitle => '通知';

  @override
  String get notificationsDeniedShort => '端末の設定でオフになっています';

  @override
  String get notificationsDenied => '端末の設定で、通知がオフになっています。';

  @override
  String get notificationsOpenSettings => '設定を開く';

  @override
  String get notificationsNotDetermined => '通知はまだオンになっていません。';

  @override
  String get notificationsEnable => 'オンにする';

  @override
  String notificationsCategoryPartner(String name) {
    return '$nameの動き';
  }

  @override
  String notificationsCategoryPartnerDetail(String name) {
    return '$nameが行きたい場所を保存した・予定を入れた・思い出を残したとき。夜(22時〜8時)の分は8時にまとめます。';
  }

  @override
  String get notificationsCategoryPlanReminder => '予定の前日';

  @override
  String get notificationsCategoryMakeMemory => 'おでかけの翌朝';

  @override
  String get notificationsCategorySpecialDays => '記念日・誕生日';

  @override
  String get notificationsCategoryQuestions => '今日の質問';

  @override
  String get notificationsCategoryOnThisDay => '1年前の今日';

  @override
  String get notificationsShowContent => '通知に中身を出す';

  @override
  String get notificationsEnabled => '通知を受け取る';

  @override
  String get notificationsEnabledDetail => 'オフにすると、この端末の登録を消し、通知が届かなくなります。';

  @override
  String get notificationsShowContentDetail =>
      'オフにすると、場所・予定・思い出の名前を出さずに通知します。アプリロックがオンのときも、名前は出しません。';

  @override
  String notificationPromptTitle(String name) {
    return '$nameが保存したら通知する？';
  }

  @override
  String get notificationPromptBody =>
      '行きたい場所・予定・思い出が増えたときに通知します。夜は鳴らさず、朝にまとめて送ります。';

  @override
  String get notificationPromptLater => 'あとで';

  @override
  String get notificationPromptEnable => 'オンにする';

  @override
  String get makeMemoryCandidatesTitle => 'その日の写真';

  @override
  String get makeMemoryCandidatesShow => 'その日の写真を見る';

  @override
  String get makeMemoryCandidatesEmpty => 'その日の写真はありません。';

  @override
  String get makeMemoryCandidatesAllChosen => 'その日の写真は、すべて選びました。';

  @override
  String get makeMemoryCandidatesDenied => '写真へのアクセスが許可されていません。';

  @override
  String get makeMemoryCandidatesOpenSettings => '設定を開く';

  @override
  String makeMemoryCandidateLabel(int index) {
    return '$index枚目の写真';
  }

  @override
  String get makeMemoryPreviewTooltip => '大きく見る';

  @override
  String get makeMemoryPreviewAdd => '残す写真に追加';

  @override
  String get makeMemoryPickPhotos => '写真を選ぶ';

  @override
  String get makeMemoryPickOtherPhotos => 'ほかの写真を選ぶ';

  @override
  String get memoriesYearAll => 'すべて';

  @override
  String memoriesYear(int year) {
    return '$year年';
  }

  @override
  String get memoriesViewTimeline => 'タイムライン';

  @override
  String get memoriesShowTimeline => 'タイムラインで見る';

  @override
  String get memoriesViewAlbum => 'アルバム';

  @override
  String get memoriesViewMap => '地図';

  @override
  String get memoriesAlbumEmpty => '写真のある思い出はまだありません。';

  @override
  String memoriesMapUnplaced(int count) {
    return '地図に表示できない思い出が$count件あります。思い出を編集して行った場所を選ぶと、地図に出ます。';
  }

  @override
  String memoriesPinTitle(String name, int count) {
    return '$name($count件)';
  }

  @override
  String memoriesAtPlace(String name) {
    return '$nameの思い出';
  }

  @override
  String memoriesAlbumPhotoLabel(String title, String date) {
    return '$title・$date';
  }

  @override
  String homePartnerNewsTitle(String name) {
    return '$nameの新着';
  }

  @override
  String homePartnerNewsPlace(String relative) {
    return '保存しました($relative)';
  }

  @override
  String homePartnerNewsMemory(String relative) {
    return '思い出を残しました($relative)';
  }

  @override
  String get pairJoinTooManyAttempts =>
      '何度も参加に失敗したため、しばらく参加できません。1時間ほどたってから、もう一度試してください。';

  @override
  String get accountSignOutTile => 'ログアウト';

  @override
  String get accountSignOutTitle => 'ログアウト';

  @override
  String get accountSignOutBody =>
      'ログアウトしても、データは消えません。同じアカウントでログインすると、続きから使えます。';

  @override
  String get accountSignOutSubmit => 'ログアウト';

  @override
  String get accountDeleteTile => 'アカウントの削除';

  @override
  String get deleteAccountTitle => 'アカウントの削除';

  @override
  String get deleteAccountIntro => '削除すると、次のようになります。';

  @override
  String get deleteAccountConsequenceUnpair => 'ペアを解除します';

  @override
  String get deleteAccountConsequenceUnpairDetail =>
      '相手との共有が止まります。相手の承認はいりません。';

  @override
  String get deleteAccountConsequenceMine => '自分の投稿をすぐに削除します';

  @override
  String get deleteAccountConsequenceMineDetail =>
      '自分が作った行きたい場所・予定・思い出と写真・記念日・今日の質問の答えです。相手の画面からも消えます。';

  @override
  String deleteAccountConsequencePartner(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '相手の投稿は$days日後に削除します',
    );
    return '$_temp0';
  }

  @override
  String deleteAccountConsequencePartnerDetail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '相手が書き出せるように、ペアの解除から$days日のあいだ残します。',
    );
    return '$_temp0';
  }

  @override
  String get deleteAccountConsequenceIrreversible => '元に戻せません';

  @override
  String get deleteAccountConsequenceIrreversibleDetail =>
      'Apple・Google のアカウントでログインし直しても、データには戻れません。';

  @override
  String get deleteAccountConsequenceApple => 'Apple でもう一度ログインします';

  @override
  String get deleteAccountConsequenceAppleDetail => '削除の前に、本人確認のために出ます。';

  @override
  String get deleteAccountExportHint =>
      '自分が作った行きたい場所・予定・思い出と写真を、ファイルにして残せます。削除のあとは書き出せません。';

  @override
  String get deleteAccountBeforeHeading => '削除の前に';

  @override
  String get deleteAccountBeforeKey => '機種変更なら、写真の鍵を控える';

  @override
  String get deleteAccountBeforeKeyDetail =>
      '機種変更だけなら、削除はいりません。新しい端末で同じアカウントでログインし、この鍵を入れると、写真も開けます。';

  @override
  String get deleteAccountBeforePartnerPhotos => '相手の写真を端末に保存';

  @override
  String get deleteAccountBeforePartnerPhotosDetail =>
      '相手の投稿は書き出せません。残したい写真は、思い出の写真を開いて、端末に保存してください。';

  @override
  String get deleteAccountSubmit => 'アカウントを削除';

  @override
  String get deleteAccountConfirmTitle => 'アカウントを削除しますか？';

  @override
  String get deleteAccountConfirmBody => '自分の投稿はすぐに消え、元に戻せません。';

  @override
  String get deleteAccountDeleting => 'アカウントを削除しています';

  @override
  String get deleteAccountDone => 'アカウントを削除しました';

  @override
  String get deleteAccountFailed => '削除できませんでした。通信の状態を確かめて、もう一度試してください。';

  @override
  String placeStatusPlanned(String date) {
    return '$dateに行く予定';
  }

  @override
  String get placeStubPlanned => '行く日';

  @override
  String get placeStubVisited => '行った日';

  @override
  String get placeStubUndecided => '日付未定';

  @override
  String get placesStatusTodo => '行きたい';

  @override
  String get placesStatusVisited => '行った';

  @override
  String get placesStatusAll => 'すべて';

  @override
  String listTabLabel(String label, int count) {
    return '$label、$count件';
  }

  @override
  String get placesNoVisited => '行った場所はまだありません。';

  @override
  String get placesOnlyVisited => '行きたい場所はすべて行きました。';

  @override
  String placeStatusVisited(String date) {
    return '$dateに行った';
  }

  @override
  String get placeViewPlan => '予定を見る';

  @override
  String datePickAlreadyPlanned(String date) {
    return '$dateにも予定があります。';
  }

  @override
  String get commonUndo => '元に戻す';

  @override
  String get discardTitle => '書きかけの内容を破棄しますか？';

  @override
  String get discardBody => '入力した内容は保存されません。';

  @override
  String get discardConfirm => '破棄';

  @override
  String get discardKeepEditing => '書き続ける';

  @override
  String get planAddTitle => '予定の追加';

  @override
  String get planEditTitle => '予定の編集';

  @override
  String get planDateLabel => '日付';

  @override
  String get planPlaceLabel => '行きたい場所';

  @override
  String get planEditTooltip => '予定を編集';

  @override
  String get memoryEditTitle => '思い出の編集';

  @override
  String get memoryPlaceAdd => '場所を追加';

  @override
  String get memoryPlaceSeparator => '、';

  @override
  String get memoryPlaceLabel => '行った場所';

  @override
  String get pairingModeCreate => '手帳の作成';

  @override
  String get pairingModeJoin => '手帳への参加';

  @override
  String get savePlaceDuplicateTitle => '同じ場所の保存';

  @override
  String savePlaceDuplicateBody(String name) {
    return '「$name」は、もう行きたい場所にあります。保存すると、一覧に2つ並びます。';
  }

  @override
  String get questionMe => '自分';

  @override
  String get commonCloseTooltip => '閉じる';

  @override
  String get howToTitle => '使い方';

  @override
  String get howToSettingsTile => '使い方';

  @override
  String get howToShareHeading => '行きたい場所の貯め方';

  @override
  String get howToShareTitle => 'ほかのアプリから共有する';

  @override
  String get howToShareStep1 => 'Instagram・食べログ・Google マップなどで、行きたい場所のページを開きます。';

  @override
  String get howToShareStep2 => '「共有」を押して、アプリの一覧から「お出かけ手帳」を選びます。';

  @override
  String get howToShareStep3 => '名前を確かめて、タグを選んで保存します。';

  @override
  String get howToShareSources =>
      'Google マップと食べログは、地図の位置も入ります。Instagram などは名前だけなので、位置は「地図の位置」で選べます。';

  @override
  String get howToFlowHeading => 'できること';

  @override
  String get howToPlacesTitle => '行きたい場所を保存';

  @override
  String get howToPlacesBody =>
      'ふたりで行きたい場所を貯めます。相手が保存した場所には、だれが保存したかが出ます。行った場所は「行った」に分けて見られます。';

  @override
  String get howToPlansTitle => '予定にする';

  @override
  String get howToPlansBody => '場所の「この日行く」を押すと、ふたりの空いている日から選べます。予定はカレンダーに入ります。';

  @override
  String get howToMemoriesTitle => '思い出に残す';

  @override
  String get howToMemoriesBody =>
      '行った翌朝に「思い出にする？」が届きます。その日の写真を選んで残すと、思い出の地図にも出ます。';

  @override
  String get homeWelcomeClose => '閉じる';

  @override
  String get placesHowToShare => '共有のしかた';

  @override
  String placeSavedBy(String name) {
    return '$nameが保存';
  }

  @override
  String calendarMonthPlans(String month) {
    return '$monthの予定';
  }

  @override
  String calendarMonthSpecials(String month) {
    return '$monthの記念日';
  }

  @override
  String get homeMakeMemorySkip => '行かなかった';

  @override
  String homeMonthsAgo(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$monthsか月前の今日',
    );
    return '$_temp0';
  }

  @override
  String get homeFromMemories => '思い出から';

  @override
  String homeAddPhotosTitle(String title) {
    return '「$title」に、あなたの写真も足す？';
  }

  @override
  String homeAddPhotosBody(String partner) {
    return '$partnerが思い出に残しました。あなたが撮った写真も足すと、ふたりのアルバムになります。';
  }

  @override
  String get homeTodoTitle => 'やること';

  @override
  String get homeMemoriesTitle => 'あの日のこと';

  @override
  String homeAddPhotosShort(String partner) {
    return '$partnerが残した思い出です';
  }

  @override
  String get introTitle => 'お出かけ手帳の使い方';

  @override
  String get introLead => '保存した場所をふたりの空いている日の予定にして、行った日の写真を思い出に残します。';

  @override
  String get introStep1Title => '行きたい場所を貯める';

  @override
  String get introStep1Body =>
      'Instagram・食べログ・Google マップなどの「共有」から「お出かけ手帳」を選ぶと、行きたい場所に入ります。';

  @override
  String get introStep2Title => '予定にする';

  @override
  String get introStep2Body => '場所の「この日行く」で、ふたりの空いている日から選べます。';

  @override
  String get introStep3Title => '思い出に残す';

  @override
  String get introStep3Body => '行った翌朝に「思い出にする？」が届きます。その日の写真を選ぶと、思い出に残ります。';

  @override
  String get introLater => 'あとで設定の「使い方」から見られます。';

  @override
  String get introStart => 'はじめる';

  @override
  String get settingsGroupPlanning => 'おでかけの計画';

  @override
  String get settingsGroupNotifications => '通知とロック';

  @override
  String get settingsNotificationsSubtitle => '相手の動き・予定の前日・思い出など';

  @override
  String get memoryPlaceFromMap => '地図から選ぶ';

  @override
  String get memoryPlaceFromMapHint => '行きたい場所にない場所に、ピンを立てて足します。';

  @override
  String get memoryPlaceNameTitle => '場所の名前';

  @override
  String get planTimeLabel => '開始時刻';

  @override
  String ticketStartsAt(String time) {
    return '$time開始';
  }

  @override
  String get planTimeUnset => '時刻を選ぶ';

  @override
  String get planTimeClear => '時刻を外す';

  @override
  String get settingsAddAnniversary => '記念日を追加';

  @override
  String get settingsAddAnniversaryHint => '初めて会った日など、毎年来る日をカレンダーに出します。';

  @override
  String get anniversaryAddTitle => '記念日の追加';

  @override
  String get anniversaryEditTitle => '記念日の編集';

  @override
  String get anniversaryName => '名前';

  @override
  String get anniversaryNameHint => '例: 初めて会った日';

  @override
  String get anniversaryDate => '日付';

  @override
  String get anniversaryDateUnset => '未選択';

  @override
  String get anniversaryNote => '毎年この日にカレンダーに出ます。相手にも共有されます。';

  @override
  String anniversaryDeleteTitle(String title) {
    return '「$title」を削除しますか？';
  }

  @override
  String get anniversaryDeleteConfirm => '相手のカレンダーからも消え、元に戻せません。';

  @override
  String get planTimeDone => 'この時刻にする';

  @override
  String placeSavedByOn(String name, String date) {
    return '$nameが$dateに保存';
  }

  @override
  String placeVisitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count回行った',
    );
    return '$_temp0';
  }

  @override
  String get placeSourceHeading => '保存元';

  @override
  String get placeMemoriesHeading => 'ここでの思い出';

  @override
  String get placeNoLocation => 'まだ位置がありません。地図で位置を決めると、「行きたい」の地図にピンが立ちます。';

  @override
  String get homeSuggestHeading => '次はどこ行く？';

  @override
  String homeSuggestFreeDay(String date) {
    return '$dateは予定なし';
  }

  @override
  String get homeSuggestNoPlaces => '行きたい場所を保存すると、ここに候補が出ます。';

  @override
  String get homeSuggestOpenPlaces => '行きたい場所を見る';

  @override
  String get homeSuggestAnother => 'ほかの場所';

  @override
  String homeSuggestAdded(String date) {
    return '$dateの予定に入れました';
  }

  @override
  String homeJustWentHeading(String date) {
    return '$dateのおでかけ';
  }

  @override
  String get homeUpcomingTitle => '今後の予定';

  @override
  String get mapPickSearchLabel => '住所・駅・施設の名前で探す';

  @override
  String get mapPickSearchTooltip => '検索';

  @override
  String get mapPickSearchEmpty => '見つかりませんでした。住所や駅の名前で探すか、地図を押して決めてください。';

  @override
  String get commonOptional => '任意';

  @override
  String get makeMemoryAddMore => '追加';

  @override
  String get commonAdd => '追加';

  @override
  String get pairingTitle => 'ふたりの手帳をはじめる';

  @override
  String get pairingSubtitle => '手帳を作るか、相手の手帳に参加するかを選びます。';

  @override
  String get pairingCodeHint => '例: ABCDE-23456';

  @override
  String settingsPartnerBirthdayUnset(String name) {
    return '$nameが設定すると出ます';
  }

  @override
  String get diaryDateMonthSelect => '年月を選択';

  @override
  String get diaryDateMonthDone => 'この月を表示';

  @override
  String diaryDatePhotosOn(String date) {
    return '$dateの写真';
  }

  @override
  String get dateWheelDone => 'この日にする';

  @override
  String get dateWheelTurnHint => '年・月・日を回して、選んでください。';

  @override
  String get placePickTitle => '行きたい場所から選ぶ';

  @override
  String get placePickSearchHint => '名前で絞り込む';

  @override
  String get placePickEmpty => '行きたい場所はまだありません。';

  @override
  String get placePickNoMatch => 'その名前の場所はありません。';

  @override
  String placePickDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか所を選ぶ',
      zero: '選ばない',
    );
    return '$_temp0';
  }

  @override
  String get notificationsCategoryPlanReminderDetail =>
      '予定の前の日の20時に、明日の予定を知らせます。';

  @override
  String get notificationsCategoryMakeMemoryDetail =>
      '予定の次の日の9時に、思い出を残すよう声をかけます。';

  @override
  String notificationsCategorySpecialDaysDetail(String name) {
    return '記念日の当日と、$nameの誕生日の7日前・前日の9時に知らせます。';
  }

  @override
  String notificationsCategoryQuestionsDetail(String name) {
    return '$nameが今日の質問に答えたときに知らせます。';
  }

  @override
  String get notificationsCategoryOnThisDayDetail =>
      '1年前の同じ日の思い出があれば、9時に知らせます。';

  @override
  String get notificationsKindsHeading => '知らせること';

  @override
  String get notificationsStyleHeading => '通知の出し方';

  @override
  String notificationsAlwaysNote(String name) {
    return '$nameの参加・ペアの解除・データの削除の予告は、オフにできません。';
  }

  @override
  String get searchClearTooltip => '文字を消す';

  @override
  String get placesSearchHint => '場所名・地域';

  @override
  String get memoriesSearchHint => 'タイトル・場所名';

  @override
  String get listSortTitle => '並べ替え';

  @override
  String get placeSortNewest => '新しく保存した順';

  @override
  String get placeSortOldest => '古く保存した順';

  @override
  String get memorySortNewest => '新しい順';

  @override
  String get memorySortOldest => '古い順';

  @override
  String get filterTag => 'タグ';

  @override
  String get filterTagNone => 'タグなし';

  @override
  String get filterArea => '地域';

  @override
  String get filterAddedBy => '保存した人';

  @override
  String filterChipMore(String first, int count) {
    return '$firstほか$count';
  }

  @override
  String get areaNone => '地域が未設定の場所';

  @override
  String get addedByMe => '自分';

  @override
  String filterSummary(String conditions, int count) {
    return '$conditionsで$count件';
  }

  @override
  String get filterClear => '絞り込みを解除';

  @override
  String filterChipRemove(String label) {
    return '$labelを外す';
  }

  @override
  String get filterSheetClear => '外す';

  @override
  String filterSheetShow(int count) {
    return '$count件を見る';
  }

  @override
  String get placesNoMatch => '条件に合う場所がありません。';

  @override
  String get memoriesNoMatch => '条件に合う思い出がありません。';

  @override
  String get placeSortChipNewest => '新しい順';

  @override
  String get placeSortChipOldest => '古い順';

  @override
  String get browseMemoryYear => '年';

  @override
  String get browseMemoryAllYears => 'すべての年';

  @override
  String get browseMemoryShowAllYears => 'すべての年で検索';

  @override
  String get browseMemoryAlbumFilteredEmpty => '条件に合う思い出に写真がありません。';

  @override
  String get browseMemoryMapEmpty => '地図に表示できる場所がありません。';

  @override
  String get browseMemoryViewEntry => '思い出を開く';

  @override
  String get browseMemoryViewMode => '表示形式';

  @override
  String get homeMakeMemoryDo => '思い出にする';

  @override
  String get homeAddPhotosDo => '写真を足す';

  @override
  String get homeBirthdayPromptAdd => '登録';

  @override
  String get invitePhotoKeyNote =>
      '送るメッセージには、写真を暗号化する鍵も入っています。ふたり以外には見せないでください。';

  @override
  String get photoKeyTitle => '写真の鍵';

  @override
  String get settingsPhotoKeyHave => 'この端末にあります';

  @override
  String get settingsPhotoKeyMissing => 'この端末にありません';

  @override
  String get photoKeyBody => '写真は、この鍵で暗号化してから保存します。鍵はふたりの端末にだけあり、運営も写真を見られません。';

  @override
  String get photoKeyLoseNote =>
      '機種変更のときは、この鍵か、相手の端末の鍵が要ります。ふたりとも失うと、写真は開けません。';

  @override
  String get photoKeyCopy => '鍵をコピー';

  @override
  String get photoKeyCopied => '写真の鍵をコピーしました';

  @override
  String get photoKeyMissingBody =>
      'この端末には、写真の鍵がありません。相手の端末の「写真の鍵」を見せてもらい、入力してください。入力するまで、相手の写真は開けず、自分の写真も相手に届きません。';

  @override
  String get photoKeyInputLabel => '写真の鍵';

  @override
  String get photoKeySave => '保存';

  @override
  String get photoKeySaved => '写真の鍵を保存しました';

  @override
  String get photoKeyInvalid => '鍵の形が違います。25文字の鍵を入力してください。';

  @override
  String get photoLockedLabel => '写真の鍵がないため、開けません';

  @override
  String get holidayNewYear => '元日';

  @override
  String get holidayComingOfAge => '成人の日';

  @override
  String get holidayFoundation => '建国記念の日';

  @override
  String get holidayEmperorBirthday => '天皇誕生日';

  @override
  String get holidayVernalEquinox => '春分の日';

  @override
  String get holidayShowa => '昭和の日';

  @override
  String get holidayConstitution => '憲法記念日';

  @override
  String get holidayGreenery => 'みどりの日';

  @override
  String get holidayChildren => 'こどもの日';

  @override
  String get holidayMarine => '海の日';

  @override
  String get holidayMountain => '山の日';

  @override
  String get holidayRespectAged => '敬老の日';

  @override
  String get holidayAutumnalEquinox => '秋分の日';

  @override
  String get holidaySports => 'スポーツの日';

  @override
  String get holidayCulture => '文化の日';

  @override
  String get holidayLaborThanksgiving => '勤労感謝の日';

  @override
  String get holidaySubstitute => '振替休日';

  @override
  String get holidayCitizens => '国民の休日';

  @override
  String calendarHolidayLine(String name) {
    return '祝日: $name';
  }

  @override
  String get holidayShortNewYear => '元日';

  @override
  String get holidayShortComingOfAge => '成人の日';

  @override
  String get holidayShortFoundation => '建国記念';

  @override
  String get holidayShortEmperorBirthday => '天皇誕生';

  @override
  String get holidayShortVernalEquinox => '春分の日';

  @override
  String get holidayShortShowa => '昭和の日';

  @override
  String get holidayShortConstitution => '憲法記念';

  @override
  String get holidayShortGreenery => 'みどり';

  @override
  String get holidayShortChildren => 'こども';

  @override
  String get holidayShortMarine => '海の日';

  @override
  String get holidayShortMountain => '山の日';

  @override
  String get holidayShortRespectAged => '敬老の日';

  @override
  String get holidayShortAutumnalEquinox => '秋分の日';

  @override
  String get holidayShortSports => 'スポーツ';

  @override
  String get holidayShortCulture => '文化の日';

  @override
  String get holidayShortLaborThanksgiving => '勤労感謝';

  @override
  String get holidayShortSubstitute => '振替休日';

  @override
  String get holidayShortCitizens => '国民休日';

  @override
  String get daysLeftBefore => 'あと';

  @override
  String get daysLeftAfter => '日';

  @override
  String get memoryTicketLabel => '行ったおでかけ';

  @override
  String get eventsTitle => 'イベント';

  @override
  String eventsHeading(String region) {
    return '$regionのイベント';
  }

  @override
  String get eventsSeeAll => 'すべて見る';

  @override
  String get eventsIntroTitle => '近くのイベントを受け取る';

  @override
  String get eventsIntroBody =>
      '都道府県を選ぶと、展示・観劇・ライブなどの3か月先までのイベントを、毎週入れ替えて出します。気になったものは行きたい場所に入れられます。';

  @override
  String get eventsIntroLater => 'あとで';

  @override
  String get eventsIntroStart => 'はじめる';

  @override
  String get eventsSave => '行きたい';

  @override
  String get eventsSaved => '行きたいに入れました';

  @override
  String get eventsSavedLabel => '入れました';

  @override
  String get eventsSaveFailed => '入れられませんでした。通信できる場所で、もう一度試してください。';

  @override
  String eventsUntil(String date) {
    return '$dateまで';
  }

  @override
  String get eventsThisWeekend => '今週末';

  @override
  String get eventsEmptyMonth => 'この月のイベントは、まだ見つかっていません。一覧は毎週入れ替わります。';

  @override
  String get eventsMonthsLabel => '開催月';

  @override
  String eventsOnly(String date) {
    return '$dateだけ';
  }

  @override
  String get eventsNew => '新着';

  @override
  String get eventsEmpty => 'いまは出せるイベントがありません。一覧は毎週入れ替わります。';

  @override
  String get eventsLoadFailed => 'イベントを読み込めませんでした。通信できる場所で、もう一度試してください。';

  @override
  String get eventsPeriod => '会期';

  @override
  String eventsPeriodRange(String start, String end) {
    return '$start〜$end';
  }

  @override
  String get eventsClosed => '休み';

  @override
  String get eventsHours => '時間';

  @override
  String get eventsPrice => '料金';

  @override
  String get eventsReservation => '予約';

  @override
  String get eventsReservationRequired => '要予約';

  @override
  String get eventsReservationNotRequired => '予約なしで入れます';

  @override
  String get eventsVenue => '会場';

  @override
  String get eventsOpenOfficial => '公式ページを開く';

  @override
  String get eventsRegion => '都道府県';

  @override
  String get eventsRegionNote => 'ふたりで1つです。相手が変えても変わります。';

  @override
  String get eventsRegionMore => 'ほかの都道府県は、イベントが集まりしだい選べるようになります。';

  @override
  String get eventsRegionOff => '受け取らない';

  @override
  String get eventsOff => 'オフ';

  @override
  String get eventsRegionSaved => '設定を保存しました';

  @override
  String get eventsRegionSaveFailed => '保存できませんでした。通信できる場所で、もう一度試してください。';

  @override
  String get eventsRegionsLoadFailed => '都道府県を読み込めませんでした。通信できる場所で、もう一度試してください。';

  @override
  String get eventGenreArt => '展示';

  @override
  String get eventGenreNature => '自然・公園';

  @override
  String get eventGenreShopping => '買い物';

  @override
  String get eventGenreWorkshop => '体験';

  @override
  String get eventGenreMusic => 'ライブ・コンサート';

  @override
  String get eventGenreStage => '観劇';

  @override
  String get eventGenreFestival => '祭り・マルシェ';

  @override
  String get eventGenreSports => 'スポーツ観戦';

  @override
  String get eventGenreCafe => 'カフェ';

  @override
  String get eventGenreFood => 'ご飯';

  @override
  String get placeEventEnded => '会期終了';

  @override
  String get notificationsCategoryWeekendEvents => '今週末のイベント';

  @override
  String get notificationsCategoryWeekendEventsDetail =>
      '木曜の20時に、今週末に開いているイベントの数を知らせます。';

  @override
  String get howToEventsTitle => 'イベント';

  @override
  String get howToEventsBody =>
      '設定の「イベント」で都道府県を選ぶと、ホームにイベントが出ます。一覧は毎週入れ替わり、気になったものは行きたい場所に入れられます。';

  @override
  String planDateRange(String start, String end) {
    return '$start〜$end';
  }

  @override
  String planUntil(String date) {
    return '$dateまで';
  }

  @override
  String get planRangeDone => 'この期間にする';

  @override
  String get planRangeHint => '別の日も押すと、期間にできます';

  @override
  String get makeMemoryNearbyHeading => '写真を撮った近くの場所';

  @override
  String makeMemoryNearbyAdd(String name) {
    return '$nameを行った場所に追加';
  }

  @override
  String makeMemoryNearbyAddNew(String name) {
    return '$nameを行きたい場所に保存して、行った場所に追加';
  }

  @override
  String get planImportOpen => 'ほかのカレンダーから取り込み';

  @override
  String get planImportTitle => '予定の取り込み';

  @override
  String get planImportIntro => '選んだ予定だけを、ふたりの予定に追加します。選ばなかった予定は保存しません。';

  @override
  String get planImportDevice => '端末のカレンダー';

  @override
  String get planImportDeviceHint => 'この端末のカレンダーの予定から選びます。';

  @override
  String get planImportFile => 'カレンダーのファイル (.ics)';

  @override
  String get planImportFileHint =>
      'Google カレンダーやライフベアなどから書き出した .ics のファイルを読みます。';

  @override
  String get planImportShowPast => '過ぎた予定も表示';

  @override
  String get planImportSelectAll => 'すべて選択';

  @override
  String get planImportSelectNone => '選択を解除';

  @override
  String planImportSubmit(int count) {
    return '$count件を追加';
  }

  @override
  String planImportDone(int count) {
    return '予定を$count件追加しました';
  }

  @override
  String get planImportEmpty => '取り込める予定がありません。';

  @override
  String get planImportAdded => '追加済み';

  @override
  String get planImportTooLong => '15日以上の予定は追加できません';

  @override
  String get planImportFileFailed => 'ファイルを読めませんでした。.ics のファイルを選んでください。';

  @override
  String get planImportFileTooLarge => 'ファイルが大きすぎます。10MBまでのファイルを選んでください。';

  @override
  String get planSyncTitle => '予定の同期';

  @override
  String get planSyncOff => 'オフ';

  @override
  String planSyncCount(int count) {
    return '$countつのカレンダー';
  }

  @override
  String get planSyncIntro =>
      '選んだカレンダーの予定を、ふたりの予定に写します。元のカレンダーで追加・変更・削除すると、アプリを開いたときにふたりの予定も変わります。アプリで直しても、元のカレンダーは変わりません。';

  @override
  String get planSyncHeading => '同期するカレンダー';

  @override
  String get planSyncGoogleHint =>
      'Google カレンダーは、端末の設定で Google のアカウントを追加すると選べます。';

  @override
  String get planSyncDenied => 'カレンダーへのアクセスが許可されていません。端末の設定で許可すると、カレンダーを選べます。';

  @override
  String get planSyncDetailNote => '端末のカレンダーと同期しています。元のカレンダーで直すと、この予定も変わります。';

  @override
  String memoryPhotosSelectedCount(int count) {
    return '$count枚を選択';
  }

  @override
  String get memoryPhotosSelectAll => 'すべて選択';

  @override
  String get memoryPhotosDeselectAll => '選択を解除';

  @override
  String get memoryPhotosEndSelectTooltip => '選択をやめる';

  @override
  String get memoryPhotosSave => '端末に保存';

  @override
  String get memoryPhotosShare => '共有';

  @override
  String get memorySharePhotoTooltip => '写真を共有';

  @override
  String memoryPhotosSaving(int done, int count) {
    return '保存中 $done / $count';
  }

  @override
  String memoryPhotosPreparing(int done, int count) {
    return '準備中 $done / $count';
  }

  @override
  String memoryPhotosSavedCount(String date, int count) {
    return '$dateの写真として、$count枚を端末に保存しました';
  }

  @override
  String memoryPhotosSavedPartly(int saved, int failed) {
    return '$saved枚を端末に保存しました。$failed枚は保存できませんでした。';
  }

  @override
  String get memoryPhotosOpenFailed => '写真を開けませんでした。通信できる場所で、もう一度試してください。';

  @override
  String memoryPhotosDeleteTitle(int count) {
    return '$count枚の写真を削除しますか？';
  }

  @override
  String get memoryPhotosDeleteBody => 'ふたりの思い出から消え、元に戻せません。端末に保存した写真は残ります。';

  @override
  String memoryPhotosShareSkipped(int count) {
    return '$count枚は開けなかったため、共有していません。';
  }

  @override
  String get refreshDone => '更新しました';

  @override
  String get refreshOffline => 'インターネットにつながっていません。つながったら、自動で最新になります。';

  @override
  String memoryPhotosFull(int max) {
    return '写真は1つの思い出に$max枚までです。';
  }

  @override
  String memoryPhotosTrimmed(int max, int count) {
    return '写真は1つの思い出に$max枚までです。$count枚を追加しました。';
  }

  @override
  String memoryPhotosSending(int done, int total) {
    return '写真を送っています $done / $total';
  }

  @override
  String memoryPhotosStalled(int count) {
    return 'インターネットにつながっていないため、$count枚の写真をまだ送れていません。つながったら、自動で送ります。';
  }

  @override
  String planAddedBy(String name) {
    return '$nameが追加';
  }

  @override
  String get planDetailMemory => '思い出';

  @override
  String get planDetailMakeMemoryTitle => '思い出にする？';

  @override
  String get planDetailMakeMemoryBody => 'その日の写真を、ふたりの思い出に残せます。';

  @override
  String get planDetailSkipped => '行かなかった予定';

  @override
  String get planDetailAddPlace => '行く場所を追加';

  @override
  String memoryPhotosSaveCount(int count) {
    return '$count枚を端末に保存';
  }

  @override
  String get memoryPhotosSelectHint => '写真を押すと、選んだり外したりできます。';

  @override
  String get memoryPhotosImporting => '写真を準備しています';

  @override
  String memoryPhotosSent(int count) {
    return '$count枚を送りました';
  }

  @override
  String memoryPhotosDeleting(int count) {
    return '$count枚を削除しています';
  }

  @override
  String memoryPhotosDeleted(int count) {
    return '$count枚を削除しました';
  }

  @override
  String memoryPhotosDeleteStalled(int count) {
    return '$count枚を削除しました。インターネットにつながったら、相手の端末からも消えます。';
  }

  @override
  String memoryPhotoUnsent(String label) {
    return '$label、送っています';
  }

  @override
  String memoryPhotosAdded(String title, int count) {
    return '「$title」に$count枚を追加しました';
  }

  @override
  String get memoryPhotosAddedView => '見る';

  @override
  String get recordTitle => 'おでかけの記録';

  @override
  String get recordAllYears => 'これまで';

  @override
  String recordYear(int year) {
    return '$year年';
  }

  @override
  String get recordOutingsLabel => 'おでかけ';

  @override
  String get recordDaysLabel => '日数';

  @override
  String get recordPhotosLabel => '写真';

  @override
  String recordStatSemantics(String label, int count) {
    return '$label $count';
  }

  @override
  String get recordHowCounted => '思い出と、日付が過ぎた予定を数えます。「行かなかった」にした予定は数えません。';

  @override
  String get recordPrefecturesTitle => '行った都道府県';

  @override
  String recordPrefecturesSemantics(int count) {
    return '47都道府県のうち$countに行きました';
  }

  @override
  String get recordLegendVisited => '行った';

  @override
  String recordLegendNew(int year) {
    return '$year年にはじめて';
  }

  @override
  String get recordCitiesTitle => '行った市区町村';

  @override
  String recordCityCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countか所',
    );
    return '$_temp0';
  }

  @override
  String get recordNewBadge => 'はじめて';

  @override
  String get recordAreasEmpty =>
      '地域の分かる場所に行ったおでかけがまだありません。行きたい場所の位置を地図で決めると、都道府県と市区町村が入ります。';

  @override
  String get recordMonthsTitle => '月ごとのおでかけ';

  @override
  String recordMonthSemantics(int month, int count) {
    return '$month月 $count回';
  }

  @override
  String get recordTagsTitle => '行った場所の種類';

  @override
  String recordTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count回',
    );
    return '$_temp0';
  }

  @override
  String get recordFirstOuting => '最初のおでかけ';

  @override
  String get recordLastOuting => '最後のおでかけ';

  @override
  String get recordMostPhotos => '写真がいちばん多い思い出';

  @override
  String get recordEmpty => 'まだおでかけの記録はありません。';

  @override
  String get recordEmptyHint => '予定の日付が過ぎるか、思い出を残すと、ここで数えます。';

  @override
  String recordEntrySummary(int prefectures, int cities) {
    return '都道府県$prefectures・市区町村$cities';
  }

  @override
  String recordYearTitle(int year) {
    return '$year年の記録';
  }

  @override
  String recordYearSummary(int outings, int prefectures) {
    return 'おでかけ$outings回・都道府県$prefectures';
  }

  @override
  String recordOutingTotal(int count) {
    return 'おでかけ$count回';
  }

  @override
  String recordDayTotal(int count) {
    return '$count日間';
  }

  @override
  String recordPhotoTotal(int count) {
    return '写真$count枚';
  }

  @override
  String recordMonthLabel(int month) {
    return '$month月';
  }
}

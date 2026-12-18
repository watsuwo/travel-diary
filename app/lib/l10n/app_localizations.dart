// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ja'),
    Locale('en'),
  ];

  /// 一覧の絞り込みシートを開くボタン
  ///
  /// In ja, this message translates to:
  /// **'絞り込み'**
  String get browseCommonFilter;

  /// 絞り込みを適用した結果の件数
  ///
  /// In ja, this message translates to:
  /// **'{count}件'**
  String browseCommonResultCount(int count);

  /// 条件に合うものがすべて位置未設定のとき
  ///
  /// In ja, this message translates to:
  /// **'地図上の位置が未設定の場所が{count}件あります。'**
  String browsePlaceMapMissing(int count);

  /// 地図に表示できない場所を一覧で見る
  ///
  /// In ja, this message translates to:
  /// **'一覧で見る'**
  String get browseCommonList;

  /// アプリの名前。ペアリング・ホーム・ロック画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'お出かけ手帳'**
  String get appTitle;

  /// ペアリング画面の、アプリ名の下のひとこと (読点のあとで改行する)
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所を持ち寄って、\n次の休みの計画を。'**
  String get appTagline;

  /// 起動時にデータを読み込めなかったときの文 (例外の中身は、この下に小さく別に出す)
  ///
  /// In ja, this message translates to:
  /// **'データを読み込めませんでした。通信できる場所で、もう一度読み込んでください。'**
  String get loadError;

  /// データを読み込めなかったときの、読み込み直すボタン
  ///
  /// In ja, this message translates to:
  /// **'もう一度読み込む'**
  String get loadRetry;

  /// ダイアログなどの取り消しボタン
  ///
  /// In ja, this message translates to:
  /// **'やめる'**
  String get commonCancel;

  /// 削除アイコンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'削除'**
  String get commonDeleteTooltip;

  /// 削除の確認ダイアログで、削除を確定するボタン
  ///
  /// In ja, this message translates to:
  /// **'削除'**
  String get commonConfirmDelete;

  /// 入力ダイアログの既定の確定ボタン
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get commonSave;

  /// 編集アイコンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'編集'**
  String get commonEditTooltip;

  /// 一覧の副題で項目をつなぐ区切り (タグ・メモ・日付など)
  ///
  /// In ja, this message translates to:
  /// **'・'**
  String get listSeparator;

  /// 日付と、今日からの近さを並べたもの。例: 5月4日(土)・あと3日
  ///
  /// In ja, this message translates to:
  /// **'{date}・{relative}'**
  String dateWithRelative(String date, String relative);

  /// 日付が今日のとき
  ///
  /// In ja, this message translates to:
  /// **'今日'**
  String get relativeToday;

  /// 日付が明日のとき
  ///
  /// In ja, this message translates to:
  /// **'明日'**
  String get relativeTomorrow;

  /// 日付まであと何日か (2 日以上)
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{あと{count}日}}'**
  String relativeInDays(int count);

  /// 日付が何日前か
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}日前}}'**
  String relativeDaysAgo(int count);

  /// 付き合って何か月かの記念日
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}か月記念日}}'**
  String anniversaryMonthly(int count);

  /// 付き合って何年かの記念日
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}周年}}'**
  String anniversaryYearly(int count);

  /// 付き合って 100 日ごとの記念日 (100日目・200日目…)
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}日目}}'**
  String anniversaryHundredDays(int count);

  /// 行きたい場所のタグ: ご飯
  ///
  /// In ja, this message translates to:
  /// **'ご飯'**
  String get placeTagFood;

  /// 行きたい場所のタグ: お店
  ///
  /// In ja, this message translates to:
  /// **'お店'**
  String get placeTagShop;

  /// 行きたい場所のタグ: 観光
  ///
  /// In ja, this message translates to:
  /// **'観光'**
  String get placeTagSightseeing;

  /// 行きたい場所のタグ: 自然
  ///
  /// In ja, this message translates to:
  /// **'自然'**
  String get placeTagNature;

  /// 行きたい場所のタグ: 旅行
  ///
  /// In ja, this message translates to:
  /// **'旅行'**
  String get placeTagTrip;

  /// 下部タブ: ホーム
  ///
  /// In ja, this message translates to:
  /// **'ホーム'**
  String get tabHome;

  /// 下部タブ: カレンダー
  ///
  /// In ja, this message translates to:
  /// **'カレンダー'**
  String get tabCalendar;

  /// 下部タブ: 行きたい場所の一覧
  ///
  /// In ja, this message translates to:
  /// **'行きたい'**
  String get tabPlaces;

  /// 下部タブ: 思い出
  ///
  /// In ja, this message translates to:
  /// **'思い出'**
  String get tabMemories;

  /// カレンダーの追加ボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'予定を追加'**
  String get addPlanTooltip;

  /// 行きたい場所のタブの、場所を保存するボタン
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get savePlaceButton;

  /// 思い出のタブの追加ボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'思い出を追加'**
  String get addMemoryTooltip;

  /// ホームの、次の予定の見出し
  ///
  /// In ja, this message translates to:
  /// **'次のおでかけ'**
  String get homeNextPlanHeading;

  /// 終わった予定を思い出にするよう促すカード
  ///
  /// In ja, this message translates to:
  /// **'「{title}」を思い出にする？'**
  String homeMakeMemoryPrompt(String title);

  /// 何年か前の同じ日の思い出
  ///
  /// In ja, this message translates to:
  /// **'{years, plural, other{{years}年前の今日}}'**
  String homeOnThisDay(int years);

  /// 相手が未参加のときの招待カードの見出し
  ///
  /// In ja, this message translates to:
  /// **'相手の招待'**
  String get inviteTitle;

  /// 招待のメッセージを LINE で送るボタン
  ///
  /// In ja, this message translates to:
  /// **'LINEで送る'**
  String get inviteSendLine;

  /// 招待のメッセージをコピーするボタン
  ///
  /// In ja, this message translates to:
  /// **'コピー'**
  String get inviteCopy;

  /// 招待のメッセージをコピーしたときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'招待のメッセージをコピーしました'**
  String get inviteCopied;

  /// サーバーにつないでいない版での注意
  ///
  /// In ja, this message translates to:
  /// **'この版では、相手はまだ参加できません。'**
  String get inviteServerNote;

  /// 招待コードの有効期限 (発行から24時間)
  ///
  /// In ja, this message translates to:
  /// **'発行から24時間使えます'**
  String get inviteLifetime;

  /// 招待コードの有効期限が切れたときの案内
  ///
  /// In ja, this message translates to:
  /// **'招待コードの有効期限が切れました。新しいコードを発行してください。'**
  String get inviteExpired;

  /// 招待コードを新しくするボタン
  ///
  /// In ja, this message translates to:
  /// **'コードを再発行'**
  String get inviteReissue;

  /// 招待コードを新しくしたときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'新しい招待コードを発行しました'**
  String get inviteReissued;

  /// LINE などで相手に送る招待のメッセージ
  ///
  /// In ja, this message translates to:
  /// **'「お出かけ手帳」で、行きたい場所をいっしょに貯めて。招待コード (写真の鍵つき): {code}'**
  String inviteMessage(String code);

  /// 前の月へ戻るボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'前の月'**
  String get calendarPrevMonth;

  /// 次の月へ進むボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'次の月'**
  String get calendarNextMonth;

  /// 予定を足すダイアログの入力欄
  ///
  /// In ja, this message translates to:
  /// **'予定の名前'**
  String get calendarAddPlanLabel;

  /// 予定を足すダイアログの確定ボタン
  ///
  /// In ja, this message translates to:
  /// **'追加'**
  String get calendarAddPlanSubmit;

  /// 選んだ日に予定がないとき
  ///
  /// In ja, this message translates to:
  /// **'予定はありません。'**
  String get calendarNoPlans;

  /// カレンダーの点の凡例と読み上げ: ふたりの予定がある日
  ///
  /// In ja, this message translates to:
  /// **'ふたりの予定'**
  String get calendarLegendPlan;

  /// カレンダーの点の凡例と読み上げ: 付き合った日の記念日・誕生日などがある日
  ///
  /// In ja, this message translates to:
  /// **'記念日'**
  String get calendarLegendSpecial;

  /// 07 カレンダーの一覧: 誕生日の行の名前の下に出す種類 (記念日の行は「記念日」)
  ///
  /// In ja, this message translates to:
  /// **'誕生日'**
  String get calendarBirthday;

  /// 07 カレンダーの一覧: 予定から作った思い出の写真 (押すと思い出の詳細) の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'思い出を見る'**
  String get calendarOpenMemoryTooltip;

  /// カレンダーの点の凡例と読み上げ: どちらかの端末カレンダーに予定がある日 (中身は出さない)
  ///
  /// In ja, this message translates to:
  /// **'予定あり'**
  String get calendarLegendBusy;

  /// カレンダーの日付の読み上げで、今日であることを伝える
  ///
  /// In ja, this message translates to:
  /// **'今日'**
  String get calendarToday;

  /// 終わった予定を思い出にするボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'思い出にする'**
  String get calendarMakeMemoryTooltip;

  /// 予定を削除する確認の見出し (問い)
  ///
  /// In ja, this message translates to:
  /// **'「{title}」の予定を削除しますか？'**
  String calendarDeletePlanTitle(String title);

  /// 予定を削除する確認の説明
  ///
  /// In ja, this message translates to:
  /// **'相手のカレンダーからも消え、元に戻せません。'**
  String get calendarDeletePlanConfirm;

  /// 思い出を作る画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出にする'**
  String get makeMemoryTitle;

  /// 思い出のタイトルの入力欄
  ///
  /// In ja, this message translates to:
  /// **'タイトル'**
  String get makeMemoryTitleLabel;

  /// 思い出にする画面の、選んだ写真の見出し
  ///
  /// In ja, this message translates to:
  /// **'残す写真'**
  String get makeMemoryPhotosHeading;

  /// 選んだ写真を外すボタンのツールチップ
  ///
  /// In ja, this message translates to:
  /// **'外す'**
  String get makeMemoryRemovePhoto;

  /// 写真の選び方の説明
  ///
  /// In ja, this message translates to:
  /// **'選んだ写真だけを残します。'**
  String get makeMemoryPhotosHint;

  /// 思い出を保存するボタン
  ///
  /// In ja, this message translates to:
  /// **'思い出に残す'**
  String get makeMemorySave;

  /// 行きたい: 場所が 1 つもないときの見出し
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所はまだありません。'**
  String get placesEmptyTitle;

  /// 行きたい: 場所が 1 つもないときの説明 (保存のしかたの案内)
  ///
  /// In ja, this message translates to:
  /// **'Instagram や Google マップで見つけた場所を共有すると、ここに入ります。'**
  String get placesEmptyBody;

  /// 行きたい: 場所が 1 つもないときの、保存シートを開くボタン
  ///
  /// In ja, this message translates to:
  /// **'場所を保存'**
  String get placesEmptySave;

  /// 場所を保存するシートの見出し (新しく保存)
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所の保存'**
  String get savePlaceNewTitle;

  /// 場所を保存するシートの見出し (編集)
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所の編集'**
  String get savePlaceEditTitle;

  /// 場所の名前の入力欄
  ///
  /// In ja, this message translates to:
  /// **'名前(お店・場所)'**
  String get savePlaceNameLabel;

  /// 保存シートの、タグを選ぶところの見出し
  ///
  /// In ja, this message translates to:
  /// **'タグ'**
  String get savePlaceTagLabel;

  /// 場所の URL の入力欄
  ///
  /// In ja, this message translates to:
  /// **'URL'**
  String get savePlaceUrlLabel;

  /// 場所の URL の入力欄に、打つ前に薄く出す例
  ///
  /// In ja, this message translates to:
  /// **'Instagram・Google マップなどのリンク'**
  String get savePlaceUrlHint;

  /// URL から場所の名前を読み取っている間の、URL の欄の下の文
  ///
  /// In ja, this message translates to:
  /// **'URL から名前を読み取っています…'**
  String get savePlaceReadingUrl;

  /// URL から場所の名前を読み取れなかったときの、URL の欄の下の文
  ///
  /// In ja, this message translates to:
  /// **'名前を読み取れませんでした。手で入力してください。'**
  String get savePlaceReadUrlFailed;

  /// 保存シート: 地図の位置の欄 (押すと地図で決める)
  ///
  /// In ja, this message translates to:
  /// **'地図の位置'**
  String get savePlaceLocationLabel;

  /// 保存シート: 地図の位置がまだないとき
  ///
  /// In ja, this message translates to:
  /// **'地図で選ぶ'**
  String get savePlaceLocationUnset;

  /// 保存シート: 地図の位置があるとき (URL から読み取った・地図で決めた)
  ///
  /// In ja, this message translates to:
  /// **'地図で位置を確認'**
  String get savePlaceLocationSet;

  /// 保存シート: 名前を入れる前に地図を開いたときの、案内の場所の名前
  ///
  /// In ja, this message translates to:
  /// **'この場所'**
  String get savePlaceLocationThisPlace;

  /// 開いている場所が削除されたとき
  ///
  /// In ja, this message translates to:
  /// **'この場所は削除されました'**
  String get placeDeleted;

  /// 名前が分からない相手の呼び方
  ///
  /// In ja, this message translates to:
  /// **'相手'**
  String get placePartnerFallback;

  /// 場所を削除する確認の見出し (問い)
  ///
  /// In ja, this message translates to:
  /// **'「{name}」を行きたい場所から削除しますか？'**
  String placeDeleteTitle(String name);

  /// 場所を削除する確認の説明
  ///
  /// In ja, this message translates to:
  /// **'相手の一覧からも消え、元に戻せません。'**
  String get placeDeleteConfirm;

  /// 予定に入れている場所を削除する確認の説明 (予定が 1 つ)。date は予定の日
  ///
  /// In ja, this message translates to:
  /// **'相手の一覧からも消え、元に戻せません。{date}の予定は残ります。'**
  String placeDeleteConfirmPlan(String date);

  /// 予定に入れている場所を削除する確認の説明 (予定が 2 つ以上)
  ///
  /// In ja, this message translates to:
  /// **'相手の一覧からも消え、元に戻せません。この場所を入れた予定{count}件は残ります。'**
  String placeDeleteConfirmPlans(int count);

  /// 場所の詳細の住所の見出し
  ///
  /// In ja, this message translates to:
  /// **'場所'**
  String get placeAddressHeading;

  /// 地図アプリで開くボタン
  ///
  /// In ja, this message translates to:
  /// **'地図で見る'**
  String get placeOpenMap;

  /// 今いる場所からの道順を地図アプリで開くボタン
  ///
  /// In ja, this message translates to:
  /// **'経路'**
  String get placeRoute;

  /// 予定の詳細の、行く場所の節の見出し
  ///
  /// In ja, this message translates to:
  /// **'行く場所'**
  String get planDetailPlaces;

  /// 開いている予定が削除されたとき
  ///
  /// In ja, this message translates to:
  /// **'この予定は削除されました'**
  String get planDeleted;

  /// 保存した URL を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'保存元を開く'**
  String get placeOpenSource;

  /// 場所を予定にするボタン
  ///
  /// In ja, this message translates to:
  /// **'この日行く'**
  String get placeSchedule;

  /// 日付を選ぶ画面の見出し (行きたい場所の名前は、画面のいちばん上に出す)
  ///
  /// In ja, this message translates to:
  /// **'いつ行く？'**
  String get datePickTitle;

  /// 予定のない週末の候補の見出し
  ///
  /// In ja, this message translates to:
  /// **'予定の入っていない日'**
  String get datePickFreeDays;

  /// カレンダーから日付を選ぶボタン
  ///
  /// In ja, this message translates to:
  /// **'ほかの日を選ぶ'**
  String get datePickOther;

  /// 予定に入れたときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'{date}に「{name}」を予定に入れました'**
  String datePickScheduled(String date, String name);

  /// 思い出がまだないとき、追加できる人に表示する説明 (下の「思い出を追加」ボタンの前置き)
  ///
  /// In ja, this message translates to:
  /// **'おでかけを、写真といっしょに残せます。'**
  String get memoriesFirstHint;

  /// 思い出がまだないとき
  ///
  /// In ja, this message translates to:
  /// **'まだ思い出はありません。'**
  String get memoriesEmpty;

  /// 思い出の写真の枚数
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{写真{count}枚}}'**
  String memoriesPhotoCount(int count);

  /// 思い出の一覧: 写真をその場で足すボタン
  ///
  /// In ja, this message translates to:
  /// **'写真を足す'**
  String get memoriesAddPhotoTooltip;

  /// 開いている思い出が削除されたとき
  ///
  /// In ja, this message translates to:
  /// **'この思い出は削除されました'**
  String get memoryDeleted;

  /// 思い出を削除する確認の見出し (問い)
  ///
  /// In ja, this message translates to:
  /// **'「{title}」の思い出と写真を削除しますか？'**
  String memoryDeleteTitle(String title);

  /// 思い出を削除する確認の説明
  ///
  /// In ja, this message translates to:
  /// **'相手の思い出からも消え、元に戻せません。'**
  String get memoryDeleteConfirm;

  /// 思い出の写真を大きく見る画面で、いま見ている 1 枚を削除する確認の見出し (説明は memoryDeleteConfirm)
  ///
  /// In ja, this message translates to:
  /// **'この写真を削除しますか？'**
  String get memoryPhotoDeleteTitle;

  /// 写真を端末の写真ライブラリに保存するボタンのツールチップ (写真を大きく見る画面)
  ///
  /// In ja, this message translates to:
  /// **'端末に保存'**
  String get memorySavePhotoTooltip;

  /// 1 枚を端末の写真に保存した知らせ。{date} は思い出の日付 (「12月6日(土)」)。写真のアプリでは、この日の写真として並ぶ
  ///
  /// In ja, this message translates to:
  /// **'{date}の写真として、端末に保存しました'**
  String memoryPhotoSaved(String date);

  /// 写真の保存が許可されていないときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真を保存できませんでした。端末の設定で、写真への追加を許可してください。'**
  String get memoryPhotoSaveDenied;

  /// 写真の保存に失敗したときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真を保存できませんでした。もう一度試してください。'**
  String get memoryPhotoSaveFailed;

  /// 写真の何枚目か (思い出の詳細の写真の右上)
  ///
  /// In ja, this message translates to:
  /// **'{index} / {count}'**
  String memoryPhotoCounter(int index, int count);

  /// 写真の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'写真({count}枚中{index}枚目)'**
  String memoryPhotoLabel(int index, int count);

  /// 思い出の詳細の、場所の見出し
  ///
  /// In ja, this message translates to:
  /// **'行った場所'**
  String get memoryPlaceHeading;

  /// ペアリング画面の呼び名の入力欄
  ///
  /// In ja, this message translates to:
  /// **'あなたの呼び名'**
  String get pairingNameLabel;

  /// ペアリング画面の誕生日の見出し・日付選択の見出し
  ///
  /// In ja, this message translates to:
  /// **'あなたの誕生日'**
  String get pairingBirthdayLabel;

  /// 誕生日を選ぶボタン (未選択)
  ///
  /// In ja, this message translates to:
  /// **'誕生日を選ぶ'**
  String get pairingPickBirthday;

  /// 付き合った日を選ぶボタン (選択済み)
  ///
  /// In ja, this message translates to:
  /// **'付き合った日: {date}'**
  String pairingStartedOn(String date);

  /// ペアを作って始めるボタン
  ///
  /// In ja, this message translates to:
  /// **'はじめる'**
  String get pairingStart;

  /// はじめるボタンの下の説明
  ///
  /// In ja, this message translates to:
  /// **'はじめたら、招待コードを相手に送ります。'**
  String get pairingStartHint;

  /// 招待コードで参加する説明
  ///
  /// In ja, this message translates to:
  /// **'相手から届いた招待コードを、写真の鍵つきのまま貼り付けて、相手の手帳に参加します。'**
  String get pairingJoinHint;

  /// 招待コードの入力欄
  ///
  /// In ja, this message translates to:
  /// **'招待コード'**
  String get pairingCodeLabel;

  /// 招待コードで参加するダイアログの確定ボタン
  ///
  /// In ja, this message translates to:
  /// **'参加'**
  String get pairingJoinSubmit;

  /// 参加できなかった理由: サーバーにつないでいない版
  ///
  /// In ja, this message translates to:
  /// **'この版では、招待コードで参加できません。'**
  String get pairJoinServerRequired;

  /// 参加できなかった理由: コードが見つからない
  ///
  /// In ja, this message translates to:
  /// **'招待コードが見つかりません。もう一度確かめてください。'**
  String get pairJoinNotFound;

  /// 参加できなかった理由: コードの有効期限 (発行から24時間) が切れている
  ///
  /// In ja, this message translates to:
  /// **'この招待コードは有効期限が切れています。相手に新しいコードを発行してもらってください。'**
  String get pairJoinExpired;

  /// 参加できなかった理由: ペアがもう 2 人そろっている
  ///
  /// In ja, this message translates to:
  /// **'このペアには、すでに2人が参加しています。'**
  String get pairJoinPairFull;

  /// 参加できなかった理由: 自分がもうペアに入っている
  ///
  /// In ja, this message translates to:
  /// **'すでにペアに参加しています。'**
  String get pairJoinAlreadyPaired;

  /// 参加できなかった理由: 通信できない・サーバーの不具合
  ///
  /// In ja, this message translates to:
  /// **'参加できませんでした。通信できる場所で、もう一度試してください。'**
  String get pairJoinUnavailable;

  /// 設定画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'設定'**
  String get settingsTitle;

  /// 設定の、呼び名・付き合った日・記念日・招待コード・相手のまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'ふたり'**
  String get settingsGroupPair;

  /// 設定の、通知・カレンダー・アプリロックなどのまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'アカウントとヘルプ'**
  String get settingsGroupApp;

  /// 設定: 自分の呼び名
  ///
  /// In ja, this message translates to:
  /// **'あなたの呼び名'**
  String get settingsMyName;

  /// 設定: 自分の誕生日 (押すと日付を選ぶ)。相手の分は specialDayBirthdayLabel で出す
  ///
  /// In ja, this message translates to:
  /// **'あなたの誕生日'**
  String get settingsMyBirthday;

  /// 設定: 誕生日をまだ登録していないときの表示
  ///
  /// In ja, this message translates to:
  /// **'未設定'**
  String get settingsBirthdayUnset;

  /// 設定: 付き合った日をまだ入れていないときの表示
  ///
  /// In ja, this message translates to:
  /// **'未設定'**
  String get settingsStartedOnUnset;

  /// 設定: 付き合った日
  ///
  /// In ja, this message translates to:
  /// **'付き合った日'**
  String get settingsStartedOn;

  /// 設定: ペアを解除したあと
  ///
  /// In ja, this message translates to:
  /// **'ペアは解除済みです'**
  String get settingsUnpaired;

  /// 設定: ペアを解除した日
  ///
  /// In ja, this message translates to:
  /// **'{date}に解除しました'**
  String settingsUnpairedOn(String date);

  /// 設定: ペアを解除する画面へ
  ///
  /// In ja, this message translates to:
  /// **'ペアの解除'**
  String get settingsUnpair;

  /// 設定: アプリロックのスイッチ
  ///
  /// In ja, this message translates to:
  /// **'アプリロック'**
  String get appLockTitle;

  /// 設定: アプリロックの説明
  ///
  /// In ja, this message translates to:
  /// **'開くときに Face ID・指紋などで本人確認をします。この端末だけの設定です。'**
  String get appLockSubtitle;

  /// アプリロックをオンにしたときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'アプリロックをオンにしました'**
  String get appLockEnabled;

  /// オンにする前の本人確認に失敗したときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'本人確認ができなかったので、オフのままにしました'**
  String get appLockEnableFailed;

  /// 端末に画面ロックがないときのダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'アプリロックを使えません'**
  String get appLockUnavailableTitle;

  /// 端末に画面ロックがないときのダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'この端末には Face ID・指紋・パスコードなどの画面ロックが設定されていません。端末の設定で画面ロックを設定してから、もう一度オンにしてください。'**
  String get appLockUnavailableBody;

  /// アプリロックをオンにするときに、OS の本人確認の画面に出す理由
  ///
  /// In ja, this message translates to:
  /// **'アプリロックをオンにするために、本人確認をします'**
  String get appLockEnableReason;

  /// ロックを解除するときに、OS の本人確認の画面に出す理由
  ///
  /// In ja, this message translates to:
  /// **'「お出かけ手帳」のロックを解除します'**
  String get appLockUnlockReason;

  /// ロック画面の説明
  ///
  /// In ja, this message translates to:
  /// **'ロック中'**
  String get lockScreenLocked;

  /// ロック画面の解除ボタン
  ///
  /// In ja, this message translates to:
  /// **'ロックを解除'**
  String get lockScreenUnlock;

  /// ロックの解除に失敗したとき
  ///
  /// In ja, this message translates to:
  /// **'解除できませんでした。もう一度試してください。'**
  String get lockScreenFailed;

  /// 端末の画面ロックが外されていて、アプリロックをオフにしたときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'端末に画面ロックがないため、アプリロックをオフにしました'**
  String get lockScreenTurnedOff;

  /// ペアを解除する画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'ペアの解除'**
  String get unpairTitle;

  /// ペアを解除する画面の説明の見出し
  ///
  /// In ja, this message translates to:
  /// **'解除すると、次のようになります。'**
  String get unpairIntro;

  /// 解除すると起きること: 共有が止まる
  ///
  /// In ja, this message translates to:
  /// **'共有が止まります'**
  String get unpairConsequenceSharing;

  /// 下の説明 (上の題 unpairConsequenceSharing を補う)
  ///
  /// In ja, this message translates to:
  /// **'「1年前の今日」や「思い出にする？」も出なくなります。'**
  String get unpairConsequenceSharingDetail;

  /// 解除すると起きること: 相手の承認は要らない
  ///
  /// In ja, this message translates to:
  /// **'元に戻せません'**
  String get unpairConsequenceNoApproval;

  /// 下の説明 (上の題 unpairConsequenceNoApproval を補う)
  ///
  /// In ja, this message translates to:
  /// **'このペアには、あとから戻れません。相手の承認はいりません。'**
  String get unpairConsequenceNoApprovalDetail;

  /// 解除すると起きること: 何日後にすべて削除する
  ///
  /// In ja, this message translates to:
  /// **'{days, plural, other{{days}日後にすべて削除します}}'**
  String unpairConsequenceDeletion(int days);

  /// 下の説明 (上の題 unpairConsequenceDeletion を補う)
  ///
  /// In ja, this message translates to:
  /// **'ふたりの行きたい場所・予定・思い出・写真を削除します。'**
  String get unpairConsequenceDeletionDetail;

  /// 解除すると起きること: 自分の投稿を書き出せる
  ///
  /// In ja, this message translates to:
  /// **'それまでは書き出せます'**
  String get unpairConsequenceExport;

  /// 下の説明 (上の題 unpairConsequenceExport を補う)
  ///
  /// In ja, this message translates to:
  /// **'自分が作った行きたい場所・予定・思い出と写真です。相手が作ったものは書き出せません。'**
  String get unpairConsequenceExportDetail;

  /// ペアの解除の確認ダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'ペアを解除しますか？'**
  String get unpairConfirmTitle;

  /// ペアの解除の確認ダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'解除すると元に戻せません。'**
  String get unpairConfirmBody;

  /// ペアの解除の確認ダイアログの確定ボタン
  ///
  /// In ja, this message translates to:
  /// **'解除'**
  String get unpairConfirmSubmit;

  /// ペアを解除する画面の解除ボタン
  ///
  /// In ja, this message translates to:
  /// **'ペアを解除'**
  String get unpairSubmit;

  /// 解除したあとのホームの見出し
  ///
  /// In ja, this message translates to:
  /// **'ペアを解除しました'**
  String get unpairedTitle;

  /// 解除したあと、削除まであと何日か
  ///
  /// In ja, this message translates to:
  /// **'{days, plural, other{あと{days}日}}'**
  String unpairedDaysLeft(int days);

  /// 解除したあと、削除の日を過ぎたとき
  ///
  /// In ja, this message translates to:
  /// **'まもなく削除します'**
  String get unpairedDeletingSoon;

  /// 解除したあとの説明。date は削除する日
  ///
  /// In ja, this message translates to:
  /// **'{date}に、ふたりの行きたい場所・予定・思い出・写真を削除します。それまでは、自分が作ったものを書き出せます。'**
  String unpairedBody(String date);

  /// 自分の投稿を書き出すボタン
  ///
  /// In ja, this message translates to:
  /// **'自分の投稿を書き出す'**
  String get unpairedExport;

  /// はじめからやり直すボタン
  ///
  /// In ja, this message translates to:
  /// **'はじめからやり直す'**
  String get unpairedStartOver;

  /// はじめからやり直す確認
  ///
  /// In ja, this message translates to:
  /// **'この端末の行きたい場所・予定・思い出・写真をすべて削除して、はじめからやり直します。書き出していない投稿は戻せません。'**
  String get unpairedStartOverConfirm;

  /// 書き出しで写真を取ってこられなかったときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{写真{count}枚を読み込めませんでした。通信できる場所で、もう一度書き出してください。}}'**
  String exportMissingPhotos(int count);

  /// 予定・思い出・行きたい場所の保存に失敗したときの知らせ (画面の下に一瞬出るもの)。画面は閉じず、もう一度押せる
  ///
  /// In ja, this message translates to:
  /// **'保存できませんでした。もう一度試してください。'**
  String get saveFailed;

  /// 書き出しに失敗したときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'書き出せませんでした。もう一度試してください。'**
  String get exportFailed;

  /// 行きたい場所を地図で見るボタン
  ///
  /// In ja, this message translates to:
  /// **'地図で見る'**
  String get placesShowMap;

  /// 行きたい場所をリストで見るボタン
  ///
  /// In ja, this message translates to:
  /// **'リストで見る'**
  String get placesShowList;

  /// 行きたい場所の地図で、位置がわからず地図に出ていない場所の数
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}件はまだ地図に置かれていません。場所の画面の「地図で位置を決める」から置けます。}}'**
  String placesMapUnplaced(int count);

  /// 場所の位置がまだないときの、位置を決めるボタン
  ///
  /// In ja, this message translates to:
  /// **'地図で位置を決める'**
  String get placeSetLocation;

  /// 場所の位置を直すボタン
  ///
  /// In ja, this message translates to:
  /// **'位置を変更'**
  String get placeChangeLocation;

  /// 場所の位置を決める画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'地図で位置を決める'**
  String get mapPickTitle;

  /// 場所の位置を決める画面の説明
  ///
  /// In ja, this message translates to:
  /// **'「{name}」の位置を地図で押してください。'**
  String mapPickHint(String name);

  /// 場所の位置を決める画面の保存ボタン
  ///
  /// In ja, this message translates to:
  /// **'この位置にする'**
  String get mapPickSave;

  /// 場所の位置を消すボタン
  ///
  /// In ja, this message translates to:
  /// **'位置を外す'**
  String get mapPickClear;

  /// 設定: 端末カレンダーの読み取りのスイッチ
  ///
  /// In ja, this message translates to:
  /// **'端末のカレンダーを使う'**
  String get calendarSyncTitle;

  /// 設定: 端末カレンダーの読み取りの説明
  ///
  /// In ja, this message translates to:
  /// **'予定のある日だけを相手と共有し、空き日の提案に使います。名前や時間は送りません。'**
  String get calendarSyncSubtitle;

  /// カレンダーの許可がないときの知らせ (画面の下に一瞬出るもの)
  ///
  /// In ja, this message translates to:
  /// **'カレンダーへのアクセスが許可されていません'**
  String get calendarSyncDenied;

  /// 端末の設定を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'設定を開く'**
  String get calendarSyncOpenSettings;

  /// 読むカレンダーを選ぶ画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'読むカレンダー'**
  String get calendarPickTitle;

  /// 読むカレンダーを選ぶ画面の説明
  ///
  /// In ja, this message translates to:
  /// **'チェックしたカレンダーに予定がある日を「予定あり」にします。'**
  String get calendarPickHint;

  /// カレンダーの一覧を読めなかったとき
  ///
  /// In ja, this message translates to:
  /// **'カレンダーを読めませんでした。時間をおいて、もう一度開いてください。'**
  String get calendarPickFailed;

  /// 日付を選ぶ画面: 端末カレンダーの予定ありの日を除いていることの説明
  ///
  /// In ja, this message translates to:
  /// **'ふたりの端末のカレンダーで予定がある日は除いています。'**
  String get datePickUsesCalendars;

  /// 設定: アカウントの画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'アカウント'**
  String get accountTitle;

  /// 設定: アカウントの項目
  ///
  /// In ja, this message translates to:
  /// **'アカウント'**
  String get accountSettingsTile;

  /// アカウントの画面: ログインしているアカウントの説明
  ///
  /// In ja, this message translates to:
  /// **'このアカウントでログインしています。アプリを入れ直したり機種を変えたりしたときは、同じアカウントでログインするとデータに戻れます。'**
  String get accountSignedInBody;

  /// 00 ログインの画面: なぜログインするかの説明
  ///
  /// In ja, this message translates to:
  /// **'ふたりの手帳は、アカウントに保存します。機種を変えても、同じアカウントでログインすれば戻れます。'**
  String get signInBody;

  /// Apple のログインのボタン
  ///
  /// In ja, this message translates to:
  /// **'Apple で続ける'**
  String get accountContinueWithApple;

  /// Google のログインのボタン
  ///
  /// In ja, this message translates to:
  /// **'Google で続ける'**
  String get accountContinueWithGoogle;

  /// 同じメールアドレスで、もう一方のログイン (Apple か Google) を前に使っているとき
  ///
  /// In ja, this message translates to:
  /// **'このメールアドレスは、もう一方のログインで使われています。前にログインしたときと同じほう(Apple か Google)で、もう一度試してください。'**
  String get accountOtherProvider;

  /// ログインに失敗したとき
  ///
  /// In ja, this message translates to:
  /// **'ログインできませんでした。通信の状態を確かめて、もう一度試してください。'**
  String get accountSignInFailed;

  /// 誕生日の表示名。name は祝う人の名前
  ///
  /// In ja, this message translates to:
  /// **'{name}の誕生日'**
  String specialDayBirthdayLabel(String name);

  /// 年齢つきの誕生日の表示名
  ///
  /// In ja, this message translates to:
  /// **'{name}の{age}歳の誕生日'**
  String specialDayBirthdayAgeLabel(String name, int age);

  /// 何周年かつきの記念日の表示名
  ///
  /// In ja, this message translates to:
  /// **'{title}({years}周年)'**
  String specialDayYearsLabel(String title, int years);

  /// ホームの案内カード
  ///
  /// In ja, this message translates to:
  /// **'誕生日を登録する？'**
  String get homeBirthdayPromptTitle;

  /// ホームの案内カードの説明
  ///
  /// In ja, this message translates to:
  /// **'登録すると、カレンダーに出て、近づくとホームでも分かります。ふたりだけに共有されます。'**
  String get homeBirthdayPromptBody;

  /// ホームの案内カードのボタン
  ///
  /// In ja, this message translates to:
  /// **'登録'**
  String get homeBirthdayPromptAction;

  /// ホームの案内カードを閉じるボタン
  ///
  /// In ja, this message translates to:
  /// **'あとで'**
  String get homeBirthdayPromptLater;

  /// 今日の質問の文。id は質問の ID (domain/questions.dart)。質問を足したら、ここにも足す
  ///
  /// In ja, this message translates to:
  /// **'{id, select, q001{子どもの頃の旅行で、いちばん覚えている場所は？} q002{休みの日の理想の朝ごはんは？} q003{もう一度行きたいお店は？} q004{旅先で必ずすることは？} q005{いつか泊まってみたい宿は？} q006{雨の日に行きたくなる場所は？} q007{最後の晩ごはんを選ぶなら？} q008{好きな季節と、その季節にしたいことは？} q009{地元でいちばん好きな場所は？} q010{ひとりの休日は、どう過ごす？} q011{苦手な食べ物と、その理由は？} q012{一度は行ってみたい国や町は？} q013{学生の頃によく行った場所は？} q014{おでかけの日は、何時に起きる？} q015{旅行は計画する派？ 行ってから決める派？} q016{好きなおやつは？} q017{最近行って、よかった場所は？} q018{少し遠くても食べに行きたいものは？} q019{子どもの頃の夢は？} q020{疲れたときに行きたい場所は？} q021{これまででいちばん楽しかったおでかけは？} q022{夏になったら行きたい場所は？} q023{ドライブや散歩で通りたい道は？} q024{家でいちばん落ち着く場所は？} q025{景色がきれいだと思った場所は？} q026{人にすすめたい本や映画は？} q027{誕生日にしてみたいことは？} q028{冬になったら行きたい場所は？} q029{子どもの頃に好きだった食べ物は？} q030{いっしょに行きたいけど、まだ言っていない場所は？} other{}}'**
  String question(String id);

  /// ホームの質問のカードと、答える画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'今日の質問'**
  String get questionTodayTitle;

  /// ふたりとも答えた日の、ホームのカードの見出し
  ///
  /// In ja, this message translates to:
  /// **'お互いの答え'**
  String get questionRevealedTitle;

  /// 質問に答えるボタン
  ///
  /// In ja, this message translates to:
  /// **'答える'**
  String get questionAnswer;

  /// 相手が先に答えたときの案内。name は相手の呼び名
  ///
  /// In ja, this message translates to:
  /// **'{name}はもう答えました。答えると、{name}の答えを見られます。'**
  String questionPartnerAnswered(String name);

  /// 自分だけ答えたときの案内。name は相手の呼び名
  ///
  /// In ja, this message translates to:
  /// **'{name}の答えを待っています'**
  String questionWaitingPartner(String name);

  /// お互いの答えのカードの、次の質問がいつ出るかの案内
  ///
  /// In ja, this message translates to:
  /// **'次の質問は明日'**
  String get questionNextTomorrow;

  /// ふたりとも答えた質問の一覧へ進むボタンと、その画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'これまでの質問'**
  String get questionHistory;

  /// これまでの質問が空のとき
  ///
  /// In ja, this message translates to:
  /// **'ふたりとも答えた質問は、まだありません。'**
  String get questionHistoryEmpty;

  /// 相手の答えを行きたい場所として保存するボタン
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所に保存'**
  String get questionAddToPlaces;

  /// 答える画面の入力欄
  ///
  /// In ja, this message translates to:
  /// **'答え'**
  String get questionAnswerLabel;

  /// 答える画面の説明
  ///
  /// In ja, this message translates to:
  /// **'ふたりとも答えると、お互いの答えを見られます。答えはあとから変えられません。'**
  String get questionAnswerNote;

  /// 設定: 通知の項目と、通知の設定の画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'通知'**
  String get notificationsTitle;

  /// 設定: 通知の項目の説明 (端末の設定で通知が断られているとき)
  ///
  /// In ja, this message translates to:
  /// **'端末の設定でオフになっています'**
  String get notificationsDeniedShort;

  /// 通知の設定: 端末の設定で通知が断られているときの説明
  ///
  /// In ja, this message translates to:
  /// **'端末の設定で、通知がオフになっています。'**
  String get notificationsDenied;

  /// 通知の設定: 端末の設定を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'設定を開く'**
  String get notificationsOpenSettings;

  /// 通知の設定: まだ許可を聞いていないときの説明
  ///
  /// In ja, this message translates to:
  /// **'通知はまだオンになっていません。'**
  String get notificationsNotDetermined;

  /// 通知の設定: 通知の許可を求めるボタン
  ///
  /// In ja, this message translates to:
  /// **'オンにする'**
  String get notificationsEnable;

  /// 通知の種類: 相手の保存・ふたりとも行きたい・予定・思い出
  ///
  /// In ja, this message translates to:
  /// **'{name}の動き'**
  String notificationsCategoryPartner(String name);

  /// 通知の種類「相手の動き」の説明
  ///
  /// In ja, this message translates to:
  /// **'{name}が行きたい場所を保存した・予定を入れた・思い出を残したとき。夜(22時〜8時)の分は8時にまとめます。'**
  String notificationsCategoryPartnerDetail(String name);

  /// 通知の種類: 予定の前日
  ///
  /// In ja, this message translates to:
  /// **'予定の前日'**
  String get notificationsCategoryPlanReminder;

  /// 通知の種類: 予定の翌朝の「思い出にする？」
  ///
  /// In ja, this message translates to:
  /// **'おでかけの翌朝'**
  String get notificationsCategoryMakeMemory;

  /// 通知の種類: 記念日・誕生日
  ///
  /// In ja, this message translates to:
  /// **'記念日・誕生日'**
  String get notificationsCategorySpecialDays;

  /// 通知の種類: 相手が今日の質問に答えた・お互いの答えを見られるようになった
  ///
  /// In ja, this message translates to:
  /// **'今日の質問'**
  String get notificationsCategoryQuestions;

  /// 通知の種類: 1年前の今日の思い出
  ///
  /// In ja, this message translates to:
  /// **'1年前の今日'**
  String get notificationsCategoryOnThisDay;

  /// 通知の設定: 通知に場所や予定の名前を出すスイッチ
  ///
  /// In ja, this message translates to:
  /// **'通知に中身を出す'**
  String get notificationsShowContent;

  /// 設定の「通知」のいちばん上のスイッチ。オフにすると、この端末に通知が届かなくなる
  ///
  /// In ja, this message translates to:
  /// **'通知を受け取る'**
  String get notificationsEnabled;

  /// 「通知を受け取る」のスイッチの下の説明。登録 = 通知の届け先として、この端末をサーバーに書いておくこと
  ///
  /// In ja, this message translates to:
  /// **'オフにすると、この端末の登録を消し、通知が届かなくなります。'**
  String get notificationsEnabledDetail;

  /// 通知の設定: 中身を出すスイッチの説明
  ///
  /// In ja, this message translates to:
  /// **'オフにすると、場所・予定・思い出の名前を出さずに通知します。アプリロックがオンのときも、名前は出しません。'**
  String get notificationsShowContentDetail;

  /// ホームの、通知の許可を求めるカードの見出し。name は相手の呼び名
  ///
  /// In ja, this message translates to:
  /// **'{name}が保存したら通知する？'**
  String notificationPromptTitle(String name);

  /// ホームの、通知の許可を求めるカードの説明
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所・予定・思い出が増えたときに通知します。夜は鳴らさず、朝にまとめて送ります。'**
  String get notificationPromptBody;

  /// ホームの、通知の許可を求めるカードを閉じるボタン
  ///
  /// In ja, this message translates to:
  /// **'あとで'**
  String get notificationPromptLater;

  /// ホームの、通知の許可を求めるカードのボタン
  ///
  /// In ja, this message translates to:
  /// **'オンにする'**
  String get notificationPromptEnable;

  /// 思い出にする画面: 予定の日に撮った写真の候補の見出し
  ///
  /// In ja, this message translates to:
  /// **'その日の写真'**
  String get makeMemoryCandidatesTitle;

  /// 思い出にする画面: 予定の日の写真の候補を出すボタン (押すと、はじめてのときだけ写真の許可を聞く)
  ///
  /// In ja, this message translates to:
  /// **'その日の写真を見る'**
  String get makeMemoryCandidatesShow;

  /// 思い出にする画面: 予定の日に撮った写真がないとき
  ///
  /// In ja, this message translates to:
  /// **'その日の写真はありません。'**
  String get makeMemoryCandidatesEmpty;

  /// 思い出にする画面: 予定の日の写真を、候補から全部選んだとき
  ///
  /// In ja, this message translates to:
  /// **'その日の写真は、すべて選びました。'**
  String get makeMemoryCandidatesAllChosen;

  /// 思い出にする画面: 写真の許可を断られているとき
  ///
  /// In ja, this message translates to:
  /// **'写真へのアクセスが許可されていません。'**
  String get makeMemoryCandidatesDenied;

  /// 思い出にする画面: 写真の許可を変える端末の設定を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'設定を開く'**
  String get makeMemoryCandidatesOpenSettings;

  /// 思い出にする画面: 候補の写真の読み上げ。index は何枚目か
  ///
  /// In ja, this message translates to:
  /// **'{index}枚目の写真'**
  String makeMemoryCandidateLabel(int index);

  /// 思い出にする: 候補の写真を、選ぶ前に大きく開くボタン
  ///
  /// In ja, this message translates to:
  /// **'大きく見る'**
  String get makeMemoryPreviewTooltip;

  /// 思い出にする: 大きく開いた候補の写真を、残す写真に入れるボタン
  ///
  /// In ja, this message translates to:
  /// **'残す写真に追加'**
  String get makeMemoryPreviewAdd;

  /// 思い出にする画面: 写真選びの画面を開くボタンの読み上げ (候補がないとき)
  ///
  /// In ja, this message translates to:
  /// **'写真を選ぶ'**
  String get makeMemoryPickPhotos;

  /// 思い出にする画面: 写真選びの画面を開くボタンの読み上げ (候補があるとき)
  ///
  /// In ja, this message translates to:
  /// **'ほかの写真を選ぶ'**
  String get makeMemoryPickOtherPhotos;

  /// 思い出: 年で絞り込まない (すべての年)
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get memoriesYearAll;

  /// 思い出: 年で絞り込むボタン
  ///
  /// In ja, this message translates to:
  /// **'{year}年'**
  String memoriesYear(int year);

  /// 思い出のタブの見方の切り替え: タイムライン
  ///
  /// In ja, this message translates to:
  /// **'タイムライン'**
  String get memoriesViewTimeline;

  /// 思い出のアルバム・地図に出すものがないとき、タイムラインに切り替えるボタン
  ///
  /// In ja, this message translates to:
  /// **'タイムラインで見る'**
  String get memoriesShowTimeline;

  /// 思い出のタブの見方の切り替え: 写真だけを並べるアルバム
  ///
  /// In ja, this message translates to:
  /// **'アルバム'**
  String get memoriesViewAlbum;

  /// 思い出のタブの見方の切り替え: 行った場所の地図
  ///
  /// In ja, this message translates to:
  /// **'地図'**
  String get memoriesViewMap;

  /// アルバムで、写真のある思い出がないとき
  ///
  /// In ja, this message translates to:
  /// **'写真のある思い出はまだありません。'**
  String get memoriesAlbumEmpty;

  /// 思い出の地図で、地図に置けない思い出 (行きたい場所に位置がない) の数
  ///
  /// In ja, this message translates to:
  /// **'地図に表示できない思い出が{count}件あります。思い出を編集して行った場所を選ぶと、地図に出ます。'**
  String memoriesMapUnplaced(int count);

  /// 思い出の地図のピンの名前 (同じ場所の思い出が 2 つ以上のとき)。name は場所の名前
  ///
  /// In ja, this message translates to:
  /// **'{name}({count}件)'**
  String memoriesPinTitle(String name, int count);

  /// 思い出の地図でピンを押したときの、その場所の思い出の一覧の見出し
  ///
  /// In ja, this message translates to:
  /// **'{name}の思い出'**
  String memoriesAtPlace(String name);

  /// アルバムの写真の読み上げ。title は思い出の題、date は日付
  ///
  /// In ja, this message translates to:
  /// **'{title}・{date}'**
  String memoriesAlbumPhotoLabel(String title, String date);

  /// ホームの、相手が最近保存した場所・残した思い出のカードの見出し。name は相手の呼び名
  ///
  /// In ja, this message translates to:
  /// **'{name}の新着'**
  String homePartnerNewsTitle(String name);

  /// 相手の新着: 行きたい場所を保存した。relative は今日・2日前など
  ///
  /// In ja, this message translates to:
  /// **'保存しました({relative})'**
  String homePartnerNewsPlace(String relative);

  /// 相手の新着: 思い出を残した。relative は今日・2日前など
  ///
  /// In ja, this message translates to:
  /// **'思い出を残しました({relative})'**
  String homePartnerNewsMemory(String relative);

  /// 招待コードでの参加: コードを何度も間違えて、回数の上限に達したとき (総当たりを防ぐ)
  ///
  /// In ja, this message translates to:
  /// **'何度も参加に失敗したため、しばらく参加できません。1時間ほどたってから、もう一度試してください。'**
  String get pairJoinTooManyAttempts;

  /// 設定のアカウント: ログアウトの項目
  ///
  /// In ja, this message translates to:
  /// **'ログアウト'**
  String get accountSignOutTile;

  /// ログアウトの確認ダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'ログアウト'**
  String get accountSignOutTitle;

  /// ログアウトの確認ダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'ログアウトしても、データは消えません。同じアカウントでログインすると、続きから使えます。'**
  String get accountSignOutBody;

  /// ログアウトの確認ダイアログの実行ボタン
  ///
  /// In ja, this message translates to:
  /// **'ログアウト'**
  String get accountSignOutSubmit;

  /// アカウントの画面: アカウントを削除する画面へ
  ///
  /// In ja, this message translates to:
  /// **'アカウントの削除'**
  String get accountDeleteTile;

  /// アカウントを削除する画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'アカウントの削除'**
  String get deleteAccountTitle;

  /// アカウントを削除する画面の説明の見出し
  ///
  /// In ja, this message translates to:
  /// **'削除すると、次のようになります。'**
  String get deleteAccountIntro;

  /// アカウントの削除: 相手がいて、まだ解除していないとき
  ///
  /// In ja, this message translates to:
  /// **'ペアを解除します'**
  String get deleteAccountConsequenceUnpair;

  /// 下の説明 (上の題 deleteAccountConsequenceUnpair を補う)
  ///
  /// In ja, this message translates to:
  /// **'相手との共有が止まります。相手の承認はいりません。'**
  String get deleteAccountConsequenceUnpairDetail;

  /// アカウントの削除: 自分の投稿を消す (ペアがあるとき)
  ///
  /// In ja, this message translates to:
  /// **'自分の投稿をすぐに削除します'**
  String get deleteAccountConsequenceMine;

  /// 下の説明 (上の題 deleteAccountConsequenceMine を補う)
  ///
  /// In ja, this message translates to:
  /// **'自分が作った行きたい場所・予定・思い出と写真・記念日・今日の質問の答えです。相手の画面からも消えます。'**
  String get deleteAccountConsequenceMineDetail;

  /// アカウントの削除: 相手の投稿は解除から days 日残す (相手がいるとき)
  ///
  /// In ja, this message translates to:
  /// **'{days, plural, other{相手の投稿は{days}日後に削除します}}'**
  String deleteAccountConsequencePartner(int days);

  /// 下の説明 (上の題 deleteAccountConsequencePartner を補う)
  ///
  /// In ja, this message translates to:
  /// **'{days, plural, other{相手が書き出せるように、ペアの解除から{days}日のあいだ残します。}}'**
  String deleteAccountConsequencePartnerDetail(int days);

  /// アカウントの削除: 元に戻せない
  ///
  /// In ja, this message translates to:
  /// **'元に戻せません'**
  String get deleteAccountConsequenceIrreversible;

  /// 下の説明 (上の題 deleteAccountConsequenceIrreversible を補う)
  ///
  /// In ja, this message translates to:
  /// **'Apple・Google のアカウントでログインし直しても、データには戻れません。'**
  String get deleteAccountConsequenceIrreversibleDetail;

  /// アカウントの削除: Apple でログインしているとき (iOS)。Apple のトークンを取り消すためにログインし直す
  ///
  /// In ja, this message translates to:
  /// **'Apple でもう一度ログインします'**
  String get deleteAccountConsequenceApple;

  /// 下の説明 (上の題 deleteAccountConsequenceApple を補う)
  ///
  /// In ja, this message translates to:
  /// **'削除の前に、本人確認のために出ます。'**
  String get deleteAccountConsequenceAppleDetail;

  /// アカウントの削除: 書き出しのボタンの前の説明
  ///
  /// In ja, this message translates to:
  /// **'自分が作った行きたい場所・予定・思い出と写真を、ファイルにして残せます。削除のあとは書き出せません。'**
  String get deleteAccountExportHint;

  /// アカウントの削除: 削除の前にしておくことの見出し
  ///
  /// In ja, this message translates to:
  /// **'削除の前に'**
  String get deleteAccountBeforeHeading;

  /// アカウントの削除: 削除の前に。機種変更のためなら削除しなくてよいこと。押すと写真の鍵の画面
  ///
  /// In ja, this message translates to:
  /// **'機種変更なら、写真の鍵を控える'**
  String get deleteAccountBeforeKey;

  /// アカウントの削除: 写真の鍵の行の説明
  ///
  /// In ja, this message translates to:
  /// **'機種変更だけなら、削除はいりません。新しい端末で同じアカウントでログインし、この鍵を入れると、写真も開けます。'**
  String get deleteAccountBeforeKeyDetail;

  /// アカウントの削除: 削除の前に。相手の写真は書き出しに入らないこと
  ///
  /// In ja, this message translates to:
  /// **'相手の写真を端末に保存'**
  String get deleteAccountBeforePartnerPhotos;

  /// アカウントの削除: 相手の写真の行の説明
  ///
  /// In ja, this message translates to:
  /// **'相手の投稿は書き出せません。残したい写真は、思い出の写真を開いて、端末に保存してください。'**
  String get deleteAccountBeforePartnerPhotosDetail;

  /// アカウントを削除する画面のボタン
  ///
  /// In ja, this message translates to:
  /// **'アカウントを削除'**
  String get deleteAccountSubmit;

  /// アカウントの削除の確認ダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'アカウントを削除しますか？'**
  String get deleteAccountConfirmTitle;

  /// アカウントの削除の確認ダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'自分の投稿はすぐに消え、元に戻せません。'**
  String get deleteAccountConfirmBody;

  /// アカウントの削除: 処理中
  ///
  /// In ja, this message translates to:
  /// **'アカウントを削除しています'**
  String get deleteAccountDeleting;

  /// アカウントの削除: できたとき
  ///
  /// In ja, this message translates to:
  /// **'アカウントを削除しました'**
  String get deleteAccountDone;

  /// アカウントの削除: できなかったとき
  ///
  /// In ja, this message translates to:
  /// **'削除できませんでした。通信の状態を確かめて、もう一度試してください。'**
  String get deleteAccountFailed;

  /// 行きたい場所の一覧・詳しい画面: これからの予定がある場所に出す
  ///
  /// In ja, this message translates to:
  /// **'{date}に行く予定'**
  String placeStatusPlanned(String date);

  /// 行きたいの一覧: 予定がある場所の切符の半券。下に日付
  ///
  /// In ja, this message translates to:
  /// **'行く日'**
  String get placeStubPlanned;

  /// 行きたいの一覧: 行った場所の切符の半券。下に日付
  ///
  /// In ja, this message translates to:
  /// **'行った日'**
  String get placeStubVisited;

  /// 行きたいの一覧: 予定も行った日もない場所の切符の半券
  ///
  /// In ja, this message translates to:
  /// **'日付未定'**
  String get placeStubUndecided;

  /// 行きたい: まだ行っていない場所 (予定がある場所も含む) に切り替える見出し。数を添える
  ///
  /// In ja, this message translates to:
  /// **'行きたい'**
  String get placesStatusTodo;

  /// 行きたい: 行った場所に切り替える見出し。数を添える
  ///
  /// In ja, this message translates to:
  /// **'行った'**
  String get placesStatusVisited;

  /// 行きたい: 行きたいも行ったもまとめて見る見出し。文字を入れて探すあいだは、はじめにこれになる
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get placesStatusAll;

  /// 一覧の上の切り替えの読み上げ (名前と数)
  ///
  /// In ja, this message translates to:
  /// **'{label}、{count}件'**
  String listTabLabel(String label, int count);

  /// 行きたい: 行った場所の方に、場所が 1 つもないとき
  ///
  /// In ja, this message translates to:
  /// **'行った場所はまだありません。'**
  String get placesNoVisited;

  /// 行きたい: 場所はあるが、すべて行ったことがあるとき
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所はすべて行きました。'**
  String get placesOnlyVisited;

  /// 行きたい場所の一覧・詳しい画面: 思い出がある場所に出す (いちばん新しい日)
  ///
  /// In ja, this message translates to:
  /// **'{date}に行った'**
  String placeStatusVisited(String date);

  /// 05 場所詳細: これからの予定がある場所の下のボタン。カレンダーのその日を開く
  ///
  /// In ja, this message translates to:
  /// **'予定を見る'**
  String get placeViewPlan;

  /// 06 日付を選ぶ: その場所にもう予定があるときの説明
  ///
  /// In ja, this message translates to:
  /// **'{date}にも予定があります。'**
  String datePickAlreadyPlanned(String date);

  /// 知らせ (画面の下に一瞬出るもの) の、した操作を取り消すボタン
  ///
  /// In ja, this message translates to:
  /// **'元に戻す'**
  String get commonUndo;

  /// 書きかけで閉じようとしたときのダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'書きかけの内容を破棄しますか？'**
  String get discardTitle;

  /// 書きかけで閉じようとしたときのダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'入力した内容は保存されません。'**
  String get discardBody;

  /// 書きかけで閉じようとしたときの、入力を捨てて閉じるボタン
  ///
  /// In ja, this message translates to:
  /// **'破棄'**
  String get discardConfirm;

  /// 書きかけで閉じようとしたときの、閉じずに戻るボタン
  ///
  /// In ja, this message translates to:
  /// **'書き続ける'**
  String get discardKeepEditing;

  /// 予定の追加のシートの見出し (07 カレンダーの追加ボタン)
  ///
  /// In ja, this message translates to:
  /// **'予定の追加'**
  String get planAddTitle;

  /// 予定の編集のシートの見出し (07 カレンダーで予定を押す)
  ///
  /// In ja, this message translates to:
  /// **'予定の編集'**
  String get planEditTitle;

  /// 予定・思い出のシートの、日付の欄の名前
  ///
  /// In ja, this message translates to:
  /// **'日付'**
  String get planDateLabel;

  /// 予定のシートの、行きたい場所を選ぶ欄の名前
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所'**
  String get planPlaceLabel;

  /// 07 カレンダー: 予定の行を押したときの読み上げ
  ///
  /// In ja, this message translates to:
  /// **'予定を編集'**
  String get planEditTooltip;

  /// 思い出の編集の画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出の編集'**
  String get memoryEditTitle;

  /// 思い出の行った場所: 選ぶ場所を足すボタン
  ///
  /// In ja, this message translates to:
  /// **'場所を追加'**
  String get memoryPlaceAdd;

  /// 思い出の一覧・カレンダー: 行った場所の名前をつなぐ区切り (江の島の水族館、鎌倉の大仏)
  ///
  /// In ja, this message translates to:
  /// **'、'**
  String get memoryPlaceSeparator;

  /// 思い出の編集の、行きたい場所から行った場所を選ぶ欄の名前。選ぶと思い出の地図に出る
  ///
  /// In ja, this message translates to:
  /// **'行った場所'**
  String get memoryPlaceLabel;

  /// 01 ペアリング: はじめに選ぶ 2 つのうち、自分で手帳を作るほう
  ///
  /// In ja, this message translates to:
  /// **'手帳の作成'**
  String get pairingModeCreate;

  /// 01 ペアリング: はじめに選ぶ 2 つのうち、相手の招待コードで参加するほう
  ///
  /// In ja, this message translates to:
  /// **'手帳への参加'**
  String get pairingModeJoin;

  /// 03 保存シート: 同じ名前か URL の場所がもうあるときのダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'同じ場所の保存'**
  String get savePlaceDuplicateTitle;

  /// 03 保存シート: 同じ場所がもうあるときのダイアログの本文
  ///
  /// In ja, this message translates to:
  /// **'「{name}」は、もう行きたい場所にあります。保存すると、一覧に2つ並びます。'**
  String savePlaceDuplicateBody(String name);

  /// 今日の質問・これまでの質問で、自分の答えに付ける名前
  ///
  /// In ja, this message translates to:
  /// **'自分'**
  String get questionMe;

  /// シートを閉じるボタンの読み上げ (アイコンだけのボタン)
  ///
  /// In ja, this message translates to:
  /// **'閉じる'**
  String get commonCloseTooltip;

  /// 設定 → 使い方の画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'使い方'**
  String get howToTitle;

  /// 設定: 使い方の画面を開く項目
  ///
  /// In ja, this message translates to:
  /// **'使い方'**
  String get howToSettingsTile;

  /// 使い方: 共有のしかたの見出し
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所の貯め方'**
  String get howToShareHeading;

  /// 使い方: 共有の手順の見出し
  ///
  /// In ja, this message translates to:
  /// **'ほかのアプリから共有する'**
  String get howToShareTitle;

  /// 使い方: 共有の手順 1
  ///
  /// In ja, this message translates to:
  /// **'Instagram・食べログ・Google マップなどで、行きたい場所のページを開きます。'**
  String get howToShareStep1;

  /// 使い方: 共有の手順 2
  ///
  /// In ja, this message translates to:
  /// **'「共有」を押して、アプリの一覧から「お出かけ手帳」を選びます。'**
  String get howToShareStep2;

  /// 使い方: 共有の手順 3
  ///
  /// In ja, this message translates to:
  /// **'名前を確かめて、タグを選んで保存します。'**
  String get howToShareStep3;

  /// 使い方: 共有元による違い
  ///
  /// In ja, this message translates to:
  /// **'Google マップと食べログは、地図の位置も入ります。Instagram などは名前だけなので、位置は「地図の位置」で選べます。'**
  String get howToShareSources;

  /// 使い方: できることの見出し
  ///
  /// In ja, this message translates to:
  /// **'できること'**
  String get howToFlowHeading;

  /// 使い方: 行きたい場所の見出し
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所を保存'**
  String get howToPlacesTitle;

  /// 使い方: 行きたい場所の説明
  ///
  /// In ja, this message translates to:
  /// **'ふたりで行きたい場所を貯めます。相手が保存した場所には、だれが保存したかが出ます。行った場所は「行った」に分けて見られます。'**
  String get howToPlacesBody;

  /// 使い方: 予定の見出し
  ///
  /// In ja, this message translates to:
  /// **'予定にする'**
  String get howToPlansTitle;

  /// 使い方: 予定の説明
  ///
  /// In ja, this message translates to:
  /// **'場所の「この日行く」を押すと、ふたりの空いている日から選べます。予定はカレンダーに入ります。'**
  String get howToPlansBody;

  /// 使い方: 思い出の見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出に残す'**
  String get howToMemoriesTitle;

  /// 使い方: 思い出の説明
  ///
  /// In ja, this message translates to:
  /// **'行った翌朝に「思い出にする？」が届きます。その日の写真を選んで残すと、思い出の地図にも出ます。'**
  String get howToMemoriesBody;

  /// ホーム: はじめての案内を閉じるボタン (もう出さない)
  ///
  /// In ja, this message translates to:
  /// **'閉じる'**
  String get homeWelcomeClose;

  /// 行きたいが空のときの、使い方を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'共有のしかた'**
  String get placesHowToShare;

  /// 行きたい場所: だれが保存したか
  ///
  /// In ja, this message translates to:
  /// **'{name}が保存'**
  String placeSavedBy(String name);

  /// カレンダー: 月の表の下の一覧の、月ごとの見出し
  ///
  /// In ja, this message translates to:
  /// **'{month}の予定'**
  String calendarMonthPlans(String month);

  /// カレンダー: 月の表の下の、その月の記念日・誕生日の一覧の見出し (予定の一覧とは分ける)
  ///
  /// In ja, this message translates to:
  /// **'{month}の記念日'**
  String calendarMonthSpecials(String month);

  /// ホーム: 「思い出にする？」を、もう出さないボタン
  ///
  /// In ja, this message translates to:
  /// **'行かなかった'**
  String get homeMakeMemorySkip;

  /// ホーム: n か月前の同じ日の思い出
  ///
  /// In ja, this message translates to:
  /// **'{months, plural, other{{months}か月前の今日}}'**
  String homeMonthsAgo(int months);

  /// ホーム: 前の思い出を 1 つ出すカードの見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出から'**
  String get homeFromMemories;

  /// ホーム: 相手が残した思い出に、自分の写真を足すよう誘う見出し
  ///
  /// In ja, this message translates to:
  /// **'「{title}」に、あなたの写真も足す？'**
  String homeAddPhotosTitle(String title);

  /// ホーム: 写真を足すよう誘う説明
  ///
  /// In ja, this message translates to:
  /// **'{partner}が思い出に残しました。あなたが撮った写真も足すと、ふたりのアルバムになります。'**
  String homeAddPhotosBody(String partner);

  /// ホーム: 答える・思い出にするなど、自分がすることのまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'やること'**
  String get homeTodoTitle;

  /// ホーム: 懐かしむ思い出のまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'あの日のこと'**
  String get homeMemoriesTitle;

  /// ホーム: 写真を足す行の説明
  ///
  /// In ja, this message translates to:
  /// **'{partner}が残した思い出です'**
  String homeAddPhotosShort(String partner);

  /// はじめての使い方: 見出し
  ///
  /// In ja, this message translates to:
  /// **'お出かけ手帳の使い方'**
  String get introTitle;

  /// はじめての使い方: 見出しの下のひとこと
  ///
  /// In ja, this message translates to:
  /// **'保存した場所をふたりの空いている日の予定にして、行った日の写真を思い出に残します。'**
  String get introLead;

  /// はじめての使い方: 手順 1 の見出し
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所を貯める'**
  String get introStep1Title;

  /// はじめての使い方: 手順 1 の説明
  ///
  /// In ja, this message translates to:
  /// **'Instagram・食べログ・Google マップなどの「共有」から「お出かけ手帳」を選ぶと、行きたい場所に入ります。'**
  String get introStep1Body;

  /// はじめての使い方: 手順 2 の見出し
  ///
  /// In ja, this message translates to:
  /// **'予定にする'**
  String get introStep2Title;

  /// はじめての使い方: 手順 2 の説明
  ///
  /// In ja, this message translates to:
  /// **'場所の「この日行く」で、ふたりの空いている日から選べます。'**
  String get introStep2Body;

  /// はじめての使い方: 手順 3 の見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出に残す'**
  String get introStep3Title;

  /// はじめての使い方: 手順 3 の説明
  ///
  /// In ja, this message translates to:
  /// **'行った翌朝に「思い出にする？」が届きます。その日の写真を選ぶと、思い出に残ります。'**
  String get introStep3Body;

  /// はじめての使い方: ボタンの上の補足
  ///
  /// In ja, this message translates to:
  /// **'あとで設定の「使い方」から見られます。'**
  String get introLater;

  /// はじめての使い方: ホームに進むボタン
  ///
  /// In ja, this message translates to:
  /// **'はじめる'**
  String get introStart;

  /// 設定: イベント・端末のカレンダーのまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'おでかけの計画'**
  String get settingsGroupPlanning;

  /// 設定: 通知・アプリロックのまとまりの見出し
  ///
  /// In ja, this message translates to:
  /// **'通知とロック'**
  String get settingsGroupNotifications;

  /// 設定: 通知の行の説明
  ///
  /// In ja, this message translates to:
  /// **'相手の動き・予定の前日・思い出など'**
  String get settingsNotificationsSubtitle;

  /// 思い出の場所を足す一覧: 地図から選ぶ
  ///
  /// In ja, this message translates to:
  /// **'地図から選ぶ'**
  String get memoryPlaceFromMap;

  /// 思い出の場所を足す一覧: 地図から選ぶの説明
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所にない場所に、ピンを立てて足します。'**
  String get memoryPlaceFromMapHint;

  /// 地図で選んだ場所に名前を付けるダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'場所の名前'**
  String get memoryPlaceNameTitle;

  /// 予定のシート: 開始時刻の欄
  ///
  /// In ja, this message translates to:
  /// **'開始時刻'**
  String get planTimeLabel;

  /// 切符の読み上げ: 予定の開始時刻
  ///
  /// In ja, this message translates to:
  /// **'{time}開始'**
  String ticketStartsAt(String time);

  /// 予定のシート: 開始時刻を入れていないとき
  ///
  /// In ja, this message translates to:
  /// **'時刻を選ぶ'**
  String get planTimeUnset;

  /// 予定のシート: 開始時刻を外すボタン
  ///
  /// In ja, this message translates to:
  /// **'時刻を外す'**
  String get planTimeClear;

  /// 設定: 好きな名前の記念日を足す行
  ///
  /// In ja, this message translates to:
  /// **'記念日を追加'**
  String get settingsAddAnniversary;

  /// 設定: 記念日を追加の説明
  ///
  /// In ja, this message translates to:
  /// **'初めて会った日など、毎年来る日をカレンダーに出します。'**
  String get settingsAddAnniversaryHint;

  /// 記念日を足すダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'記念日の追加'**
  String get anniversaryAddTitle;

  /// 記念日を直すダイアログの見出し
  ///
  /// In ja, this message translates to:
  /// **'記念日の編集'**
  String get anniversaryEditTitle;

  /// 記念日の名前の入力欄
  ///
  /// In ja, this message translates to:
  /// **'名前'**
  String get anniversaryName;

  /// 記念日の名前の入力例
  ///
  /// In ja, this message translates to:
  /// **'例: 初めて会った日'**
  String get anniversaryNameHint;

  /// 記念日の日付を選ぶ行
  ///
  /// In ja, this message translates to:
  /// **'日付'**
  String get anniversaryDate;

  /// 記念日の日付をまだ選んでいないとき
  ///
  /// In ja, this message translates to:
  /// **'未選択'**
  String get anniversaryDateUnset;

  /// 記念日のダイアログの注意書き
  ///
  /// In ja, this message translates to:
  /// **'毎年この日にカレンダーに出ます。相手にも共有されます。'**
  String get anniversaryNote;

  /// 記念日を削除する確認の見出し (問い)
  ///
  /// In ja, this message translates to:
  /// **'「{title}」を削除しますか？'**
  String anniversaryDeleteTitle(String title);

  /// 記念日を削除する確認の説明
  ///
  /// In ja, this message translates to:
  /// **'相手のカレンダーからも消え、元に戻せません。'**
  String get anniversaryDeleteConfirm;

  /// 開始時刻のシートで、回して選んだ時刻に決めるボタン
  ///
  /// In ja, this message translates to:
  /// **'この時刻にする'**
  String get planTimeDone;

  /// 場所詳細: だれがいつ保存したか
  ///
  /// In ja, this message translates to:
  /// **'{name}が{date}に保存'**
  String placeSavedByOn(String name, String date);

  /// 場所詳細: その場所の思い出の数
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}回行った}}'**
  String placeVisitCount(int count);

  /// 場所詳細: 共有して保存したページの見出し
  ///
  /// In ja, this message translates to:
  /// **'保存元'**
  String get placeSourceHeading;

  /// 場所詳細: この場所の思い出の見出し
  ///
  /// In ja, this message translates to:
  /// **'ここでの思い出'**
  String get placeMemoriesHeading;

  /// 場所詳細: 位置がないときの案内
  ///
  /// In ja, this message translates to:
  /// **'まだ位置がありません。地図で位置を決めると、「行きたい」の地図にピンが立ちます。'**
  String get placeNoLocation;

  /// ホーム: 予定がないときの面の見出し
  ///
  /// In ja, this message translates to:
  /// **'次はどこ行く？'**
  String get homeSuggestHeading;

  /// ホーム: いちばん近い空いている週末
  ///
  /// In ja, this message translates to:
  /// **'{date}は予定なし'**
  String homeSuggestFreeDay(String date);

  /// ホーム: 候補にする行きたい場所がないとき
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所を保存すると、ここに候補が出ます。'**
  String get homeSuggestNoPlaces;

  /// ホーム: 行きたいのタブを開くボタン
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所を見る'**
  String get homeSuggestOpenPlaces;

  /// ホーム: 候補の行きたい場所を次のものに替えるボタン
  ///
  /// In ja, this message translates to:
  /// **'ほかの場所'**
  String get homeSuggestAnother;

  /// ホーム: 候補を予定に入れたときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'{date}の予定に入れました'**
  String homeSuggestAdded(String date);

  /// ホーム: おでかけが終わった直後の面の見出し
  ///
  /// In ja, this message translates to:
  /// **'{date}のおでかけ'**
  String homeJustWentHeading(String date);

  /// ホーム: 今後の予定と記念日の見出し (2026-12-10。前は「これから」で、何のことか分かりにくかった)
  ///
  /// In ja, this message translates to:
  /// **'今後の予定'**
  String get homeUpcomingTitle;

  /// 地図で位置を決める画面の検索欄のラベル
  ///
  /// In ja, this message translates to:
  /// **'住所・駅・施設の名前で探す'**
  String get mapPickSearchLabel;

  /// 検索欄の右のボタン
  ///
  /// In ja, this message translates to:
  /// **'検索'**
  String get mapPickSearchTooltip;

  /// 検索で見つからなかったとき
  ///
  /// In ja, this message translates to:
  /// **'見つかりませんでした。住所や駅の名前で探すか、地図を押して決めてください。'**
  String get mapPickSearchEmpty;

  /// 入力欄のラベルの横に小さく付ける、入れなくてもよいしるし
  ///
  /// In ja, this message translates to:
  /// **'任意'**
  String get commonOptional;

  /// 思い出にする画面で、写真を選んだあとにさらに足すボタン
  ///
  /// In ja, this message translates to:
  /// **'追加'**
  String get makeMemoryAddMore;

  /// 右下の追加ボタン (予定・思い出)
  ///
  /// In ja, this message translates to:
  /// **'追加'**
  String get commonAdd;

  /// 01 ペアリング (ログインのあと) の見出し
  ///
  /// In ja, this message translates to:
  /// **'ふたりの手帳をはじめる'**
  String get pairingTitle;

  /// 01 ペアリングの見出しの下の説明
  ///
  /// In ja, this message translates to:
  /// **'手帳を作るか、相手の手帳に参加するかを選びます。'**
  String get pairingSubtitle;

  /// 招待コードの欄の入力例
  ///
  /// In ja, this message translates to:
  /// **'例: ABCDE-23456'**
  String get pairingCodeHint;

  /// 設定: 相手の誕生日がまだないとき (相手が自分で入れる)
  ///
  /// In ja, this message translates to:
  /// **'{name}が設定すると出ます'**
  String settingsPartnerBirthdayUnset(String name);

  /// 月見出しを押して年月を選ぶ操作の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'年月を選択'**
  String get diaryDateMonthSelect;

  /// 年月の選択を確定してカレンダーに戻るボタン
  ///
  /// In ja, this message translates to:
  /// **'この月を表示'**
  String get diaryDateMonthDone;

  /// 思い出の日付に撮った写真候補の見出し
  ///
  /// In ja, this message translates to:
  /// **'{date}の写真'**
  String diaryDatePhotosOn(String date);

  /// 日付を回して選ぶシートの決定のボタン
  ///
  /// In ja, this message translates to:
  /// **'この日にする'**
  String get dateWheelDone;

  /// 日付を回して選ぶシート: まだ回していないとき (仮の日が出ている)、「この日にする」を押せない理由
  ///
  /// In ja, this message translates to:
  /// **'年・月・日を回して、選んでください。'**
  String get dateWheelTurnHint;

  /// 行きたい場所を選ぶシート
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所から選ぶ'**
  String get placePickTitle;

  /// 行きたい場所を選ぶシート
  ///
  /// In ja, this message translates to:
  /// **'名前で絞り込む'**
  String get placePickSearchHint;

  /// 行きたい場所を選ぶシート
  ///
  /// In ja, this message translates to:
  /// **'行きたい場所はまだありません。'**
  String get placePickEmpty;

  /// 行きたい場所を選ぶシート
  ///
  /// In ja, this message translates to:
  /// **'その名前の場所はありません。'**
  String get placePickNoMatch;

  /// 行きたい場所を選ぶシート
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, =0{選ばない} other{{count}か所を選ぶ}}'**
  String placePickDone(int count);

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'予定の前の日の20時に、明日の予定を知らせます。'**
  String get notificationsCategoryPlanReminderDetail;

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'予定の次の日の9時に、思い出を残すよう声をかけます。'**
  String get notificationsCategoryMakeMemoryDetail;

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'記念日の当日と、{name}の誕生日の7日前・前日の9時に知らせます。'**
  String notificationsCategorySpecialDaysDetail(String name);

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'{name}が今日の質問に答えたときに知らせます。'**
  String notificationsCategoryQuestionsDetail(String name);

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'1年前の同じ日の思い出があれば、9時に知らせます。'**
  String get notificationsCategoryOnThisDayDetail;

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'知らせること'**
  String get notificationsKindsHeading;

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'通知の出し方'**
  String get notificationsStyleHeading;

  /// 設定の通知
  ///
  /// In ja, this message translates to:
  /// **'{name}の参加・ペアの解除・データの削除の予告は、オフにできません。'**
  String notificationsAlwaysNote(String name);

  /// 検索欄: 入れた文字を消すボタン (アイコン) のツールチップ
  ///
  /// In ja, this message translates to:
  /// **'文字を消す'**
  String get searchClearTooltip;

  /// 行きたい: 検索欄に、入力前に薄く出す文字
  ///
  /// In ja, this message translates to:
  /// **'場所名・地域'**
  String get placesSearchHint;

  /// 思い出: 検索欄に、入力前に薄く出す文字
  ///
  /// In ja, this message translates to:
  /// **'タイトル・場所名'**
  String get memoriesSearchHint;

  /// 並べ替えのシートの見出し
  ///
  /// In ja, this message translates to:
  /// **'並べ替え'**
  String get listSortTitle;

  /// 行きたい: 並べ替え (はじめ)
  ///
  /// In ja, this message translates to:
  /// **'新しく保存した順'**
  String get placeSortNewest;

  /// 行きたい: 並べ替え
  ///
  /// In ja, this message translates to:
  /// **'古く保存した順'**
  String get placeSortOldest;

  /// 思い出: 並べ替え (はじめ)
  ///
  /// In ja, this message translates to:
  /// **'新しい順'**
  String get memorySortNewest;

  /// 思い出: 並べ替え
  ///
  /// In ja, this message translates to:
  /// **'古い順'**
  String get memorySortOldest;

  /// 行きたい: 絞り込みの札とシートの見出し
  ///
  /// In ja, this message translates to:
  /// **'タグ'**
  String get filterTag;

  /// 絞り込み: タグを付けていない場所の札
  ///
  /// In ja, this message translates to:
  /// **'タグなし'**
  String get filterTagNone;

  /// 行きたい: 絞り込みの札とシートの見出し
  ///
  /// In ja, this message translates to:
  /// **'地域'**
  String get filterArea;

  /// 行きたい: 絞り込みの札とシートの見出し
  ///
  /// In ja, this message translates to:
  /// **'保存した人'**
  String get filterAddedBy;

  /// 絞り込みの札に、選んだものを出すとき (2 つ以上選んだとき)。first は 1 つ目の名前、count は残りの数
  ///
  /// In ja, this message translates to:
  /// **'{first}ほか{count}'**
  String filterChipMore(String first, int count);

  /// 行きたい: 地域のシートで、位置がない・地域が分からない場所
  ///
  /// In ja, this message translates to:
  /// **'地域が未設定の場所'**
  String get areaNone;

  /// 行きたい: 保存した人のシートで、自分
  ///
  /// In ja, this message translates to:
  /// **'自分'**
  String get addedByMe;

  /// 行きたい・思い出: かけている条件と件数。conditions は「「パン」・ご飯・鎌倉市」の形
  ///
  /// In ja, this message translates to:
  /// **'{conditions}で{count}件'**
  String filterSummary(String conditions, int count);

  /// 行きたい: 検索語を残してタグ・地域・保存した人の条件を外すボタン
  ///
  /// In ja, this message translates to:
  /// **'絞り込みを解除'**
  String get filterClear;

  /// 行きたい: かけている条件の札の「×」の読み上げ・長押しの説明 (その条件だけを外す)
  ///
  /// In ja, this message translates to:
  /// **'{label}を外す'**
  String filterChipRemove(String label);

  /// 絞り込みのシート: そのシートで選んだものを外すボタン
  ///
  /// In ja, this message translates to:
  /// **'外す'**
  String get filterSheetClear;

  /// 絞り込みのシート: 選んだ条件で一覧に戻るボタン
  ///
  /// In ja, this message translates to:
  /// **'{count}件を見る'**
  String filterSheetShow(int count);

  /// 行きたい: 検索・絞り込みで 1 件もないとき
  ///
  /// In ja, this message translates to:
  /// **'条件に合う場所がありません。'**
  String get placesNoMatch;

  /// 思い出: 検索で 1 件もないとき
  ///
  /// In ja, this message translates to:
  /// **'条件に合う思い出がありません。'**
  String get memoriesNoMatch;

  /// 行きたい: 並べ替えの札 (短く。シートでは「新しく保存した順」)
  ///
  /// In ja, this message translates to:
  /// **'新しい順'**
  String get placeSortChipNewest;

  /// 行きたい: 並べ替えの札 (短く。シートでは「古く保存した順」)
  ///
  /// In ja, this message translates to:
  /// **'古い順'**
  String get placeSortChipOldest;

  /// 思い出を年で絞り込むボタン
  ///
  /// In ja, this message translates to:
  /// **'年'**
  String get browseMemoryYear;

  /// 思い出の年を指定しない選択肢
  ///
  /// In ja, this message translates to:
  /// **'すべての年'**
  String get browseMemoryAllYears;

  /// 選んだ年に一致する思い出がないときの操作
  ///
  /// In ja, this message translates to:
  /// **'すべての年で検索'**
  String get browseMemoryShowAllYears;

  /// 絞り込み後のアルバムに写真がないとき
  ///
  /// In ja, this message translates to:
  /// **'条件に合う思い出に写真がありません。'**
  String get browseMemoryAlbumFilteredEmpty;

  /// 思い出の地図にピンがないとき
  ///
  /// In ja, this message translates to:
  /// **'地図に表示できる場所がありません。'**
  String get browseMemoryMapEmpty;

  /// アルバムの写真から思い出の詳細を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'思い出を開く'**
  String get browseMemoryViewEntry;

  /// 大きな文字で表示する場合の思い出の表示切り替え
  ///
  /// In ja, this message translates to:
  /// **'表示形式'**
  String get browseMemoryViewMode;

  /// ホーム: 終わった予定を思い出にする行の、主な操作の札
  ///
  /// In ja, this message translates to:
  /// **'思い出にする'**
  String get homeMakeMemoryDo;

  /// ホーム: 相手の思い出に自分の写真を足す行の、主な操作の札
  ///
  /// In ja, this message translates to:
  /// **'写真を足す'**
  String get homeAddPhotosDo;

  /// ホーム: 誕生日の登録をすすめる行の、主な操作の札
  ///
  /// In ja, this message translates to:
  /// **'登録'**
  String get homeBirthdayPromptAdd;

  /// 招待カードの注意: 招待のメッセージに写真の鍵が入っていること
  ///
  /// In ja, this message translates to:
  /// **'送るメッセージには、写真を暗号化する鍵も入っています。ふたり以外には見せないでください。'**
  String get invitePhotoKeyNote;

  /// 設定と画面の見出し: 写真を暗号化する鍵
  ///
  /// In ja, this message translates to:
  /// **'写真の鍵'**
  String get photoKeyTitle;

  /// 設定: 写真の鍵がこの端末にあるとき
  ///
  /// In ja, this message translates to:
  /// **'この端末にあります'**
  String get settingsPhotoKeyHave;

  /// 設定: 写真の鍵がこの端末にないとき
  ///
  /// In ja, this message translates to:
  /// **'この端末にありません'**
  String get settingsPhotoKeyMissing;

  /// 写真の鍵の画面の説明
  ///
  /// In ja, this message translates to:
  /// **'写真は、この鍵で暗号化してから保存します。鍵はふたりの端末にだけあり、運営も写真を見られません。'**
  String get photoKeyBody;

  /// 写真の鍵の画面: なくしたときの注意
  ///
  /// In ja, this message translates to:
  /// **'機種変更のときは、この鍵か、相手の端末の鍵が要ります。ふたりとも失うと、写真は開けません。'**
  String get photoKeyLoseNote;

  /// 写真の鍵をコピーするボタン
  ///
  /// In ja, this message translates to:
  /// **'鍵をコピー'**
  String get photoKeyCopy;

  /// 写真の鍵をコピーしたときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真の鍵をコピーしました'**
  String get photoKeyCopied;

  /// 写真の鍵の画面: この端末に鍵がないとき
  ///
  /// In ja, this message translates to:
  /// **'この端末には、写真の鍵がありません。相手の端末の「写真の鍵」を見せてもらい、入力してください。入力するまで、相手の写真は開けず、自分の写真も相手に届きません。'**
  String get photoKeyMissingBody;

  /// 写真の鍵の入力欄
  ///
  /// In ja, this message translates to:
  /// **'写真の鍵'**
  String get photoKeyInputLabel;

  /// 写真の鍵を保存するボタン
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get photoKeySave;

  /// 写真の鍵を保存したときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真の鍵を保存しました'**
  String get photoKeySaved;

  /// 写真の鍵の形が違うときの入力欄のエラー
  ///
  /// In ja, this message translates to:
  /// **'鍵の形が違います。25文字の鍵を入力してください。'**
  String get photoKeyInvalid;

  /// 写真が開けないときの読み上げ (鍵がこの端末にない)
  ///
  /// In ja, this message translates to:
  /// **'写真の鍵がないため、開けません'**
  String get photoLockedLabel;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'元日'**
  String get holidayNewYear;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'成人の日'**
  String get holidayComingOfAge;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'建国記念の日'**
  String get holidayFoundation;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'天皇誕生日'**
  String get holidayEmperorBirthday;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'春分の日'**
  String get holidayVernalEquinox;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'昭和の日'**
  String get holidayShowa;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'憲法記念日'**
  String get holidayConstitution;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'みどりの日'**
  String get holidayGreenery;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'こどもの日'**
  String get holidayChildren;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'海の日'**
  String get holidayMarine;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'山の日'**
  String get holidayMountain;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'敬老の日'**
  String get holidayRespectAged;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'秋分の日'**
  String get holidayAutumnalEquinox;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'スポーツの日'**
  String get holidaySports;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'文化の日'**
  String get holidayCulture;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'勤労感謝の日'**
  String get holidayLaborThanksgiving;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'振替休日'**
  String get holidaySubstitute;

  /// 祝日の名前 (日本の国民の祝日)
  ///
  /// In ja, this message translates to:
  /// **'国民の休日'**
  String get holidayCitizens;

  /// カレンダー: 選んだ日が祝日のときの 1 行。日付の読み上げにも使う
  ///
  /// In ja, this message translates to:
  /// **'祝日: {name}'**
  String calendarHolidayLine(String name);

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'元日'**
  String get holidayShortNewYear;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'成人の日'**
  String get holidayShortComingOfAge;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'建国記念'**
  String get holidayShortFoundation;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'天皇誕生'**
  String get holidayShortEmperorBirthday;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'春分の日'**
  String get holidayShortVernalEquinox;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'昭和の日'**
  String get holidayShortShowa;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'憲法記念'**
  String get holidayShortConstitution;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'みどり'**
  String get holidayShortGreenery;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'こども'**
  String get holidayShortChildren;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'海の日'**
  String get holidayShortMarine;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'山の日'**
  String get holidayShortMountain;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'敬老の日'**
  String get holidayShortRespectAged;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'秋分の日'**
  String get holidayShortAutumnalEquinox;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'スポーツ'**
  String get holidayShortSports;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'文化の日'**
  String get holidayShortCulture;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'勤労感謝'**
  String get holidayShortLaborThanksgiving;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'振替休日'**
  String get holidayShortSubstitute;

  /// 祝日の短い名前 (カレンダーの日付の数字の下に、小さく出す。4 文字ほどまで)
  ///
  /// In ja, this message translates to:
  /// **'国民休日'**
  String get holidayShortCitizens;

  /// あと何日の、数字の前に小さく出すことば (数字だけ大きく出すため、前と後ろに分ける)
  ///
  /// In ja, this message translates to:
  /// **'あと'**
  String get daysLeftBefore;

  /// あと何日の、数字の後ろに小さく出すことば
  ///
  /// In ja, this message translates to:
  /// **'日'**
  String get daysLeftAfter;

  /// 思い出の詳細の上の半券の、左上の小さな札 (ホームの「次のおでかけ」と対になる)
  ///
  /// In ja, this message translates to:
  /// **'行ったおでかけ'**
  String get memoryTicketLabel;

  /// 設定の「おでかけの計画」の行と、13 イベントの設定の見出し (用語集の「イベント」)
  ///
  /// In ja, this message translates to:
  /// **'イベント'**
  String get eventsTitle;

  /// ホームのイベントの節の見出しと、12 イベントの一覧の見出し (例: 東京都のイベント)
  ///
  /// In ja, this message translates to:
  /// **'{region}のイベント'**
  String eventsHeading(String region);

  /// ホームのイベントの節: 一覧を開く文字のボタン
  ///
  /// In ja, this message translates to:
  /// **'すべて見る'**
  String get eventsSeeAll;

  /// ホームのイベントの節: 都道府県をまだ選んでいないときの見出し
  ///
  /// In ja, this message translates to:
  /// **'近くのイベントを受け取る'**
  String get eventsIntroTitle;

  /// ホームのイベントの節: 都道府県をまだ選んでいないときの説明
  ///
  /// In ja, this message translates to:
  /// **'都道府県を選ぶと、展示・観劇・ライブなどの3か月先までのイベントを、毎週入れ替えて出します。気になったものは行きたい場所に入れられます。'**
  String get eventsIntroBody;

  /// ホームのイベントの節: 閉じるボタン (7 日のあいだ出さない)
  ///
  /// In ja, this message translates to:
  /// **'あとで'**
  String get eventsIntroLater;

  /// ホームのイベントの節: 13 イベントの設定を開くボタン
  ///
  /// In ja, this message translates to:
  /// **'はじめる'**
  String get eventsIntroStart;

  /// イベントの行とシート: 行きたい場所に入れるボタン
  ///
  /// In ja, this message translates to:
  /// **'行きたい'**
  String get eventsSave;

  /// イベントを行きたい場所に入れたあとの知らせ
  ///
  /// In ja, this message translates to:
  /// **'行きたいに入れました'**
  String get eventsSaved;

  /// イベントの行: もう行きたい場所に入れてあるとき、ボタンの代わりに出す
  ///
  /// In ja, this message translates to:
  /// **'入れました'**
  String get eventsSavedLabel;

  /// イベントを行きたい場所に入れられなかったとき
  ///
  /// In ja, this message translates to:
  /// **'入れられませんでした。通信できる場所で、もう一度試してください。'**
  String get eventsSaveFailed;

  /// イベントの会期の終わり (例: 12月21日まで)。行きたい場所に入れたイベントにも出す
  ///
  /// In ja, this message translates to:
  /// **'{date}まで'**
  String eventsUntil(String date);

  /// イベントの行: 今週末 (残りの土日のどちらか) に開いているものに付ける札
  ///
  /// In ja, this message translates to:
  /// **'今週末'**
  String get eventsThisWeekend;

  /// 12 イベントの一覧: 選んだ月に 1 件もないとき
  ///
  /// In ja, this message translates to:
  /// **'この月のイベントは、まだ見つかっていません。一覧は毎週入れ替わります。'**
  String get eventsEmptyMonth;

  /// 12 イベントの一覧: 開催月の切り替えの読み上げ
  ///
  /// In ja, this message translates to:
  /// **'開催月'**
  String get eventsMonthsLabel;

  /// 1 日だけのイベント (例: 12月12日(土)だけ)
  ///
  /// In ja, this message translates to:
  /// **'{date}だけ'**
  String eventsOnly(String date);

  /// イベントの行: きのうか今日、一覧に入ったもの
  ///
  /// In ja, this message translates to:
  /// **'新着'**
  String get eventsNew;

  /// 12 イベントの一覧: 1 件もないとき
  ///
  /// In ja, this message translates to:
  /// **'いまは出せるイベントがありません。一覧は毎週入れ替わります。'**
  String get eventsEmpty;

  /// 12 イベントの一覧: 読み込めなかったとき
  ///
  /// In ja, this message translates to:
  /// **'イベントを読み込めませんでした。通信できる場所で、もう一度試してください。'**
  String get eventsLoadFailed;

  /// イベントのシート: 会期の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'会期'**
  String get eventsPeriod;

  /// イベントのシート・まだ始まっていないイベントの行: 会期 (例: 11月1日(土)〜12月21日(日))
  ///
  /// In ja, this message translates to:
  /// **'{start}〜{end}'**
  String eventsPeriodRange(String start, String end);

  /// イベントのシート: 会期の中の休みの日の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'休み'**
  String get eventsClosed;

  /// イベントのシート: 開いている時間の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'時間'**
  String get eventsHours;

  /// イベントのシート: 料金の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'料金'**
  String get eventsPrice;

  /// イベントのシート: 予約の要否の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'予約'**
  String get eventsReservation;

  /// イベントのシート: 予約が要るとき
  ///
  /// In ja, this message translates to:
  /// **'要予約'**
  String get eventsReservationRequired;

  /// イベントのシート: 予約が要らないとき
  ///
  /// In ja, this message translates to:
  /// **'予約なしで入れます'**
  String get eventsReservationNotRequired;

  /// イベントのシート: 会場の行の見出し
  ///
  /// In ja, this message translates to:
  /// **'会場'**
  String get eventsVenue;

  /// イベントのシート: 公式のページを開くボタン
  ///
  /// In ja, this message translates to:
  /// **'公式ページを開く'**
  String get eventsOpenOfficial;

  /// 13 イベントの設定: 都道府県の節の見出し
  ///
  /// In ja, this message translates to:
  /// **'都道府県'**
  String get eventsRegion;

  /// 13 イベントの設定: 都道府県の説明
  ///
  /// In ja, this message translates to:
  /// **'ふたりで1つです。相手が変えても変わります。'**
  String get eventsRegionNote;

  /// 13 イベントの設定: 選べる都道府県が少ないことの説明
  ///
  /// In ja, this message translates to:
  /// **'ほかの都道府県は、イベントが集まりしだい選べるようになります。'**
  String get eventsRegionMore;

  /// 13 イベントの設定: 受け取らない選択肢
  ///
  /// In ja, this message translates to:
  /// **'受け取らない'**
  String get eventsRegionOff;

  /// 設定の「イベント」の行: 受け取っていないとき
  ///
  /// In ja, this message translates to:
  /// **'オフ'**
  String get eventsOff;

  /// 13 イベントの設定: 都道府県を変えたあとの知らせ
  ///
  /// In ja, this message translates to:
  /// **'設定を保存しました'**
  String get eventsRegionSaved;

  /// 13 イベントの設定: 都道府県を変えられなかったとき
  ///
  /// In ja, this message translates to:
  /// **'保存できませんでした。通信できる場所で、もう一度試してください。'**
  String get eventsRegionSaveFailed;

  /// 13 イベントの設定: 選べる都道府県を読み込めなかったとき
  ///
  /// In ja, this message translates to:
  /// **'都道府県を読み込めませんでした。通信できる場所で、もう一度試してください。'**
  String get eventsRegionsLoadFailed;

  /// イベントのジャンル: 展示
  ///
  /// In ja, this message translates to:
  /// **'展示'**
  String get eventGenreArt;

  /// イベントのジャンル: 自然・公園
  ///
  /// In ja, this message translates to:
  /// **'自然・公園'**
  String get eventGenreNature;

  /// イベントのジャンル: 買い物 (マルシェなど)
  ///
  /// In ja, this message translates to:
  /// **'買い物'**
  String get eventGenreShopping;

  /// イベントのジャンル: 体験
  ///
  /// In ja, this message translates to:
  /// **'体験'**
  String get eventGenreWorkshop;

  /// イベントのジャンル: ライブ・コンサート (2026-12-11 に「音楽・ライブ」から。劇場の公演は観劇)
  ///
  /// In ja, this message translates to:
  /// **'ライブ・コンサート'**
  String get eventGenreMusic;

  /// イベントのジャンル: 観劇 (演劇・ミュージカル・バレエ・歌舞伎・能・落語など)
  ///
  /// In ja, this message translates to:
  /// **'観劇'**
  String get eventGenreStage;

  /// イベントのジャンル: 祭り・マルシェ (広場の催し・縁日・マーケット)
  ///
  /// In ja, this message translates to:
  /// **'祭り・マルシェ'**
  String get eventGenreFestival;

  /// イベントのジャンル: スポーツ観戦
  ///
  /// In ja, this message translates to:
  /// **'スポーツ観戦'**
  String get eventGenreSports;

  /// イベントのジャンル: カフェ
  ///
  /// In ja, this message translates to:
  /// **'カフェ'**
  String get eventGenreCafe;

  /// イベントのジャンル: ご飯
  ///
  /// In ja, this message translates to:
  /// **'ご飯'**
  String get eventGenreFood;

  /// 行きたい場所: イベントから入れた場所の会期が過ぎたとき (「すべて」と詳しい画面に出す)
  ///
  /// In ja, this message translates to:
  /// **'会期終了'**
  String get placeEventEnded;

  /// 設定の「通知」: 木曜の夜の今週末のイベントの通知
  ///
  /// In ja, this message translates to:
  /// **'今週末のイベント'**
  String get notificationsCategoryWeekendEvents;

  /// 設定の「通知」: 今週末のイベントの通知の説明
  ///
  /// In ja, this message translates to:
  /// **'木曜の20時に、今週末に開いているイベントの数を知らせます。'**
  String get notificationsCategoryWeekendEventsDetail;

  /// 使い方: イベントの節の見出し
  ///
  /// In ja, this message translates to:
  /// **'イベント'**
  String get howToEventsTitle;

  /// 使い方: イベントの節の説明
  ///
  /// In ja, this message translates to:
  /// **'設定の「イベント」で都道府県を選ぶと、ホームにイベントが出ます。一覧は毎週入れ替わり、気になったものは行きたい場所に入れられます。'**
  String get howToEventsBody;

  /// 何日も続く予定の日付 (例: 12月27日(日)〜12月29日(火))
  ///
  /// In ja, this message translates to:
  /// **'{start}〜{end}'**
  String planDateRange(String start, String end);

  /// カレンダーの一覧の予定の行: 何日も続く予定の最後の日 (例: 12月29日(火)まで)
  ///
  /// In ja, this message translates to:
  /// **'{date}まで'**
  String planUntil(String date);

  /// 予定の日付を選ぶシートで、2 日以上を選んだときの決定のボタン
  ///
  /// In ja, this message translates to:
  /// **'この期間にする'**
  String get planRangeDone;

  /// 予定の日付を選ぶシート: 1 日だけ選んでいるときの説明 (旅行など何日も続く予定のため)
  ///
  /// In ja, this message translates to:
  /// **'別の日も押すと、期間にできます'**
  String get planRangeHint;

  /// 思い出にする画面: その日の写真の位置の近くにある行きたい場所と施設 (押すと行った場所に入る) の見出し
  ///
  /// In ja, this message translates to:
  /// **'写真を撮った近くの場所'**
  String get makeMemoryNearbyHeading;

  /// 思い出にする画面: 写真の近くの場所の札の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'{name}を行った場所に追加'**
  String makeMemoryNearbyAdd(String name);

  /// 思い出にする画面: 写真の近くの、行きたい場所にない施設の札の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'{name}を行きたい場所に保存して、行った場所に追加'**
  String makeMemoryNearbyAddNew(String name);

  /// 予定の追加のシートの下の文字のボタン。予定の取り込みの画面を開く
  ///
  /// In ja, this message translates to:
  /// **'ほかのカレンダーから取り込み'**
  String get planImportOpen;

  /// 予定の取り込みの画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'予定の取り込み'**
  String get planImportTitle;

  /// 予定の取り込みの画面のはじめの説明
  ///
  /// In ja, this message translates to:
  /// **'選んだ予定だけを、ふたりの予定に追加します。選ばなかった予定は保存しません。'**
  String get planImportIntro;

  /// 取り込み元の選択肢: 端末のカレンダー
  ///
  /// In ja, this message translates to:
  /// **'端末のカレンダー'**
  String get planImportDevice;

  /// 取り込み元の選択肢の説明: 端末のカレンダー
  ///
  /// In ja, this message translates to:
  /// **'この端末のカレンダーの予定から選びます。'**
  String get planImportDeviceHint;

  /// 取り込み元の選択肢: .ics のファイル
  ///
  /// In ja, this message translates to:
  /// **'カレンダーのファイル (.ics)'**
  String get planImportFile;

  /// 取り込み元の選択肢の説明: .ics のファイル
  ///
  /// In ja, this message translates to:
  /// **'Google カレンダーやライフベアなどから書き出した .ics のファイルを読みます。'**
  String get planImportFileHint;

  /// 予定の取り込みの一覧の上のスイッチ
  ///
  /// In ja, this message translates to:
  /// **'過ぎた予定も表示'**
  String get planImportShowPast;

  /// 予定の取り込みの一覧: 選べる予定をすべて選ぶボタン
  ///
  /// In ja, this message translates to:
  /// **'すべて選択'**
  String get planImportSelectAll;

  /// 予定の取り込みの一覧: 選んだ予定をすべて外すボタン
  ///
  /// In ja, this message translates to:
  /// **'選択を解除'**
  String get planImportSelectNone;

  /// 予定の取り込みの一覧の下のボタン
  ///
  /// In ja, this message translates to:
  /// **'{count}件を追加'**
  String planImportSubmit(int count);

  /// 予定を取り込んだあとの知らせ
  ///
  /// In ja, this message translates to:
  /// **'予定を{count}件追加しました'**
  String planImportDone(int count);

  /// 予定の取り込みの一覧に何もないとき
  ///
  /// In ja, this message translates to:
  /// **'取り込める予定がありません。'**
  String get planImportEmpty;

  /// 予定の取り込みの一覧: 同じ名前・同じ日の予定がもうあるときの札
  ///
  /// In ja, this message translates to:
  /// **'追加済み'**
  String get planImportAdded;

  /// 予定の取り込みの一覧: 長すぎて予定にできないときの札
  ///
  /// In ja, this message translates to:
  /// **'15日以上の予定は追加できません'**
  String get planImportTooLong;

  /// .ics のファイルを読めなかったとき
  ///
  /// In ja, this message translates to:
  /// **'ファイルを読めませんでした。.ics のファイルを選んでください。'**
  String get planImportFileFailed;

  /// .ics のファイルが大きすぎるとき
  ///
  /// In ja, this message translates to:
  /// **'ファイルが大きすぎます。10MBまでのファイルを選んでください。'**
  String get planImportFileTooLarge;

  /// 設定の行と、予定の同期の画面の見出し
  ///
  /// In ja, this message translates to:
  /// **'予定の同期'**
  String get planSyncTitle;

  /// 設定の予定の同期の行: 同期していないとき
  ///
  /// In ja, this message translates to:
  /// **'オフ'**
  String get planSyncOff;

  /// 設定の予定の同期の行: 同期しているカレンダーの数
  ///
  /// In ja, this message translates to:
  /// **'{count}つのカレンダー'**
  String planSyncCount(int count);

  /// 予定の同期の画面のはじめの説明
  ///
  /// In ja, this message translates to:
  /// **'選んだカレンダーの予定を、ふたりの予定に写します。元のカレンダーで追加・変更・削除すると、アプリを開いたときにふたりの予定も変わります。アプリで直しても、元のカレンダーは変わりません。'**
  String get planSyncIntro;

  /// 予定の同期の画面: カレンダーの一覧の見出し
  ///
  /// In ja, this message translates to:
  /// **'同期するカレンダー'**
  String get planSyncHeading;

  /// 予定の同期の画面: 一覧の下の説明
  ///
  /// In ja, this message translates to:
  /// **'Google カレンダーは、端末の設定で Google のアカウントを追加すると選べます。'**
  String get planSyncGoogleHint;

  /// 予定の同期の画面: 許可がないとき
  ///
  /// In ja, this message translates to:
  /// **'カレンダーへのアクセスが許可されていません。端末の設定で許可すると、カレンダーを選べます。'**
  String get planSyncDenied;

  /// 予定の詳細: 同期している予定のとき (同期した端末だけ)
  ///
  /// In ja, this message translates to:
  /// **'端末のカレンダーと同期しています。元のカレンダーで直すと、この予定も変わります。'**
  String get planSyncDetailNote;

  /// 写真を選んでいるときの見出し
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を選択'**
  String memoryPhotosSelectedCount(int count);

  /// 写真を選んでいるとき、全部を選ぶボタン
  ///
  /// In ja, this message translates to:
  /// **'すべて選択'**
  String get memoryPhotosSelectAll;

  /// 写真を全部選んでいるとき、全部を外すボタン
  ///
  /// In ja, this message translates to:
  /// **'選択を解除'**
  String get memoryPhotosDeselectAll;

  /// 写真を選んでいるときの左上の ×
  ///
  /// In ja, this message translates to:
  /// **'選択をやめる'**
  String get memoryPhotosEndSelectTooltip;

  /// 写真を選んでいるときの下のバー: 端末に保存
  ///
  /// In ja, this message translates to:
  /// **'端末に保存'**
  String get memoryPhotosSave;

  /// 写真を選んでいるときの下のバー: 共有シートで送る
  ///
  /// In ja, this message translates to:
  /// **'共有'**
  String get memoryPhotosShare;

  /// 写真を大きく見る画面の右上: 見ている 1 枚を共有
  ///
  /// In ja, this message translates to:
  /// **'写真を共有'**
  String get memorySharePhotoTooltip;

  /// 写真をまとめて保存しているときの進み具合
  ///
  /// In ja, this message translates to:
  /// **'保存中 {done} / {count}'**
  String memoryPhotosSaving(int done, int count);

  /// 写真を共有する前に取ってきているときの進み具合
  ///
  /// In ja, this message translates to:
  /// **'準備中 {done} / {count}'**
  String memoryPhotosPreparing(int done, int count);

  /// 写真をまとめて端末に保存し終えた知らせ。{date} は思い出の日付
  ///
  /// In ja, this message translates to:
  /// **'{date}の写真として、{count}枚を端末に保存しました'**
  String memoryPhotosSavedCount(String date, int count);

  /// 写真をまとめて保存し、一部が保存できなかった知らせ
  ///
  /// In ja, this message translates to:
  /// **'{saved}枚を端末に保存しました。{failed}枚は保存できませんでした。'**
  String memoryPhotosSavedPartly(int saved, int failed);

  /// 共有する写真を 1 枚も取ってこられなかった
  ///
  /// In ja, this message translates to:
  /// **'写真を開けませんでした。通信できる場所で、もう一度試してください。'**
  String get memoryPhotosOpenFailed;

  /// 選んだ写真を削除する確認の見出し (説明は memoryDeleteConfirm)
  ///
  /// In ja, this message translates to:
  /// **'{count}枚の写真を削除しますか？'**
  String memoryPhotosDeleteTitle(int count);

  /// 思い出の写真を削除する確認の説明 (1 枚でも何枚でも同じ)
  ///
  /// In ja, this message translates to:
  /// **'ふたりの思い出から消え、元に戻せません。端末に保存した写真は残ります。'**
  String get memoryPhotosDeleteBody;

  /// 共有するとき、取ってこられなかった写真を飛ばした知らせ
  ///
  /// In ja, this message translates to:
  /// **'{count}枚は開けなかったため、共有していません。'**
  String memoryPhotosShareSkipped(int count);

  /// 引っ張って更新が終わったときに、VoiceOver・TalkBack で読み上げる (画面には出さない)
  ///
  /// In ja, this message translates to:
  /// **'更新しました'**
  String get refreshDone;

  /// 画面を引っ張って更新したとき、サーバーに届かなかった
  ///
  /// In ja, this message translates to:
  /// **'インターネットにつながっていません。つながったら、自動で最新になります。'**
  String get refreshOffline;

  /// 思い出の写真が上限に達していて、もう足せないときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真は1つの思い出に{max}枚までです。'**
  String memoryPhotosFull(int max);

  /// 選んだ写真が多すぎて、上限までだけ足したときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'写真は1つの思い出に{max}枚までです。{count}枚を追加しました。'**
  String memoryPhotosTrimmed(int max, int count);

  /// 思い出の写真を送っている進み具合 (送った枚数 / 送る枚数)
  ///
  /// In ja, this message translates to:
  /// **'写真を送っています {done} / {total}'**
  String memoryPhotosSending(int done, int total);

  /// 思い出の写真の一部を、まだ送れていないときの説明
  ///
  /// In ja, this message translates to:
  /// **'インターネットにつながっていないため、{count}枚の写真をまだ送れていません。つながったら、自動で送ります。'**
  String memoryPhotosStalled(int count);

  /// 予定の詳細: だれが予定を入れたか (名前か「自分」)
  ///
  /// In ja, this message translates to:
  /// **'{name}が追加'**
  String planAddedBy(String name);

  /// 予定の詳細: この予定から作った思い出の見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出'**
  String get planDetailMemory;

  /// 予定の詳細: 予定が始まったあとの、思い出にするカードの見出し
  ///
  /// In ja, this message translates to:
  /// **'思い出にする？'**
  String get planDetailMakeMemoryTitle;

  /// 予定の詳細: 思い出にするカードの説明
  ///
  /// In ja, this message translates to:
  /// **'その日の写真を、ふたりの思い出に残せます。'**
  String get planDetailMakeMemoryBody;

  /// 予定の詳細: 「行かなかった」を押した予定であること
  ///
  /// In ja, this message translates to:
  /// **'行かなかった予定'**
  String get planDetailSkipped;

  /// 予定の詳細: 行く場所も住所もない予定に、行く場所を足すボタン
  ///
  /// In ja, this message translates to:
  /// **'行く場所を追加'**
  String get planDetailAddPlace;

  /// 思い出の写真を選んでいるときの、下のバーの主なボタン。選んだ枚数を端末の写真ライブラリに保存する
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を端末に保存'**
  String memoryPhotosSaveCount(int count);

  /// 思い出の写真を選んでいるときに、一覧の上に出す説明
  ///
  /// In ja, this message translates to:
  /// **'写真を押すと、選んだり外したりできます。'**
  String get memoryPhotosSelectHint;

  /// 選んだ写真を縮めて思い出に入れているあいだ (写真がまだ並んでいない)
  ///
  /// In ja, this message translates to:
  /// **'写真を準備しています'**
  String get memoryPhotosImporting;

  /// 足した写真を全部送り終わったときの知らせ (3 秒で消える)
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を送りました'**
  String memoryPhotosSent(int count);

  /// 消した写真のことを、サーバーに伝えているあいだ
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を削除しています'**
  String memoryPhotosDeleting(int count);

  /// 消した写真のことが、サーバーに届いたときの知らせ (3 秒で消える)
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を削除しました'**
  String memoryPhotosDeleted(int count);

  /// 消したことが、しばらくサーバーに届かないとき (圏外など)
  ///
  /// In ja, this message translates to:
  /// **'{count}枚を削除しました。インターネットにつながったら、相手の端末からも消えます。'**
  String memoryPhotosDeleteStalled(int count);

  /// まだ相手に届いていない写真の読み上げ。label は「写真 3/30」など
  ///
  /// In ja, this message translates to:
  /// **'{label}、送っています'**
  String memoryPhotoUnsent(String label);

  /// ホームから思い出に写真を足したときの知らせ
  ///
  /// In ja, this message translates to:
  /// **'「{title}」に{count}枚を追加しました'**
  String memoryPhotosAdded(String title, int count);

  /// 写真を足した知らせのボタン。押すと思い出の詳細を開く
  ///
  /// In ja, this message translates to:
  /// **'見る'**
  String get memoryPhotosAddedView;

  /// おでかけの記録の画面の見出しと、入口の題
  ///
  /// In ja, this message translates to:
  /// **'おでかけの記録'**
  String get recordTitle;

  /// おでかけの記録: 年で分けずに、これまでのすべてを見る
  ///
  /// In ja, this message translates to:
  /// **'これまで'**
  String get recordAllYears;

  /// おでかけの記録: 年の切り替え
  ///
  /// In ja, this message translates to:
  /// **'{year}年'**
  String recordYear(int year);

  /// おでかけの記録: おでかけの回数の数字のラベル
  ///
  /// In ja, this message translates to:
  /// **'おでかけ'**
  String get recordOutingsLabel;

  /// おでかけの記録: おでかけした日の数の数字のラベル
  ///
  /// In ja, this message translates to:
  /// **'日数'**
  String get recordDaysLabel;

  /// おでかけの記録: 思い出の写真の枚数の数字のラベル
  ///
  /// In ja, this message translates to:
  /// **'写真'**
  String get recordPhotosLabel;

  /// おでかけの記録: 数字の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'{label} {count}'**
  String recordStatSemantics(String label, int count);

  /// おでかけの記録: 何を数えているかの説明
  ///
  /// In ja, this message translates to:
  /// **'思い出と、日付が過ぎた予定を数えます。「行かなかった」にした予定は数えません。'**
  String get recordHowCounted;

  /// おでかけの記録: 都道府県の地図の見出し
  ///
  /// In ja, this message translates to:
  /// **'行った都道府県'**
  String get recordPrefecturesTitle;

  /// おでかけの記録: 都道府県の地図の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'47都道府県のうち{count}に行きました'**
  String recordPrefecturesSemantics(int count);

  /// おでかけの記録: 地図の凡例 (行った都道府県)
  ///
  /// In ja, this message translates to:
  /// **'行った'**
  String get recordLegendVisited;

  /// おでかけの記録: 地図の凡例 (その年にはじめて行った都道府県)
  ///
  /// In ja, this message translates to:
  /// **'{year}年にはじめて'**
  String recordLegendNew(int year);

  /// おでかけの記録: 市区町村の一覧の見出し
  ///
  /// In ja, this message translates to:
  /// **'行った市区町村'**
  String get recordCitiesTitle;

  /// おでかけの記録: 都道府県ごとの市区町村の数
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}か所}}'**
  String recordCityCount(int count);

  /// おでかけの記録: その年にはじめて行った都道府県の札
  ///
  /// In ja, this message translates to:
  /// **'はじめて'**
  String get recordNewBadge;

  /// おでかけの記録: 行った場所に地域がないとき
  ///
  /// In ja, this message translates to:
  /// **'地域の分かる場所に行ったおでかけがまだありません。行きたい場所の位置を地図で決めると、都道府県と市区町村が入ります。'**
  String get recordAreasEmpty;

  /// おでかけの記録: 月ごとの回数の見出し
  ///
  /// In ja, this message translates to:
  /// **'月ごとのおでかけ'**
  String get recordMonthsTitle;

  /// おでかけの記録: 月ごとの棒の読み上げ
  ///
  /// In ja, this message translates to:
  /// **'{month}月 {count}回'**
  String recordMonthSemantics(int month, int count);

  /// おでかけの記録: タグごとの回数の見出し
  ///
  /// In ja, this message translates to:
  /// **'行った場所の種類'**
  String get recordTagsTitle;

  /// おでかけの記録: 回数
  ///
  /// In ja, this message translates to:
  /// **'{count, plural, other{{count}回}}'**
  String recordTimes(int count);

  /// おでかけの記録: 最初のおでかけ
  ///
  /// In ja, this message translates to:
  /// **'最初のおでかけ'**
  String get recordFirstOuting;

  /// おでかけの記録: 最後のおでかけ
  ///
  /// In ja, this message translates to:
  /// **'最後のおでかけ'**
  String get recordLastOuting;

  /// おでかけの記録: 写真がいちばん多い思い出
  ///
  /// In ja, this message translates to:
  /// **'写真がいちばん多い思い出'**
  String get recordMostPhotos;

  /// おでかけの記録: おでかけがないときの見出し
  ///
  /// In ja, this message translates to:
  /// **'まだおでかけの記録はありません。'**
  String get recordEmpty;

  /// おでかけの記録: おでかけがないときの説明
  ///
  /// In ja, this message translates to:
  /// **'予定の日付が過ぎるか、思い出を残すと、ここで数えます。'**
  String get recordEmptyHint;

  /// 思い出のタブ: おでかけの記録の入口の補足
  ///
  /// In ja, this message translates to:
  /// **'都道府県{prefectures}・市区町村{cities}'**
  String recordEntrySummary(int prefectures, int cities);

  /// ホーム・思い出のタブ: 年の記録の入口の題
  ///
  /// In ja, this message translates to:
  /// **'{year}年の記録'**
  String recordYearTitle(int year);

  /// ホーム: 年の記録の補足
  ///
  /// In ja, this message translates to:
  /// **'おでかけ{outings}回・都道府県{prefectures}'**
  String recordYearSummary(int outings, int prefectures);

  /// 記録の記入欄: おでかけの回数
  ///
  /// In ja, this message translates to:
  /// **'おでかけ{count}回'**
  String recordOutingTotal(int count);

  /// 記録の記入欄: おでかけした日数
  ///
  /// In ja, this message translates to:
  /// **'{count}日間'**
  String recordDayTotal(int count);

  /// 記録の記入欄: 写真の枚数
  ///
  /// In ja, this message translates to:
  /// **'写真{count}枚'**
  String recordPhotoTotal(int count);

  /// 記録の年暦: 月の数字
  ///
  /// In ja, this message translates to:
  /// **'{month}月'**
  String recordMonthLabel(int month);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

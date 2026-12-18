// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get browseCommonFilter => 'Filters';

  @override
  String browseCommonResultCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String browsePlaceMapMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'None of these $count places have a map location.',
      one: 'This place has no map location.',
    );
    return '$_temp0';
  }

  @override
  String get browseCommonList => 'View list';

  @override
  String get appTitle => 'Odekake Techo';

  @override
  String get appTagline =>
      'Share places you’d like to visit.\nPlan your next day off together.';

  @override
  String get loadError =>
      'Couldn\'t load your data. Try again where you have a connection.';

  @override
  String get loadRetry => 'Try again';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDeleteTooltip => 'Delete';

  @override
  String get commonConfirmDelete => 'Delete';

  @override
  String get commonSave => 'Save';

  @override
  String get commonEditTooltip => 'Edit';

  @override
  String get listSeparator => ' · ';

  @override
  String dateWithRelative(String date, String relative) {
    return '$date · $relative';
  }

  @override
  String get relativeToday => 'Today';

  @override
  String get relativeTomorrow => 'Tomorrow';

  @override
  String relativeInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count days',
      one: 'In 1 day',
    );
    return '$_temp0';
  }

  @override
  String relativeDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String anniversaryMonthly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-month anniversary',
      one: '1-month anniversary',
    );
    return '$_temp0';
  }

  @override
  String anniversaryYearly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count-year anniversary',
      one: '1-year anniversary',
    );
    return '$_temp0';
  }

  @override
  String anniversaryHundredDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Day $count',
    );
    return '$_temp0';
  }

  @override
  String get placeTagFood => 'Food';

  @override
  String get placeTagShop => 'Shops';

  @override
  String get placeTagSightseeing => 'Sightseeing';

  @override
  String get placeTagNature => 'Nature';

  @override
  String get placeTagTrip => 'Trips';

  @override
  String get tabHome => 'Home';

  @override
  String get tabCalendar => 'Calendar';

  @override
  String get tabPlaces => 'Places';

  @override
  String get tabMemories => 'Memories';

  @override
  String get addPlanTooltip => 'Add plan';

  @override
  String get savePlaceButton => 'Save';

  @override
  String get addMemoryTooltip => 'Add memory';

  @override
  String get homeNextPlanHeading => 'Next outing';

  @override
  String homeMakeMemoryPrompt(String title) {
    return 'Turn \"$title\" into a memory?';
  }

  @override
  String homeOnThisDay(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years ago today',
      one: '1 year ago today',
    );
    return '$_temp0';
  }

  @override
  String get inviteTitle => 'Invite your partner';

  @override
  String get inviteSendLine => 'Send via LINE';

  @override
  String get inviteCopy => 'Copy';

  @override
  String get inviteCopied => 'Invitation copied';

  @override
  String get inviteServerNote =>
      'Your partner can join once the app is connected to the server.';

  @override
  String get inviteLifetime => 'Valid for 24 hours after it is issued';

  @override
  String get inviteExpired => 'This invite code has expired. Issue a new one.';

  @override
  String get inviteReissue => 'New code';

  @override
  String get inviteReissued => 'Issued a new invite code';

  @override
  String inviteMessage(String code) {
    return 'Let\'s save places we want to go together in Odekake Techo. Invite code (with photo key): $code';
  }

  @override
  String get calendarPrevMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarAddPlanLabel => 'Plan name';

  @override
  String get calendarAddPlanSubmit => 'Add';

  @override
  String get calendarNoPlans => 'No plans';

  @override
  String get calendarLegendPlan => 'Your plans';

  @override
  String get calendarLegendSpecial => 'Anniversary';

  @override
  String get calendarBirthday => 'Birthday';

  @override
  String get calendarOpenMemoryTooltip => 'Open memory';

  @override
  String get calendarLegendBusy => 'Busy';

  @override
  String get calendarToday => 'Today';

  @override
  String get calendarMakeMemoryTooltip => 'Make a memory';

  @override
  String calendarDeletePlanTitle(String title) {
    return 'Delete the plan \"$title\"?';
  }

  @override
  String get calendarDeletePlanConfirm =>
      'It will also disappear from your partner\'s calendar. This can\'t be undone.';

  @override
  String get makeMemoryTitle => 'Make a memory';

  @override
  String get makeMemoryTitleLabel => 'Title';

  @override
  String get makeMemoryPhotosHeading => 'Photos to keep';

  @override
  String get makeMemoryRemovePhoto => 'Remove';

  @override
  String get makeMemoryPhotosHint => 'Only the photos you pick are saved.';

  @override
  String get makeMemorySave => 'Save memory';

  @override
  String get placesEmptyTitle => 'No places yet.';

  @override
  String get placesEmptyBody =>
      'Share places you find on Instagram or Google Maps, and they show up here.';

  @override
  String get placesEmptySave => 'Save a place';

  @override
  String get savePlaceNewTitle => 'Save a place';

  @override
  String get savePlaceEditTitle => 'Edit place';

  @override
  String get savePlaceNameLabel => 'Name (shop or place)';

  @override
  String get savePlaceTagLabel => 'Tag';

  @override
  String get savePlaceUrlLabel => 'URL';

  @override
  String get savePlaceUrlHint => 'A link from Instagram, Google Maps, etc.';

  @override
  String get savePlaceReadingUrl => 'Reading the name from the URL…';

  @override
  String get savePlaceReadUrlFailed =>
      'Couldn\'t read the name. Please type it in.';

  @override
  String get savePlaceLocationLabel => 'Location on the map';

  @override
  String get savePlaceLocationUnset => 'Pick on the map';

  @override
  String get savePlaceLocationSet => 'View selected location';

  @override
  String get savePlaceLocationThisPlace => 'this place';

  @override
  String get placeDeleted => 'This place was deleted';

  @override
  String get placePartnerFallback => 'Partner';

  @override
  String placeDeleteTitle(String name) {
    return 'Delete \"$name\" from your places?';
  }

  @override
  String get placeDeleteConfirm =>
      'It will also disappear from your partner\'s list. This can\'t be undone.';

  @override
  String placeDeleteConfirmPlan(String date) {
    return 'It will also disappear from your partner\'s list. This can\'t be undone. Your plan on $date stays.';
  }

  @override
  String placeDeleteConfirmPlans(int count) {
    return 'It will also disappear from your partner\'s list. This can\'t be undone. The $count plans with this place stay.';
  }

  @override
  String get placeAddressHeading => 'Location';

  @override
  String get placeOpenMap => 'Open in Maps';

  @override
  String get placeRoute => 'Directions';

  @override
  String get planDetailPlaces => 'Places';

  @override
  String get planDeleted => 'This plan was deleted';

  @override
  String get placeOpenSource => 'Open source link';

  @override
  String get placeSchedule => 'Go on this day';

  @override
  String get datePickTitle => 'When to go?';

  @override
  String get datePickFreeDays => 'Free days';

  @override
  String get datePickOther => 'Pick another day';

  @override
  String datePickScheduled(String date, String name) {
    return 'Planned \"$name\" for $date';
  }

  @override
  String get memoriesFirstHint => 'Keep your outings, with photos.';

  @override
  String get memoriesEmpty => 'No memories yet.';

  @override
  String memoriesPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get memoriesAddPhotoTooltip => 'Add photos';

  @override
  String get memoryDeleted => 'This memory was deleted';

  @override
  String memoryDeleteTitle(String title) {
    return 'Delete the memory \"$title\" and its photos?';
  }

  @override
  String get memoryDeleteConfirm =>
      'It will also disappear for your partner. This can\'t be undone.';

  @override
  String get memoryPhotoDeleteTitle => 'Delete this photo?';

  @override
  String get memorySavePhotoTooltip => 'Save to device';

  @override
  String memoryPhotoSaved(String date) {
    return 'Saved to your device as a photo from $date';
  }

  @override
  String get memoryPhotoSaveDenied =>
      'Couldn\'t save the photo. Allow adding photos in your device settings.';

  @override
  String get memoryPhotoSaveFailed =>
      'Couldn\'t save the photo. Please try again.';

  @override
  String memoryPhotoCounter(int index, int count) {
    return '$index / $count';
  }

  @override
  String memoryPhotoLabel(int index, int count) {
    return 'Photo $index of $count';
  }

  @override
  String get memoryPlaceHeading => 'Place';

  @override
  String get pairingNameLabel => 'Your nickname';

  @override
  String get pairingBirthdayLabel => 'Your birthday';

  @override
  String get pairingPickBirthday => 'Pick your birthday';

  @override
  String pairingStartedOn(String date) {
    return 'Started dating: $date';
  }

  @override
  String get pairingStart => 'Get started';

  @override
  String get pairingStartHint =>
      'After you start, send the invite code to your partner.';

  @override
  String get pairingJoinHint =>
      'Paste the invite code your partner sent you, photo key included, to join their notebook.';

  @override
  String get pairingCodeLabel => 'Invite code';

  @override
  String get pairingJoinSubmit => 'Join';

  @override
  String get pairJoinServerRequired =>
      'Joining with an invite code requires the server-connected version.';

  @override
  String get pairJoinNotFound =>
      'Invite code not found. Please check it and try again.';

  @override
  String get pairJoinExpired =>
      'This invite code has expired. Ask your partner to issue a new one.';

  @override
  String get pairJoinPairFull => 'This pair already has two people.';

  @override
  String get pairJoinAlreadyPaired => 'You\'re already in a pair.';

  @override
  String get pairJoinUnavailable =>
      'Couldn\'t join. Please try again with a network connection.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGroupPair => 'You two';

  @override
  String get settingsGroupApp => 'Account & help';

  @override
  String get settingsMyName => 'Your nickname';

  @override
  String get settingsMyBirthday => 'Your birthday';

  @override
  String get settingsBirthdayUnset => 'Not set';

  @override
  String get settingsStartedOnUnset => 'Not set';

  @override
  String get settingsStartedOn => 'Day you started dating';

  @override
  String get settingsUnpaired => 'This pair has been dissolved';

  @override
  String settingsUnpairedOn(String date) {
    return 'Dissolved on $date';
  }

  @override
  String get settingsUnpair => 'Dissolve pair';

  @override
  String get appLockTitle => 'App lock (Face ID, fingerprint, etc.)';

  @override
  String get appLockSubtitle =>
      'Asks you to verify it\'s you when opening the app and after 30 seconds or more in other apps. Applies to this device only.';

  @override
  String get appLockEnabled => 'App lock turned on';

  @override
  String get appLockEnableFailed =>
      'Couldn\'t verify it\'s you, so app lock stays off';

  @override
  String get appLockUnavailableTitle => 'App lock isn\'t available';

  @override
  String get appLockUnavailableBody =>
      'This device has no screen lock such as Face ID, fingerprint, or a passcode. Set one up in your device settings, then turn this on again.';

  @override
  String get appLockEnableReason => 'Verify it\'s you to turn on app lock';

  @override
  String get appLockUnlockReason => 'Unlock Odekake Techo';

  @override
  String get lockScreenLocked => 'Locked';

  @override
  String get lockScreenUnlock => 'Unlock';

  @override
  String get lockScreenFailed => 'Couldn\'t unlock. Please try again.';

  @override
  String get lockScreenTurnedOff =>
      'App lock was turned off because this device has no screen lock';

  @override
  String get unpairTitle => 'Dissolve pair';

  @override
  String get unpairIntro => 'If you dissolve the pair:';

  @override
  String get unpairConsequenceSharing => 'Sharing stops';

  @override
  String get unpairConsequenceSharingDetail =>
      '\"1 year ago today\" and \"Turn into a memory?\" will no longer appear.';

  @override
  String get unpairConsequenceNoApproval => 'This can\'t be undone';

  @override
  String get unpairConsequenceNoApprovalDetail =>
      'You can\'t come back to this pair later. Your partner\'s approval isn\'t needed.';

  @override
  String unpairConsequenceDeletion(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Everything is deleted after $days days',
      one: 'Everything is deleted after 1 day',
    );
    return '$_temp0';
  }

  @override
  String get unpairConsequenceDeletionDetail =>
      'All of your shared places, plans, memories, and photos.';

  @override
  String get unpairConsequenceExport => 'You can export until then';

  @override
  String get unpairConsequenceExportDetail =>
      'The places, plans, memories, and photos you created. You can\'t export your partner\'s.';

  @override
  String get unpairConfirmTitle => 'Dissolve the pair?';

  @override
  String get unpairConfirmBody => 'This can\'t be undone.';

  @override
  String get unpairConfirmSubmit => 'Dissolve';

  @override
  String get unpairSubmit => 'Dissolve pair';

  @override
  String get unpairedTitle => 'Pair dissolved';

  @override
  String unpairedDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String get unpairedDeletingSoon => 'Deleting soon';

  @override
  String unpairedBody(String date) {
    return 'On $date, all of your shared places, plans, memories, and photos will be deleted. Until then, you can export what you created.';
  }

  @override
  String get unpairedExport => 'Export my posts';

  @override
  String get unpairedStartOver => 'Start over';

  @override
  String get unpairedStartOverConfirm =>
      'All places, plans, memories, and photos on this device will be deleted and you\'ll start over. Posts you haven\'t exported can\'t be recovered.';

  @override
  String exportMissingPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Couldn\'t download $count photos. Please export again with a network connection',
      one: 'Couldn\'t download 1 photo. Please export again with a network connection',
    );
    return '$_temp0';
  }

  @override
  String get saveFailed => 'Couldn\'t save. Please try again';

  @override
  String get exportFailed => 'Couldn\'t export. Please try again';

  @override
  String get placesShowMap => 'Show map';

  @override
  String get placesShowList => 'Show list';

  @override
  String placesMapUnplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count places aren\'t on the map yet. Use \"Set location on map\" on the place\'s page',
      one: '1 place isn\'t on the map yet. Use \"Set location on map\" on the place\'s page',
    );
    return '$_temp0';
  }

  @override
  String get placeSetLocation => 'Set location on map';

  @override
  String get placeChangeLocation => 'Change location';

  @override
  String get mapPickTitle => 'Set location on map';

  @override
  String mapPickHint(String name) {
    return 'Tap the map where \"$name\" is';
  }

  @override
  String get mapPickSave => 'Use this location';

  @override
  String get mapPickClear => 'Remove location';

  @override
  String get calendarSyncTitle => 'Use calendar events to suggest free days';

  @override
  String get calendarSyncSubtitle =>
      'Only the days you have plans are shared with your partner. Event names and times are never sent.';

  @override
  String get calendarSyncDenied => 'Calendar access isn\'t allowed';

  @override
  String get calendarSyncOpenSettings => 'Open Settings';

  @override
  String get calendarPickTitle => 'Calendars to read';

  @override
  String get calendarPickHint =>
      'Days with events in the checked calendars count as busy';

  @override
  String get calendarPickFailed =>
      'Couldn\'t read your calendars. Wait a moment and open this again.';

  @override
  String get datePickUsesCalendars =>
      'Days with events in your calendars are left out';

  @override
  String get accountTitle => 'Account';

  @override
  String get accountSettingsTile => 'Account';

  @override
  String get accountSignedInBody =>
      'You\'re signed in with this account. If you reinstall the app or change phones, sign in with the same account to get your data back.';

  @override
  String get signInBody =>
      'Your shared notebook is saved to your account. If you change phones, sign in with the same account to get it back.';

  @override
  String get accountContinueWithApple => 'Continue with Apple';

  @override
  String get accountContinueWithGoogle => 'Continue with Google';

  @override
  String get accountOtherProvider =>
      'This email address is already used with the other sign-in option. Try again with the one you used before (Apple or Google).';

  @override
  String get accountSignInFailed =>
      'Couldn\'t sign in. Check your connection and try again.';

  @override
  String specialDayBirthdayLabel(String name) {
    return '$name\'s birthday';
  }

  @override
  String specialDayBirthdayAgeLabel(String name, int age) {
    return '$name\'s birthday (turns $age)';
  }

  @override
  String specialDayYearsLabel(String title, int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years',
      one: '1 year',
    );
    return '$title ($_temp0)';
  }

  @override
  String get homeBirthdayPromptTitle => 'Add your birthday?';

  @override
  String get homeBirthdayPromptBody =>
      'Once added, it shows on the calendar and here as it gets close. Shared only with your partner.';

  @override
  String get homeBirthdayPromptAction => 'Add';

  @override
  String get homeBirthdayPromptLater => 'Later';

  @override
  String question(String id) {
    String _temp0 = intl.Intl.selectLogic(id, {
      'q001': 'What place do you remember most from a childhood trip?',
      'q002': 'What\'s your ideal breakfast on a day off?',
      'q003': 'Which restaurant or shop would you like to go back to?',
      'q004': 'What do you always do when you travel?',
      'q005': 'Where would you like to stay someday?',
      'q006': 'Where do you feel like going on a rainy day?',
      'q007': 'If you could choose your last dinner, what would it be?',
      'q008': 'What\'s your favorite season, and what do you like to do then?',
      'q009': 'What\'s your favorite place in your hometown?',
      'q010': 'How do you spend a day off on your own?',
      'q011': 'Is there a food you don\'t like? Why?',
      'q012': 'What country or town do you want to visit at least once?',
      'q013': 'Where did you often go when you were a student?',
      'q014': 'What time do you get up on the day of an outing?',
      'q015':
          'When you travel, do you plan ahead or decide when you get there?',
      'q016': 'What\'s your favorite snack?',
      'q017': 'What\'s a place you went to recently and liked?',
      'q018': 'What food is worth going a little far for?',
      'q019': 'What did you want to be when you were a child?',
      'q020': 'Where do you want to go when you\'re tired?',
      'q021': 'What\'s the most fun outing you\'ve had so far?',
      'q022': 'Where do you want to go when summer comes?',
      'q023': 'Is there a road you\'d like to drive or walk along?',
      'q024': 'Where\'s the most relaxing spot in your home?',
      'q025': 'Where have you seen a beautiful view?',
      'q026': 'What book or movie would you recommend to someone?',
      'q027': 'What would you like to do on your birthday?',
      'q028': 'Where do you want to go when winter comes?',
      'q029': 'What food did you love as a child?',
      'q030': 'Where would you like to go together that you haven\'t mentioned yet?',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get questionTodayTitle => 'Today\'s question';

  @override
  String get questionRevealedTitle => 'Both answers';

  @override
  String get questionAnswer => 'Answer';

  @override
  String questionPartnerAnswered(String name) {
    return '$name has answered. Answer to see it.';
  }

  @override
  String questionWaitingPartner(String name) {
    return 'Waiting for $name\'s answer';
  }

  @override
  String get questionNextTomorrow => 'Next question tomorrow';

  @override
  String get questionHistory => 'Past questions';

  @override
  String get questionHistoryEmpty => 'No questions answered by both of you yet';

  @override
  String get questionAddToPlaces => 'Save as a place';

  @override
  String get questionAnswerLabel => 'Your answer';

  @override
  String get questionAnswerNote =>
      'Once you\'ve both answered, you can see each other\'s answers. You can\'t change your answer later.';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsDeniedShort => 'Off in device settings';

  @override
  String get notificationsDenied =>
      'Notifications are turned off in your device settings.';

  @override
  String get notificationsOpenSettings => 'Open settings';

  @override
  String get notificationsNotDetermined => 'Notifications are not on yet.';

  @override
  String get notificationsEnable => 'Turn on';

  @override
  String notificationsCategoryPartner(String name) {
    return '$name\'s activity';
  }

  @override
  String notificationsCategoryPartnerDetail(String name) {
    return 'When $name saves a place, adds a plan, or leaves a memory. Anything between 10 p.m. and 8 a.m. is sent together at 8 a.m.';
  }

  @override
  String get notificationsCategoryPlanReminder => 'Day before a plan';

  @override
  String get notificationsCategoryMakeMemory => 'Make a memory?';

  @override
  String get notificationsCategorySpecialDays => 'Special days and birthdays';

  @override
  String get notificationsCategoryQuestions => 'Today\'s question';

  @override
  String get notificationsCategoryOnThisDay => 'A year ago today';

  @override
  String get notificationsShowContent => 'Show details in notifications';

  @override
  String get notificationsEnabled => 'Receive notifications';

  @override
  String get notificationsEnabledDetail =>
      'When off, this device\'s registration is removed and no notifications arrive.';

  @override
  String get notificationsShowContentDetail =>
      'When off, notifications don\'t include place or plan names. They\'re never shown while app lock is on.';

  @override
  String notificationPromptTitle(String name) {
    return 'Get notified when $name saves a place?';
  }

  @override
  String get notificationPromptBody =>
      'We\'ll let you know when places, plans or memories are added. Nothing at night; it\'s sent together in the morning.';

  @override
  String get notificationPromptLater => 'Later';

  @override
  String get notificationPromptEnable => 'Turn on';

  @override
  String get makeMemoryCandidatesTitle => 'Photos from that day';

  @override
  String get makeMemoryCandidatesShow => 'Show photos from that day';

  @override
  String get makeMemoryCandidatesEmpty => 'No photos from that day.';

  @override
  String get makeMemoryCandidatesAllChosen =>
      'You\'ve chosen all the photos from that day.';

  @override
  String get makeMemoryCandidatesDenied => 'Photo access isn\'t allowed.';

  @override
  String get makeMemoryCandidatesOpenSettings => 'Open settings';

  @override
  String makeMemoryCandidateLabel(int index) {
    return 'Photo $index';
  }

  @override
  String get makeMemoryPreviewTooltip => 'View larger';

  @override
  String get makeMemoryPreviewAdd => 'Add to photos to keep';

  @override
  String get makeMemoryPickPhotos => 'Choose photos';

  @override
  String get makeMemoryPickOtherPhotos => 'Choose other photos';

  @override
  String get memoriesYearAll => 'All';

  @override
  String memoriesYear(int year) {
    return '$year';
  }

  @override
  String get memoriesViewTimeline => 'Timeline';

  @override
  String get memoriesShowTimeline => 'View timeline';

  @override
  String get memoriesViewAlbum => 'Album';

  @override
  String get memoriesViewMap => 'Map';

  @override
  String get memoriesAlbumEmpty => 'No memories with photos yet.';

  @override
  String memoriesMapUnplaced(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count memories have no location to show on the map. Edit them and choose a place to show them.',
      one: '1 memory has no location to show on the map. Edit it and choose a place to show it.',
    );
    return '$_temp0';
  }

  @override
  String memoriesPinTitle(String name, int count) {
    return '$name ($count)';
  }

  @override
  String memoriesAtPlace(String name) {
    return 'Memories at $name';
  }

  @override
  String memoriesAlbumPhotoLabel(String title, String date) {
    return '$title, $date';
  }

  @override
  String homePartnerNewsTitle(String name) {
    return 'From $name';
  }

  @override
  String homePartnerNewsPlace(String relative) {
    return 'Saved ($relative)';
  }

  @override
  String homePartnerNewsMemory(String relative) {
    return 'Saved a memory ($relative)';
  }

  @override
  String get pairJoinTooManyAttempts =>
      'Too many failed attempts. Please wait about an hour and try again.';

  @override
  String get accountSignOutTile => 'Sign out';

  @override
  String get accountSignOutTitle => 'Sign out';

  @override
  String get accountSignOutBody =>
      'Your data isn\'t deleted when you sign out. Sign in with the same account to pick up where you left off.';

  @override
  String get accountSignOutSubmit => 'Sign out';

  @override
  String get accountDeleteTile => 'Delete account';

  @override
  String get deleteAccountTitle => 'Delete account';

  @override
  String get deleteAccountIntro => 'If you delete your account:';

  @override
  String get deleteAccountConsequenceUnpair => 'Your pair is dissolved';

  @override
  String get deleteAccountConsequenceUnpairDetail =>
      'Sharing with your partner stops. Your partner\'s approval isn\'t needed.';

  @override
  String get deleteAccountConsequenceMine =>
      'Your posts are deleted right away';

  @override
  String get deleteAccountConsequenceMineDetail =>
      'The places, plans, memories and photos, special days, and answers you created. They also disappear from your partner\'s app.';

  @override
  String deleteAccountConsequencePartner(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Your partner\'s posts are deleted after $days days',
      one: 'Your partner\'s posts are deleted after 1 day',
    );
    return '$_temp0';
  }

  @override
  String deleteAccountConsequencePartnerDetail(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other:
          'They\'re kept for $days days after the pair is dissolved so your partner can export them.',
      one: 'They\'re kept for 1 day after the pair is dissolved so your partner can export them.',
    );
    return '$_temp0';
  }

  @override
  String get deleteAccountConsequenceIrreversible => 'This can\'t be undone';

  @override
  String get deleteAccountConsequenceIrreversibleDetail =>
      'Signing in again with Apple or Google won\'t bring your data back.';

  @override
  String get deleteAccountConsequenceApple =>
      'You\'ll sign in with Apple again';

  @override
  String get deleteAccountConsequenceAppleDetail =>
      'This confirms it\'s you before deleting.';

  @override
  String get deleteAccountExportHint =>
      'Save the places, plans, memories and photos you made as files. You can\'t export them after deleting.';

  @override
  String get deleteAccountBeforeHeading => 'Before you delete';

  @override
  String get deleteAccountBeforeKey => 'Changing phones? Keep your photo key';

  @override
  String get deleteAccountBeforeKeyDetail =>
      'You don\'t need to delete your account to change phones. Sign in with the same account on the new phone and enter this key to open your photos.';

  @override
  String get deleteAccountBeforePartnerPhotos => 'Save your partner\'s photos';

  @override
  String get deleteAccountBeforePartnerPhotosDetail =>
      'Your partner\'s posts are not included in the export. Open the photos you want to keep and save them to your phone.';

  @override
  String get deleteAccountSubmit => 'Delete account';

  @override
  String get deleteAccountConfirmTitle => 'Delete your account?';

  @override
  String get deleteAccountConfirmBody =>
      'Your posts are deleted right away. This can\'t be undone.';

  @override
  String get deleteAccountDeleting => 'Deleting your account';

  @override
  String get deleteAccountDone => 'Account deleted';

  @override
  String get deleteAccountFailed =>
      'Couldn\'t delete. Check your connection and try again.';

  @override
  String placeStatusPlanned(String date) {
    return 'Going on $date';
  }

  @override
  String get placeStubPlanned => 'Going';

  @override
  String get placeStubVisited => 'Visited';

  @override
  String get placeStubUndecided => 'No date';

  @override
  String get placesStatusTodo => 'Want to go';

  @override
  String get placesStatusVisited => 'Visited';

  @override
  String get placesStatusAll => 'All';

  @override
  String listTabLabel(String label, int count) {
    return '$label, $count';
  }

  @override
  String get placesNoVisited => 'No visited places yet.';

  @override
  String get placesOnlyVisited => 'You\'ve been to every place you saved.';

  @override
  String placeStatusVisited(String date) {
    return 'Visited on $date';
  }

  @override
  String get placeViewPlan => 'View plan';

  @override
  String datePickAlreadyPlanned(String date) {
    return 'This place is already planned for $date.';
  }

  @override
  String get commonUndo => 'Undo';

  @override
  String get discardTitle => 'Discard changes?';

  @override
  String get discardBody => 'What you entered won\'t be saved.';

  @override
  String get discardConfirm => 'Discard';

  @override
  String get discardKeepEditing => 'Keep editing';

  @override
  String get planAddTitle => 'New plan';

  @override
  String get planEditTitle => 'Edit plan';

  @override
  String get planDateLabel => 'Date';

  @override
  String get planPlaceLabel => 'Place';

  @override
  String get planEditTooltip => 'Edit plan';

  @override
  String get memoryEditTitle => 'Edit memory';

  @override
  String get memoryPlaceAdd => 'Add a place';

  @override
  String get memoryPlaceSeparator => ', ';

  @override
  String get memoryPlaceLabel => 'Place';

  @override
  String get pairingModeCreate => 'New notebook';

  @override
  String get pairingModeJoin => 'Join with code';

  @override
  String get savePlaceDuplicateTitle => 'Save again?';

  @override
  String savePlaceDuplicateBody(String name) {
    return '\"$name\" is already in your places. Saving it again will list it twice.';
  }

  @override
  String get questionMe => 'You';

  @override
  String get commonCloseTooltip => 'Close';

  @override
  String get howToTitle => 'How to use';

  @override
  String get howToSettingsTile => 'How to use';

  @override
  String get howToShareHeading => 'Saving places';

  @override
  String get howToShareTitle => 'Share from other apps';

  @override
  String get howToShareStep1 =>
      'Open a place in Instagram, Tabelog, Google Maps, or another app.';

  @override
  String get howToShareStep2 => 'Tap Share and choose this app.';

  @override
  String get howToShareStep3 => 'Check the name, pick a tag, and save.';

  @override
  String get howToShareSources =>
      'Google Maps and Tabelog also fill in the map location. For Instagram and others, pick the location on the map.';

  @override
  String get howToFlowHeading => 'What you can do';

  @override
  String get howToPlacesTitle => 'Save places to go';

  @override
  String get howToPlacesBody =>
      'Save places you want to go together. Places your partner saved show who saved them. Places you have been move to the Visited list.';

  @override
  String get howToPlansTitle => 'Make a plan';

  @override
  String get howToPlansBody =>
      'Tap \"Go on this day\" on a place to pick from the days you\'re both free. Plans go on the calendar.';

  @override
  String get howToMemoriesTitle => 'Keep a memory';

  @override
  String get howToMemoriesBody =>
      'The morning after, we\'ll ask if you want to make it a memory. Pick photos from that day to keep it, and it shows on the memory map.';

  @override
  String get homeWelcomeClose => 'Close';

  @override
  String get placesHowToShare => 'How to share';

  @override
  String placeSavedBy(String name) {
    return 'Saved by $name';
  }

  @override
  String calendarMonthPlans(String month) {
    return 'Plans in $month';
  }

  @override
  String calendarMonthSpecials(String month) {
    return 'Anniversaries in $month';
  }

  @override
  String get homeMakeMemorySkip => 'Didn\'t go';

  @override
  String homeMonthsAgo(int months) {
    String _temp0 = intl.Intl.pluralLogic(
      months,
      locale: localeName,
      other: '$months months ago today',
      one: '1 month ago today',
    );
    return '$_temp0';
  }

  @override
  String get homeFromMemories => 'From your memories';

  @override
  String homeAddPhotosTitle(String title) {
    return 'Add your photos to \"$title\"?';
  }

  @override
  String homeAddPhotosBody(String partner) {
    return '$partner saved this memory. Add the photos you took to make it a shared album.';
  }

  @override
  String get homeTodoTitle => 'To do';

  @override
  String get homeMemoriesTitle => 'Looking back';

  @override
  String homeAddPhotosShort(String partner) {
    return 'A memory $partner saved';
  }

  @override
  String get introTitle => 'How it works';

  @override
  String get introLead =>
      'Put saved places on a day you\'re both free, then keep photos from the day as a memory.';

  @override
  String get introStep1Title => 'Save places';

  @override
  String get introStep1Body =>
      'Share from Instagram, Tabelog, Google Maps and more, and choose this app.';

  @override
  String get introStep2Title => 'Make a plan';

  @override
  String get introStep2Body =>
      'Tap \"Go on this day\" on a place to pick a day you\'re both free.';

  @override
  String get introStep3Title => 'Keep a memory';

  @override
  String get introStep3Body =>
      'The morning after, we\'ll ask if you want to make it a memory. Pick photos from that day to keep it.';

  @override
  String get introLater => 'You can see this again in Settings > How to use.';

  @override
  String get introStart => 'Get started';

  @override
  String get settingsGroupPlanning => 'Planning';

  @override
  String get settingsGroupNotifications => 'Notifications & lock';

  @override
  String get settingsNotificationsSubtitle =>
      'Partner activity, plan reminders, memories';

  @override
  String get memoryPlaceFromMap => 'Pick on the map';

  @override
  String get memoryPlaceFromMapHint =>
      'Drop a pin for a place that isn\'t in your list.';

  @override
  String get memoryPlaceNameTitle => 'Place name';

  @override
  String get planTimeLabel => 'Start time';

  @override
  String ticketStartsAt(String time) {
    return 'starts at $time';
  }

  @override
  String get planTimeUnset => 'Pick a time';

  @override
  String get planTimeClear => 'Remove time';

  @override
  String get settingsAddAnniversary => 'Add anniversary';

  @override
  String get settingsAddAnniversaryHint =>
      'Show yearly dates, like the day you first met, on the calendar.';

  @override
  String get anniversaryAddTitle => 'New anniversary';

  @override
  String get anniversaryEditTitle => 'Edit anniversary';

  @override
  String get anniversaryName => 'Name';

  @override
  String get anniversaryNameHint => 'e.g. The day we first met';

  @override
  String get anniversaryDate => 'Date';

  @override
  String get anniversaryDateUnset => 'Not selected';

  @override
  String get anniversaryNote =>
      'Shown on the calendar every year. Shared with your partner.';

  @override
  String anniversaryDeleteTitle(String title) {
    return 'Delete “$title”?';
  }

  @override
  String get anniversaryDeleteConfirm =>
      'It will also be removed from your partner\'s calendar.';

  @override
  String get planTimeDone => 'Use this time';

  @override
  String placeSavedByOn(String name, String date) {
    return 'Saved by $name on $date';
  }

  @override
  String placeVisitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Visited $count times',
      one: 'Visited once',
    );
    return '$_temp0';
  }

  @override
  String get placeSourceHeading => 'Saved from';

  @override
  String get placeMemoriesHeading => 'Memories here';

  @override
  String get placeNoLocation =>
      'No location yet. Set it on the map to add a pin to your places map.';

  @override
  String get homeSuggestHeading => 'Where to next?';

  @override
  String homeSuggestFreeDay(String date) {
    return 'Nothing planned on $date';
  }

  @override
  String get homeSuggestNoPlaces =>
      'Save places you want to go, and ideas will show up here.';

  @override
  String get homeSuggestOpenPlaces => 'See places';

  @override
  String get homeSuggestAnother => 'Another place';

  @override
  String homeSuggestAdded(String date) {
    return 'Added to $date';
  }

  @override
  String homeJustWentHeading(String date) {
    return 'Your outing on $date';
  }

  @override
  String get homeUpcomingTitle => 'Upcoming';

  @override
  String get mapPickSearchLabel => 'Search by address, station, or landmark';

  @override
  String get mapPickSearchTooltip => 'Search';

  @override
  String get mapPickSearchEmpty =>
      'Nothing found. Try an address or station name, or tap the map.';

  @override
  String get commonOptional => 'Optional';

  @override
  String get makeMemoryAddMore => 'Add';

  @override
  String get commonAdd => 'Add';

  @override
  String get pairingTitle => 'Start your shared notebook';

  @override
  String get pairingSubtitle => 'Create a notebook, or join your partner\'s.';

  @override
  String get pairingCodeHint => 'e.g. ABCDE-23456';

  @override
  String settingsPartnerBirthdayUnset(String name) {
    return 'Shows up once $name adds it';
  }

  @override
  String get diaryDateMonthSelect => 'Choose month and year';

  @override
  String get diaryDateMonthDone => 'Show this month';

  @override
  String diaryDatePhotosOn(String date) {
    return 'Photos from $date';
  }

  @override
  String get dateWheelDone => 'Use this date';

  @override
  String get dateWheelTurnHint => 'Turn the wheels to choose a date.';

  @override
  String get placePickTitle => 'Choose from places';

  @override
  String get placePickSearchHint => 'Filter by name';

  @override
  String get placePickEmpty => 'No places yet.';

  @override
  String get placePickNoMatch => 'No places match that name.';

  @override
  String placePickDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Choose $count places',
      one: 'Choose 1 place',
      zero: 'Choose none',
    );
    return '$_temp0';
  }

  @override
  String get notificationsCategoryPlanReminderDetail =>
      'At 8 p.m. the day before, about tomorrow\'s plan.';

  @override
  String get notificationsCategoryMakeMemoryDetail =>
      'At 9 a.m. the day after a plan, a nudge to leave a memory.';

  @override
  String notificationsCategorySpecialDaysDetail(String name) {
    return 'At 9 a.m. on special days, and 7 days and 1 day before $name\'s birthday.';
  }

  @override
  String notificationsCategoryQuestionsDetail(String name) {
    return 'When $name answers today\'s question.';
  }

  @override
  String get notificationsCategoryOnThisDayDetail =>
      'At 9 a.m. when you have a memory from a year ago today.';

  @override
  String get notificationsKindsHeading => 'What to notify';

  @override
  String get notificationsStyleHeading => 'How notifications look';

  @override
  String notificationsAlwaysNote(String name) {
    return 'Notifications about $name joining, the pair being dissolved, and data deletion can\'t be turned off.';
  }

  @override
  String get searchClearTooltip => 'Clear text';

  @override
  String get placesSearchHint => 'Place or area';

  @override
  String get memoriesSearchHint => 'Search by title or place';

  @override
  String get listSortTitle => 'Sort';

  @override
  String get placeSortNewest => 'Newest saved';

  @override
  String get placeSortOldest => 'Oldest saved';

  @override
  String get memorySortNewest => 'Newest first';

  @override
  String get memorySortOldest => 'Oldest first';

  @override
  String get filterTag => 'Tags';

  @override
  String get filterTagNone => 'No tag';

  @override
  String get filterArea => 'Area';

  @override
  String get filterAddedBy => 'Saved by';

  @override
  String filterChipMore(String first, int count) {
    return '$first +$count';
  }

  @override
  String get areaNone => 'Places without an area';

  @override
  String get addedByMe => 'Me';

  @override
  String filterSummary(String conditions, int count) {
    return '$count matching $conditions';
  }

  @override
  String get filterClear => 'Clear filters';

  @override
  String filterChipRemove(String label) {
    return 'Remove $label';
  }

  @override
  String get filterSheetClear => 'Clear';

  @override
  String filterSheetShow(int count) {
    return 'Show $count';
  }

  @override
  String get placesNoMatch => 'No places match.';

  @override
  String get memoriesNoMatch => 'No memories match.';

  @override
  String get placeSortChipNewest => 'Newest';

  @override
  String get placeSortChipOldest => 'Oldest';

  @override
  String get browseMemoryYear => 'Year';

  @override
  String get browseMemoryAllYears => 'All years';

  @override
  String get browseMemoryShowAllYears => 'Search all years';

  @override
  String get browseMemoryAlbumFilteredEmpty =>
      'The matching memories have no photos.';

  @override
  String get browseMemoryMapEmpty =>
      'These memories have no places to show on the map.';

  @override
  String get browseMemoryViewEntry => 'Open memory';

  @override
  String get browseMemoryViewMode => 'View';

  @override
  String get homeMakeMemoryDo => 'Make memory';

  @override
  String get homeAddPhotosDo => 'Add photos';

  @override
  String get homeBirthdayPromptAdd => 'Add';

  @override
  String get invitePhotoKeyNote =>
      'The message also contains the key that encrypts your photos. Keep it between the two of you.';

  @override
  String get photoKeyTitle => 'Photo key';

  @override
  String get settingsPhotoKeyHave => 'On this device';

  @override
  String get settingsPhotoKeyMissing => 'Not on this device';

  @override
  String get photoKeyBody =>
      'Photos are encrypted with this key before they are stored. Only your two devices have the key, so even we cannot see your photos.';

  @override
  String get photoKeyLoseNote =>
      'You need this key, or your partner\'s copy, when you change phones. If you both lose it, the photos cannot be opened.';

  @override
  String get photoKeyCopy => 'Copy key';

  @override
  String get photoKeyCopied => 'Copied the photo key';

  @override
  String get photoKeyMissingBody =>
      'This device does not have the photo key. Ask your partner to show the key in their settings and enter it here. Until then, you cannot open their photos and yours will not reach them.';

  @override
  String get photoKeyInputLabel => 'Photo key';

  @override
  String get photoKeySave => 'Save';

  @override
  String get photoKeySaved => 'Saved the photo key';

  @override
  String get photoKeyInvalid =>
      'That is not a photo key. Enter the 25-character key.';

  @override
  String get photoLockedLabel => 'Cannot open without the photo key';

  @override
  String get holidayNewYear => 'New Year\'s Day';

  @override
  String get holidayComingOfAge => 'Coming of Age Day';

  @override
  String get holidayFoundation => 'National Foundation Day';

  @override
  String get holidayEmperorBirthday => 'Emperor\'s Birthday';

  @override
  String get holidayVernalEquinox => 'Vernal Equinox Day';

  @override
  String get holidayShowa => 'Showa Day';

  @override
  String get holidayConstitution => 'Constitution Memorial Day';

  @override
  String get holidayGreenery => 'Greenery Day';

  @override
  String get holidayChildren => 'Children\'s Day';

  @override
  String get holidayMarine => 'Marine Day';

  @override
  String get holidayMountain => 'Mountain Day';

  @override
  String get holidayRespectAged => 'Respect for the Aged Day';

  @override
  String get holidayAutumnalEquinox => 'Autumnal Equinox Day';

  @override
  String get holidaySports => 'Sports Day';

  @override
  String get holidayCulture => 'Culture Day';

  @override
  String get holidayLaborThanksgiving => 'Labor Thanksgiving Day';

  @override
  String get holidaySubstitute => 'Substitute Holiday';

  @override
  String get holidayCitizens => 'Citizens\' Holiday';

  @override
  String calendarHolidayLine(String name) {
    return 'Holiday: $name';
  }

  @override
  String get holidayShortNewYear => 'New Year';

  @override
  String get holidayShortComingOfAge => 'Adults';

  @override
  String get holidayShortFoundation => 'Founding';

  @override
  String get holidayShortEmperorBirthday => 'Emperor';

  @override
  String get holidayShortVernalEquinox => 'Equinox';

  @override
  String get holidayShortShowa => 'Showa';

  @override
  String get holidayShortConstitution => 'Const.';

  @override
  String get holidayShortGreenery => 'Greenery';

  @override
  String get holidayShortChildren => 'Kids';

  @override
  String get holidayShortMarine => 'Marine';

  @override
  String get holidayShortMountain => 'Mountain';

  @override
  String get holidayShortRespectAged => 'Elders';

  @override
  String get holidayShortAutumnalEquinox => 'Equinox';

  @override
  String get holidayShortSports => 'Sports';

  @override
  String get holidayShortCulture => 'Culture';

  @override
  String get holidayShortLaborThanksgiving => 'Labor';

  @override
  String get holidayShortSubstitute => 'Day off';

  @override
  String get holidayShortCitizens => 'Day off';

  @override
  String get daysLeftBefore => 'In';

  @override
  String get daysLeftAfter => 'days';

  @override
  String get memoryTicketLabel => 'Past outing';

  @override
  String get eventsTitle => 'Events';

  @override
  String eventsHeading(String region) {
    return 'Events in $region';
  }

  @override
  String get eventsSeeAll => 'See all';

  @override
  String get eventsIntroTitle => 'Get events near you';

  @override
  String get eventsIntroBody =>
      'Pick a prefecture to see exhibitions, shows, live music and other events for the next three months, updated every week. Save the ones you like to your places.';

  @override
  String get eventsIntroLater => 'Later';

  @override
  String get eventsIntroStart => 'Start';

  @override
  String get eventsSave => 'Save';

  @override
  String get eventsSaved => 'Saved to your places';

  @override
  String get eventsSavedLabel => 'Saved';

  @override
  String get eventsSaveFailed =>
      'Couldn\'t save. Check your connection and try again.';

  @override
  String eventsUntil(String date) {
    return 'Until $date';
  }

  @override
  String get eventsThisWeekend => 'This weekend';

  @override
  String get eventsEmptyMonth =>
      'No events found for this month yet. The list is updated every week.';

  @override
  String get eventsMonthsLabel => 'Month';

  @override
  String eventsOnly(String date) {
    return '$date only';
  }

  @override
  String get eventsNew => 'New';

  @override
  String get eventsEmpty =>
      'No events right now. The list is updated every week.';

  @override
  String get eventsLoadFailed =>
      'Couldn\'t load events. Check your connection and try again.';

  @override
  String get eventsPeriod => 'Dates';

  @override
  String eventsPeriodRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get eventsClosed => 'Closed';

  @override
  String get eventsHours => 'Hours';

  @override
  String get eventsPrice => 'Price';

  @override
  String get eventsReservation => 'Reservation';

  @override
  String get eventsReservationRequired => 'Required';

  @override
  String get eventsReservationNotRequired => 'Not required';

  @override
  String get eventsVenue => 'Venue';

  @override
  String get eventsOpenOfficial => 'Open official page';

  @override
  String get eventsRegion => 'Prefecture';

  @override
  String get eventsRegionNote =>
      'Shared by both of you. If your partner changes it, it changes for you too.';

  @override
  String get eventsRegionMore =>
      'More prefectures will be added as events are collected.';

  @override
  String get eventsRegionOff => 'Off';

  @override
  String get eventsOff => 'Off';

  @override
  String get eventsRegionSaved => 'Settings saved';

  @override
  String get eventsRegionSaveFailed =>
      'Couldn\'t save. Check your connection and try again.';

  @override
  String get eventsRegionsLoadFailed =>
      'Couldn\'t load prefectures. Check your connection and try again.';

  @override
  String get eventGenreArt => 'Exhibitions';

  @override
  String get eventGenreNature => 'Nature & parks';

  @override
  String get eventGenreShopping => 'Shopping';

  @override
  String get eventGenreWorkshop => 'Workshops';

  @override
  String get eventGenreMusic => 'Live music';

  @override
  String get eventGenreStage => 'Theater';

  @override
  String get eventGenreFestival => 'Festivals & markets';

  @override
  String get eventGenreSports => 'Sports';

  @override
  String get eventGenreCafe => 'Cafés';

  @override
  String get eventGenreFood => 'Food';

  @override
  String get placeEventEnded => 'Ended';

  @override
  String get notificationsCategoryWeekendEvents => 'Events this weekend';

  @override
  String get notificationsCategoryWeekendEventsDetail =>
      'On Thursdays at 8 PM, tells you how many events are open this weekend.';

  @override
  String get howToEventsTitle => 'Events';

  @override
  String get howToEventsBody =>
      'Pick a prefecture in Settings > Events to see events on Home. The list is updated every week, and you can save the ones you like to your places.';

  @override
  String planDateRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String planUntil(String date) {
    return 'Until $date';
  }

  @override
  String get planRangeDone => 'Use these dates';

  @override
  String get planRangeHint => 'Tap another day to choose a range';

  @override
  String get makeMemoryNearbyHeading => 'Places near your photos';

  @override
  String makeMemoryNearbyAdd(String name) {
    return 'Add $name to places you went';
  }

  @override
  String makeMemoryNearbyAddNew(String name) {
    return 'Save $name to your places and add it to places you went';
  }

  @override
  String get planImportOpen => 'Import from another calendar';

  @override
  String get planImportTitle => 'Import plans';

  @override
  String get planImportIntro =>
      'Only the events you choose are added to your plans. Events you don\'t choose aren\'t saved.';

  @override
  String get planImportDevice => 'Calendar on this device';

  @override
  String get planImportDeviceHint =>
      'Choose from the events in this device\'s calendars.';

  @override
  String get planImportFile => 'Calendar file (.ics)';

  @override
  String get planImportFileHint =>
      'Reads an .ics file exported from Google Calendar, Lifebear, or other apps.';

  @override
  String get planImportShowPast => 'Show past events';

  @override
  String get planImportSelectAll => 'Select all';

  @override
  String get planImportSelectNone => 'Deselect all';

  @override
  String planImportSubmit(int count) {
    return 'Add $count';
  }

  @override
  String planImportDone(int count) {
    return 'Added $count plans';
  }

  @override
  String get planImportEmpty => 'There are no events to import.';

  @override
  String get planImportAdded => 'Already added';

  @override
  String get planImportTooLong => 'Plans of 15 days or more can\'t be added';

  @override
  String get planImportFileFailed =>
      'Couldn\'t read the file. Choose an .ics file.';

  @override
  String get planImportFileTooLarge =>
      'The file is too large. Choose a file of 10 MB or less.';

  @override
  String get planSyncTitle => 'Sync plans';

  @override
  String get planSyncOff => 'Off';

  @override
  String planSyncCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calendars',
      one: '1 calendar',
    );
    return '$_temp0';
  }

  @override
  String get planSyncIntro =>
      'Events in the calendars you choose are copied to your plans. When you add, change, or delete them in the original calendar, your plans update the next time you open the app. Changes in this app don\'t affect the original calendar.';

  @override
  String get planSyncHeading => 'Calendars to sync';

  @override
  String get planSyncGoogleHint =>
      'To sync Google Calendar, add your Google account in your device\'s settings.';

  @override
  String get planSyncDenied =>
      'Calendar access isn\'t allowed. Allow it in Settings to choose calendars.';

  @override
  String get planSyncDetailNote =>
      'Synced with your device\'s calendar. Changes in the original calendar update this plan.';

  @override
  String memoryPhotosSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selected',
      one: '1 selected',
    );
    return '$_temp0';
  }

  @override
  String get memoryPhotosSelectAll => 'Select all';

  @override
  String get memoryPhotosDeselectAll => 'Deselect all';

  @override
  String get memoryPhotosEndSelectTooltip => 'Stop selecting';

  @override
  String get memoryPhotosSave => 'Save to device';

  @override
  String get memoryPhotosShare => 'Share';

  @override
  String get memorySharePhotoTooltip => 'Share photo';

  @override
  String memoryPhotosSaving(int done, int count) {
    return 'Saving $done / $count';
  }

  @override
  String memoryPhotosPreparing(int done, int count) {
    return 'Preparing $done / $count';
  }

  @override
  String memoryPhotosSavedCount(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Saved $count photos to your device as from $date',
      one: 'Saved 1 photo to your device as from $date',
    );
    return '$_temp0';
  }

  @override
  String memoryPhotosSavedPartly(int saved, int failed) {
    return 'Saved $saved to your device. $failed couldn\'t be saved.';
  }

  @override
  String get memoryPhotosOpenFailed =>
      'Couldn\'t open the photos. Connect to the internet and try again.';

  @override
  String memoryPhotosDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count photos?',
      one: 'Delete 1 photo?',
    );
    return '$_temp0';
  }

  @override
  String get memoryPhotosDeleteBody =>
      'They\'ll be removed from your shared memory and can\'t be restored. Photos saved to your device stay.';

  @override
  String memoryPhotosShareSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos couldn\'t be opened and weren\'t shared.',
      one: '1 photo couldn\'t be opened and wasn\'t shared.',
    );
    return '$_temp0';
  }

  @override
  String get refreshDone => 'Updated';

  @override
  String get refreshOffline =>
      'You\'re not connected to the internet. Updates will appear automatically once you\'re connected.';

  @override
  String memoryPhotosFull(int max) {
    return 'A memory can have up to $max photos.';
  }

  @override
  String memoryPhotosTrimmed(int max, int count) {
    return 'A memory can have up to $max photos. Added $count.';
  }

  @override
  String memoryPhotosSending(int done, int total) {
    return 'Sending photos $done / $total';
  }

  @override
  String memoryPhotosStalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos haven\'t been sent yet',
      one: '1 photo hasn\'t been sent yet',
    );
    return '$_temp0 because you\'re not connected to the internet. They\'ll be sent automatically once you\'re connected.';
  }

  @override
  String planAddedBy(String name) {
    return 'Added by $name';
  }

  @override
  String get planDetailMemory => 'Memory';

  @override
  String get planDetailMakeMemoryTitle => 'Make it a memory?';

  @override
  String get planDetailMakeMemoryBody =>
      'Keep the day\'s photos as a memory for the two of you.';

  @override
  String get planDetailSkipped => 'You didn\'t go';

  @override
  String get planDetailAddPlace => 'Add a place';

  @override
  String memoryPhotosSaveCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Save $count photos to device',
      one: 'Save 1 photo to device',
    );
    return '$_temp0';
  }

  @override
  String get memoryPhotosSelectHint => 'Tap a photo to select or deselect it.';

  @override
  String get memoryPhotosImporting => 'Preparing photos';

  @override
  String memoryPhotosSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sent $count photos',
      one: 'Sent 1 photo',
    );
    return '$_temp0';
  }

  @override
  String memoryPhotosDeleting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleting $count photos',
      one: 'Deleting 1 photo',
    );
    return '$_temp0';
  }

  @override
  String memoryPhotosDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count photos',
      one: 'Deleted 1 photo',
    );
    return '$_temp0';
  }

  @override
  String memoryPhotosDeleteStalled(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleted $count photos',
      one: 'Deleted 1 photo',
    );
    return '$_temp0. They\'ll be removed from your partner\'s device once you\'re connected to the internet.';
  }

  @override
  String memoryPhotoUnsent(String label) {
    return '$label, sending';
  }

  @override
  String memoryPhotosAdded(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count photos to \"$title\"',
      one: 'Added 1 photo to \"$title\"',
    );
    return '$_temp0';
  }

  @override
  String get memoryPhotosAddedView => 'View';

  @override
  String get recordTitle => 'Outing record';

  @override
  String get recordAllYears => 'All time';

  @override
  String recordYear(int year) {
    return '$year';
  }

  @override
  String get recordOutingsLabel => 'Outings';

  @override
  String get recordDaysLabel => 'Days out';

  @override
  String get recordPhotosLabel => 'Photos';

  @override
  String recordStatSemantics(String label, int count) {
    return '$label: $count';
  }

  @override
  String get recordHowCounted =>
      'Counts memories and plans whose dates have passed. Plans marked as not gone are not counted.';

  @override
  String get recordPrefecturesTitle => 'Prefectures visited';

  @override
  String recordPrefecturesSemantics(int count) {
    return 'Visited $count of 47 prefectures';
  }

  @override
  String get recordLegendVisited => 'Visited';

  @override
  String recordLegendNew(int year) {
    return 'First visit in $year';
  }

  @override
  String get recordCitiesTitle => 'Cities and towns visited';

  @override
  String recordCityCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get recordNewBadge => 'New';

  @override
  String get recordAreasEmpty =>
      'No outings to places with a known area yet. Set a place\'s location on the map to fill in its prefecture and city.';

  @override
  String get recordMonthsTitle => 'Outings by month';

  @override
  String recordMonthSemantics(int month, int count) {
    return 'Month $month: $count';
  }

  @override
  String get recordTagsTitle => 'Kinds of places';

  @override
  String recordTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$_temp0';
  }

  @override
  String get recordFirstOuting => 'First outing';

  @override
  String get recordLastOuting => 'Latest outing';

  @override
  String get recordMostPhotos => 'Memory with the most photos';

  @override
  String get recordEmpty => 'No outings yet.';

  @override
  String get recordEmptyHint =>
      'Plans count here once their dates pass, and so do memories you add.';

  @override
  String recordEntrySummary(int prefectures, int cities) {
    return '$prefectures prefectures · $cities cities';
  }

  @override
  String recordYearTitle(int year) {
    return 'Your $year';
  }

  @override
  String recordYearSummary(int outings, int prefectures) {
    String _temp0 = intl.Intl.pluralLogic(
      outings,
      locale: localeName,
      other: '$outings outings',
      one: '1 outing',
    );
    return '$_temp0 · $prefectures prefectures';
  }

  @override
  String recordOutingTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count outings',
      one: '1 outing',
    );
    return '$_temp0';
  }

  @override
  String recordDayTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String recordPhotoTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String recordMonthLabel(int month) {
    return '$month';
  }
}

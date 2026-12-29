import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_id.dart';
import 'app_localizations_it.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_tr.dart';
import 'app_localizations_zh.dart';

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
    Locale('en'),
    Locale('ar'),
    Locale('de'),
    Locale('es'),
    Locale('fr'),
    Locale('id'),
    Locale('it'),
    Locale('ja'),
    Locale('pt'),
    Locale('tr'),
    Locale('zh'),
    Locale('zh', 'TW'),
  ];

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @searchAllSources.
  ///
  /// In en, this message translates to:
  /// **'Search all sources'**
  String get searchAllSources;

  /// No description provided for @searchForThisTitle.
  ///
  /// In en, this message translates to:
  /// **'Search for this title?'**
  String get searchForThisTitle;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get on;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @comments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get comments;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @none.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get none;

  /// No description provided for @auto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get auto;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @install.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get install;

  /// No description provided for @uninstall.
  ///
  /// In en, this message translates to:
  /// **'Uninstall'**
  String get uninstall;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @update.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get update;

  /// No description provided for @apply.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get apply;

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @move.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get move;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @more.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get more;

  /// No description provided for @info.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get info;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @logOut.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @showDetails.
  ///
  /// In en, this message translates to:
  /// **'Show details'**
  String get showDetails;

  /// No description provided for @hideDetails.
  ///
  /// In en, this message translates to:
  /// **'Hide details'**
  String get hideDetails;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @change.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get change;

  /// No description provided for @go.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get go;

  /// No description provided for @read.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get read;

  /// No description provided for @web.
  ///
  /// In en, this message translates to:
  /// **'Web'**
  String get web;

  /// No description provided for @live.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get live;

  /// No description provided for @liveTv.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get liveTv;

  /// No description provided for @liveSports.
  ///
  /// In en, this message translates to:
  /// **'Live Sports'**
  String get liveSports;

  /// No description provided for @liveTextOnly.
  ///
  /// In en, this message translates to:
  /// **'Text commentary only — no video stream'**
  String get liveTextOnly;

  /// No description provided for @liveTextOnlyShort.
  ///
  /// In en, this message translates to:
  /// **'Text only'**
  String get liveTextOnlyShort;

  /// No description provided for @sub.
  ///
  /// In en, this message translates to:
  /// **'Sub'**
  String get sub;

  /// No description provided for @dub.
  ///
  /// In en, this message translates to:
  /// **'Dub'**
  String get dub;

  /// No description provided for @nsfw.
  ///
  /// In en, this message translates to:
  /// **'NSFW'**
  String get nsfw;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @custom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get custom;

  /// No description provided for @customRange.
  ///
  /// In en, this message translates to:
  /// **'Custom range'**
  String get customRange;

  /// No description provided for @defaultLabel.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get defaultLabel;

  /// No description provided for @selected.
  ///
  /// In en, this message translates to:
  /// **'selected'**
  String get selected;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// No description provided for @searching.
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get searching;

  /// No description provided for @searchingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'searching…'**
  String get searchingEllipsis;

  /// No description provided for @downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get downloading;

  /// No description provided for @updating.
  ///
  /// In en, this message translates to:
  /// **'Updating…'**
  String get updating;

  /// No description provided for @testing.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get testing;

  /// No description provided for @searchOk.
  ///
  /// In en, this message translates to:
  /// **'Search OK'**
  String get searchOk;

  /// No description provided for @working.
  ///
  /// In en, this message translates to:
  /// **'Working'**
  String get working;

  /// No description provided for @dead.
  ///
  /// In en, this message translates to:
  /// **'Dead'**
  String get dead;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @appLanguage.
  ///
  /// In en, this message translates to:
  /// **'App language'**
  String get appLanguage;

  /// No description provided for @appLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Interface language'**
  String get appLanguageSubtitle;

  /// No description provided for @appLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System (auto)'**
  String get appLanguageSystem;

  /// No description provided for @appLanguageSystemSubtitle.
  ///
  /// In en, this message translates to:
  /// **'System ({name})'**
  String appLanguageSystemSubtitle(String name);

  /// No description provided for @appLanguageKeywords.
  ///
  /// In en, this message translates to:
  /// **'language locale translation i18n interface japanese chinese spanish german french italian'**
  String get appLanguageKeywords;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search settings'**
  String get settingsSearchHint;

  /// No description provided for @settingsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No settings match \"{query}\"'**
  String settingsNoMatch(String query);

  /// No description provided for @settingsSectionAccount.
  ///
  /// In en, this message translates to:
  /// **'Account & sync'**
  String get settingsSectionAccount;

  /// No description provided for @settingsSectionSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get settingsSectionSources;

  /// No description provided for @settingsSectionPlayback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsSectionPlayback;

  /// No description provided for @settingsSectionReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get settingsSectionReading;

  /// No description provided for @settingsSectionHistory.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get settingsSectionHistory;

  /// No description provided for @settingsSectionDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsSectionDownloads;

  /// No description provided for @settingsSectionInterface.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get settingsSectionInterface;

  /// No description provided for @settingsSectionNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsSectionNotifications;

  /// No description provided for @settingsSectionAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsSectionAdvanced;

  /// No description provided for @settingsSectionAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsSectionAbout;

  /// No description provided for @settingsSectionAccountSummary.
  ///
  /// In en, this message translates to:
  /// **'Trackers, Discord, backup, sync'**
  String get settingsSectionAccountSummary;

  /// No description provided for @settingsSectionSourcesSummary.
  ///
  /// In en, this message translates to:
  /// **'Providers, active source, updates'**
  String get settingsSectionSourcesSummary;

  /// No description provided for @settingsSectionPlaybackSummary.
  ///
  /// In en, this message translates to:
  /// **'Quality, autoplay, speed'**
  String get settingsSectionPlaybackSummary;

  /// No description provided for @settingsSectionReadingSummary.
  ///
  /// In en, this message translates to:
  /// **'Manga & novel reader defaults'**
  String get settingsSectionReadingSummary;

  /// No description provided for @settingsSectionHistorySummary.
  ///
  /// In en, this message translates to:
  /// **'Shows you\'ve watched'**
  String get settingsSectionHistorySummary;

  /// No description provided for @settingsSectionDownloadsSummary.
  ///
  /// In en, this message translates to:
  /// **'Downloads, storage, torrents'**
  String get settingsSectionDownloadsSummary;

  /// No description provided for @settingsSectionInterfaceSummary.
  ///
  /// In en, this message translates to:
  /// **'Appearance, language, search layout'**
  String get settingsSectionInterfaceSummary;

  /// No description provided for @settingsSectionNotificationsSummary.
  ///
  /// In en, this message translates to:
  /// **'New-episode alerts'**
  String get settingsSectionNotificationsSummary;

  /// No description provided for @settingsSectionAdvancedSummary.
  ///
  /// In en, this message translates to:
  /// **'DNS, privacy, logs'**
  String get settingsSectionAdvancedSummary;

  /// No description provided for @settingsSectionAboutSummary.
  ///
  /// In en, this message translates to:
  /// **'Updates, support, version'**
  String get settingsSectionAboutSummary;

  /// No description provided for @couldNotExportLogs.
  ///
  /// In en, this message translates to:
  /// **'Could not export logs'**
  String get couldNotExportLogs;

  /// No description provided for @logsShareSubject.
  ///
  /// In en, this message translates to:
  /// **'Zangetsu logs'**
  String get logsShareSubject;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sync your list, history & continue watching'**
  String get signInSubtitle;

  /// No description provided for @signInSubtitleTv.
  ///
  /// In en, this message translates to:
  /// **'Sync your list & continue watching'**
  String get signInSubtitleTv;

  /// No description provided for @connections.
  ///
  /// In en, this message translates to:
  /// **'Connections'**
  String get connections;

  /// No description provided for @discord.
  ///
  /// In en, this message translates to:
  /// **'Discord'**
  String get discord;

  /// No description provided for @discordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rich Presence — show your status'**
  String get discordSubtitle;

  /// No description provided for @discordActivityStatus.
  ///
  /// In en, this message translates to:
  /// **'Activity status'**
  String get discordActivityStatus;

  /// No description provided for @presenceOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get presenceOnline;

  /// No description provided for @presenceIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get presenceIdle;

  /// No description provided for @presenceDnd.
  ///
  /// In en, this message translates to:
  /// **'Do not disturb'**
  String get presenceDnd;

  /// No description provided for @presenceNameShows.
  ///
  /// In en, this message translates to:
  /// **'Name shows'**
  String get presenceNameShows;

  /// No description provided for @presenceDetailsShows.
  ///
  /// In en, this message translates to:
  /// **'Details show'**
  String get presenceDetailsShows;

  /// No description provided for @presenceStateShows.
  ///
  /// In en, this message translates to:
  /// **'State shows'**
  String get presenceStateShows;

  /// No description provided for @presenceSourceApp.
  ///
  /// In en, this message translates to:
  /// **'App name'**
  String get presenceSourceApp;

  /// No description provided for @presenceSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get presenceSourceTitle;

  /// No description provided for @presenceSourceEpisode.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get presenceSourceEpisode;

  /// No description provided for @presenceLargeImage.
  ///
  /// In en, this message translates to:
  /// **'Large image'**
  String get presenceLargeImage;

  /// No description provided for @presenceSmallImage.
  ///
  /// In en, this message translates to:
  /// **'Small image'**
  String get presenceSmallImage;

  /// No description provided for @presenceImagePoster.
  ///
  /// In en, this message translates to:
  /// **'Poster'**
  String get presenceImagePoster;

  /// No description provided for @presenceImageLogo.
  ///
  /// In en, this message translates to:
  /// **'App logo'**
  String get presenceImageLogo;

  /// No description provided for @presenceImageOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get presenceImageOff;

  /// No description provided for @presenceShowButton.
  ///
  /// In en, this message translates to:
  /// **'Open button'**
  String get presenceShowButton;

  /// No description provided for @presenceButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Button label'**
  String get presenceButtonLabel;

  /// No description provided for @presenceButtonLabelHint.
  ///
  /// In en, this message translates to:
  /// **'Open in Zangetsu'**
  String get presenceButtonLabelHint;

  /// No description provided for @presenceShowWhenPaused.
  ///
  /// In en, this message translates to:
  /// **'Show when paused'**
  String get presenceShowWhenPaused;

  /// No description provided for @presenceBrowsingTitle.
  ///
  /// In en, this message translates to:
  /// **'Show browsing title'**
  String get presenceBrowsingTitle;

  /// No description provided for @presencePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get presencePreview;

  /// No description provided for @watchParty.
  ///
  /// In en, this message translates to:
  /// **'Watch Party'**
  String get watchParty;

  /// No description provided for @watchPartySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create or join a watch party with friends'**
  String get watchPartySubtitle;

  /// No description provided for @signInToWatchTogether.
  ///
  /// In en, this message translates to:
  /// **'Sign in to watch together'**
  String get signInToWatchTogether;

  /// No description provided for @syncLibraryToCloud.
  ///
  /// In en, this message translates to:
  /// **'Sync library to cloud'**
  String get syncLibraryToCloud;

  /// No description provided for @syncLibraryToCloudSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Re-upload history & list to this account'**
  String get syncLibraryToCloudSubtitle;

  /// No description provided for @signInFirst.
  ///
  /// In en, this message translates to:
  /// **'Sign in first'**
  String get signInFirst;

  /// No description provided for @reconnectToSyncLibrary.
  ///
  /// In en, this message translates to:
  /// **'Reconnect to sync your library.'**
  String get reconnectToSyncLibrary;

  /// No description provided for @syncingLibraryToCloud.
  ///
  /// In en, this message translates to:
  /// **'Syncing your library to cloud…'**
  String get syncingLibraryToCloud;

  /// No description provided for @backupAndRestore.
  ///
  /// In en, this message translates to:
  /// **'Backup & Restore'**
  String get backupAndRestore;

  /// No description provided for @backupAndRestoreSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save your sources, list & settings'**
  String get backupAndRestoreSubtitle;

  /// No description provided for @providers.
  ///
  /// In en, this message translates to:
  /// **'Providers'**
  String get providers;

  /// No description provided for @providersEnabledCount.
  ///
  /// In en, this message translates to:
  /// **'{count} enabled'**
  String providersEnabledCount(int count);

  /// No description provided for @activeSource.
  ///
  /// In en, this message translates to:
  /// **'Active source'**
  String get activeSource;

  /// No description provided for @streamingServices.
  ///
  /// In en, this message translates to:
  /// **'Streaming Services'**
  String get streamingServices;

  /// No description provided for @streamingServicesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse what each service carries where you are'**
  String get streamingServicesSubtitle;

  /// No description provided for @streamingServicesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No services listed for this country'**
  String get streamingServicesEmpty;

  /// No description provided for @streamingServicesMetadataNote.
  ///
  /// In en, this message translates to:
  /// **'Browsing only — titles still play through your own sources'**
  String get streamingServicesMetadataNote;

  /// No description provided for @pinAsHomeRow.
  ///
  /// In en, this message translates to:
  /// **'Pin as home row'**
  String get pinAsHomeRow;

  /// No description provided for @unpinHomeRow.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpinHomeRow;

  /// No description provided for @pinLimitReached.
  ///
  /// In en, this message translates to:
  /// **'You can pin up to {count} services'**
  String pinLimitReached(int count);

  /// No description provided for @streamingRegion.
  ///
  /// In en, this message translates to:
  /// **'Streaming region'**
  String get streamingRegion;

  /// No description provided for @streamingRegionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which country\'s catalogue to show'**
  String get streamingRegionSubtitle;

  /// No description provided for @sourceHealth.
  ///
  /// In en, this message translates to:
  /// **'Source health'**
  String get sourceHealth;

  /// No description provided for @sourceHealthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Test which sources are working'**
  String get sourceHealthSubtitle;

  /// No description provided for @sourceUpdates.
  ///
  /// In en, this message translates to:
  /// **'Source updates'**
  String get sourceUpdates;

  /// No description provided for @sourceUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Notify when installed sources have updates'**
  String get sourceUpdatesSubtitle;

  /// No description provided for @autoUpdateExtensions.
  ///
  /// In en, this message translates to:
  /// **'Auto-update extensions'**
  String get autoUpdateExtensions;

  /// No description provided for @autoUpdateExtensionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update installed sources automatically on launch'**
  String get autoUpdateExtensionsSubtitle;

  /// No description provided for @playback.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get playback;

  /// No description provided for @playbackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Quality, autoplay, speed'**
  String get playbackSubtitle;

  /// No description provided for @reader.
  ///
  /// In en, this message translates to:
  /// **'Reader'**
  String get reader;

  /// No description provided for @readerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manga & novel reading defaults'**
  String get readerSubtitle;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @historySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows you\'ve watched'**
  String get historySubtitle;

  /// No description provided for @downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get downloads;

  /// No description provided for @downloadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your downloaded episodes'**
  String get downloadsSubtitle;

  /// No description provided for @downloadsSubtitleTv.
  ///
  /// In en, this message translates to:
  /// **'Watch offline'**
  String get downloadsSubtitleTv;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get storage;

  /// No description provided for @storageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage space used by the app'**
  String get storageSubtitle;

  /// No description provided for @torrents.
  ///
  /// In en, this message translates to:
  /// **'Torrents'**
  String get torrents;

  /// No description provided for @torrentsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Streaming & data settings'**
  String get torrentsSubtitle;

  /// No description provided for @appearance.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearance;

  /// No description provided for @appearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accent colour, poster badges'**
  String get appearanceSubtitle;

  /// No description provided for @searchLayout.
  ///
  /// In en, this message translates to:
  /// **'Search layout'**
  String get searchLayout;

  /// No description provided for @searchLayoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How cross-source results are shown'**
  String get searchLayoutSubtitle;

  /// No description provided for @searchLayoutBlurb.
  ///
  /// In en, this message translates to:
  /// **'How cross-source results are shown. Vertical = a grid per source; Horizontal = a scrolling row per source.'**
  String get searchLayoutBlurb;

  /// No description provided for @searchLayoutVertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical (grid)'**
  String get searchLayoutVertical;

  /// No description provided for @searchLayoutHorizontal.
  ///
  /// In en, this message translates to:
  /// **'Horizontal (rows)'**
  String get searchLayoutHorizontal;

  /// No description provided for @batchDownloadStyle.
  ///
  /// In en, this message translates to:
  /// **'Batch download style'**
  String get batchDownloadStyle;

  /// No description provided for @batchDownloadStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How the multi-episode sheet looks'**
  String get batchDownloadStyleSubtitle;

  /// No description provided for @batchDownloadStyleBlurb.
  ///
  /// In en, this message translates to:
  /// **'The sheet shown when you download a whole season. Both download exactly the same — only the picker looks different.'**
  String get batchDownloadStyleBlurb;

  /// No description provided for @batchDownloadClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get batchDownloadClassic;

  /// No description provided for @batchDownloadClassicBlurb.
  ///
  /// In en, this message translates to:
  /// **'The full sheet with a per-episode thumbnail grid.'**
  String get batchDownloadClassicBlurb;

  /// No description provided for @batchDownloadMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get batchDownloadMinimal;

  /// No description provided for @batchDownloadMinimalBlurb.
  ///
  /// In en, this message translates to:
  /// **'A number wheel — pick how many episodes to grab.'**
  String get batchDownloadMinimalBlurb;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New-episode alerts for subscribed shows'**
  String get notificationsSubtitle;

  /// No description provided for @dns.
  ///
  /// In en, this message translates to:
  /// **'DNS'**
  String get dns;

  /// No description provided for @dnsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bypass ISP blocks on CS sources'**
  String get dnsSubtitle;

  /// No description provided for @dnsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Encrypted DNS for CloudStream sources — helps bypass ISP blocking. Off = your normal connection.'**
  String get dnsBlurb;

  /// No description provided for @dnsOffTvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off · bypass ISP blocks on CS sources'**
  String get dnsOffTvSubtitle;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacy;

  /// No description provided for @privacySubtitle.
  ///
  /// In en, this message translates to:
  /// **'NSFW sources'**
  String get privacySubtitle;

  /// No description provided for @shareLogs.
  ///
  /// In en, this message translates to:
  /// **'Share logs'**
  String get shareLogs;

  /// No description provided for @shareLogsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send a diagnostic log to help fix an issue'**
  String get shareLogsSubtitle;

  /// No description provided for @sendingReport.
  ///
  /// In en, this message translates to:
  /// **'Sending report…'**
  String get sendingReport;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Report sent'**
  String get reportSent;

  /// No description provided for @reportSentBody.
  ///
  /// In en, this message translates to:
  /// **'Thanks. If you tell us what happened, quote this code: {ref}'**
  String reportSentBody(String ref);

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'v{version}'**
  String versionLabel(String version);

  /// No description provided for @contributors.
  ///
  /// In en, this message translates to:
  /// **'Contributors'**
  String get contributors;

  /// No description provided for @parityTools.
  ///
  /// In en, this message translates to:
  /// **'Parity tools'**
  String get parityTools;

  /// No description provided for @parityToolsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Importers, trackers, lossless audio and interface scale'**
  String get parityToolsSubtitle;

  /// No description provided for @website.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get website;

  /// No description provided for @communityChat.
  ///
  /// In en, this message translates to:
  /// **'Community chat'**
  String get communityChat;

  /// No description provided for @joinTheServer.
  ///
  /// In en, this message translates to:
  /// **'Join the server'**
  String get joinTheServer;

  /// No description provided for @viewTheSourceCode.
  ///
  /// In en, this message translates to:
  /// **'View the source code'**
  String get viewTheSourceCode;

  /// No description provided for @howItWorks.
  ///
  /// In en, this message translates to:
  /// **'How it works'**
  String get howItWorks;

  /// No description provided for @howItWorksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New here? A quick guide'**
  String get howItWorksSubtitle;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @checkForUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get the latest version from GitHub'**
  String get checkForUpdatesSubtitle;

  /// No description provided for @checkingForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get checkingForUpdates;

  /// No description provided for @betaUpdates.
  ///
  /// In en, this message translates to:
  /// **'Beta updates'**
  String get betaUpdates;

  /// No description provided for @betaUpdatesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get pre-release builds early — may be unstable'**
  String get betaUpdatesSubtitle;

  /// No description provided for @supportTheApp.
  ///
  /// In en, this message translates to:
  /// **'Support the app'**
  String get supportTheApp;

  /// No description provided for @buyMeACoffee.
  ///
  /// In en, this message translates to:
  /// **'Buy me a coffee'**
  String get buyMeACoffee;

  /// No description provided for @leadDeveloper.
  ///
  /// In en, this message translates to:
  /// **'Lead Developer'**
  String get leadDeveloper;

  /// No description provided for @addCloudStreamRepository.
  ///
  /// In en, this message translates to:
  /// **'Add CloudStream repository'**
  String get addCloudStreamRepository;

  /// No description provided for @installCloudStreamSources.
  ///
  /// In en, this message translates to:
  /// **'Install CloudStream sources'**
  String get installCloudStreamSources;

  /// No description provided for @connectionsTvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'AniList, MyAnimeList, Simkl'**
  String get connectionsTvSubtitle;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @profileLock.
  ///
  /// In en, this message translates to:
  /// **'Profile lock'**
  String get profileLock;

  /// No description provided for @profileLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask for a PIN before opening this profile'**
  String get profileLockSubtitle;

  /// No description provided for @unlockProfile.
  ///
  /// In en, this message translates to:
  /// **'Unlock profile'**
  String get unlockProfile;

  /// No description provided for @enterProfilePin.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN for {name}'**
  String enterProfilePin(Object name);

  /// No description provided for @wrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN, try again'**
  String get wrongPin;

  /// No description provided for @setProfilePin.
  ///
  /// In en, this message translates to:
  /// **'Set profile PIN'**
  String get setProfilePin;

  /// No description provided for @confirmProfilePin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get confirmProfilePin;

  /// No description provided for @pinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get pinMismatch;

  /// No description provided for @pinTooShort.
  ///
  /// In en, this message translates to:
  /// **'Use at least 4 characters'**
  String get pinTooShort;

  /// No description provided for @changeProfilePin.
  ///
  /// In en, this message translates to:
  /// **'Change PIN'**
  String get changeProfilePin;

  /// No description provided for @removeProfileLock.
  ///
  /// In en, this message translates to:
  /// **'Remove lock'**
  String get removeProfileLock;

  /// No description provided for @useFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint'**
  String get useFingerprint;

  /// No description provided for @changeProfile.
  ///
  /// In en, this message translates to:
  /// **'Change profile?'**
  String get changeProfile;

  /// No description provided for @chooseWhoIsWatching.
  ///
  /// In en, this message translates to:
  /// **'Choose who is watching.'**
  String get chooseWhoIsWatching;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @myList.
  ///
  /// In en, this message translates to:
  /// **'My List'**
  String get myList;

  /// No description provided for @schedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get schedule;

  /// No description provided for @pressBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Press BACK again to exit'**
  String get pressBackAgainToExit;

  /// No description provided for @pressBackAgainToExitTv.
  ///
  /// In en, this message translates to:
  /// **'Press back again to exit'**
  String get pressBackAgainToExitTv;

  /// No description provided for @selectSource.
  ///
  /// In en, this message translates to:
  /// **'Select Source'**
  String get selectSource;

  /// No description provided for @accentWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Wallpaper'**
  String get accentWallpaper;

  /// No description provided for @accentCoral.
  ///
  /// In en, this message translates to:
  /// **'Coral'**
  String get accentCoral;

  /// No description provided for @accentBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get accentBlue;

  /// No description provided for @accentViolet.
  ///
  /// In en, this message translates to:
  /// **'Violet'**
  String get accentViolet;

  /// No description provided for @accentEmerald.
  ///
  /// In en, this message translates to:
  /// **'Emerald'**
  String get accentEmerald;

  /// No description provided for @accentAmber.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get accentAmber;

  /// No description provided for @accentRose.
  ///
  /// In en, this message translates to:
  /// **'Rose'**
  String get accentRose;

  /// No description provided for @accentCyan.
  ///
  /// In en, this message translates to:
  /// **'Cyan'**
  String get accentCyan;

  /// No description provided for @accentCrimson.
  ///
  /// In en, this message translates to:
  /// **'Crimson'**
  String get accentCrimson;

  /// No description provided for @shaderOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get shaderOff;

  /// No description provided for @shaderOffDesc.
  ///
  /// In en, this message translates to:
  /// **'No enhancement'**
  String get shaderOffDesc;

  /// No description provided for @shaderSharpen.
  ///
  /// In en, this message translates to:
  /// **'Sharpen'**
  String get shaderSharpen;

  /// No description provided for @shaderSharpenDesc.
  ///
  /// In en, this message translates to:
  /// **'Restore detail — best for clean sources'**
  String get shaderSharpenDesc;

  /// No description provided for @shaderDeblur.
  ///
  /// In en, this message translates to:
  /// **'De-blur'**
  String get shaderDeblur;

  /// No description provided for @shaderDeblurDesc.
  ///
  /// In en, this message translates to:
  /// **'Softer restore — for blurry / soft sources'**
  String get shaderDeblurDesc;

  /// No description provided for @shaderDenoise.
  ///
  /// In en, this message translates to:
  /// **'Denoise'**
  String get shaderDenoise;

  /// No description provided for @shaderDenoiseDesc.
  ///
  /// In en, this message translates to:
  /// **'Clean up grain — for compressed sources'**
  String get shaderDenoiseDesc;

  /// No description provided for @shaderTierHigh.
  ///
  /// In en, this message translates to:
  /// **'High-end GPU'**
  String get shaderTierHigh;

  /// No description provided for @shaderTierHighDesc.
  ///
  /// In en, this message translates to:
  /// **'Heavier VL upscalers + HQ scaling — needs a strong GPU'**
  String get shaderTierHighDesc;

  /// No description provided for @shaderTierMid.
  ///
  /// In en, this message translates to:
  /// **'Mid-range GPU'**
  String get shaderTierMid;

  /// No description provided for @shaderTierMidDesc.
  ///
  /// In en, this message translates to:
  /// **'Light upscalers + deband — smooth on most phones'**
  String get shaderTierMidDesc;

  /// No description provided for @playerInfoResolution.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get playerInfoResolution;

  /// No description provided for @playerInfoSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get playerInfoSource;

  /// No description provided for @playerInfoQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get playerInfoQuality;

  /// No description provided for @playerInfoVideoCodec.
  ///
  /// In en, this message translates to:
  /// **'Video codec'**
  String get playerInfoVideoCodec;

  /// No description provided for @playerInfoAudioCodec.
  ///
  /// In en, this message translates to:
  /// **'Audio codec'**
  String get playerInfoAudioCodec;

  /// No description provided for @playerInfoFrameRate.
  ///
  /// In en, this message translates to:
  /// **'Frame rate'**
  String get playerInfoFrameRate;

  /// No description provided for @playerInfoVideoBitrate.
  ///
  /// In en, this message translates to:
  /// **'Video bitrate'**
  String get playerInfoVideoBitrate;

  /// No description provided for @playerInfoBuffer.
  ///
  /// In en, this message translates to:
  /// **'Buffer'**
  String get playerInfoBuffer;

  /// No description provided for @playerInfoDroppedFrames.
  ///
  /// In en, this message translates to:
  /// **'Dropped frames'**
  String get playerInfoDroppedFrames;

  /// No description provided for @playerInfoDecoder.
  ///
  /// In en, this message translates to:
  /// **'Decoder'**
  String get playerInfoDecoder;

  /// No description provided for @playerInfoSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get playerInfoSpeed;

  /// No description provided for @playerInfoAudioTrack.
  ///
  /// In en, this message translates to:
  /// **'Audio track'**
  String get playerInfoAudioTrack;

  /// No description provided for @playerInfoSubtitleTrack.
  ///
  /// In en, this message translates to:
  /// **'Subtitle track'**
  String get playerInfoSubtitleTrack;

  /// No description provided for @playerInfoAudioBoost.
  ///
  /// In en, this message translates to:
  /// **'Audio boost'**
  String get playerInfoAudioBoost;

  /// No description provided for @statusPlanToWatch.
  ///
  /// In en, this message translates to:
  /// **'Plan to Watch'**
  String get statusPlanToWatch;

  /// No description provided for @statusWatching.
  ///
  /// In en, this message translates to:
  /// **'Watching'**
  String get statusWatching;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @statusPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get statusPaused;

  /// No description provided for @statusDropped.
  ///
  /// In en, this message translates to:
  /// **'Dropped'**
  String get statusDropped;

  /// No description provided for @statusPlanning.
  ///
  /// In en, this message translates to:
  /// **'Planning'**
  String get statusPlanning;

  /// No description provided for @statusReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get statusReading;

  /// No description provided for @statusPlanToRead.
  ///
  /// In en, this message translates to:
  /// **'Plan to Read'**
  String get statusPlanToRead;

  /// No description provided for @providerHavingAMoment.
  ///
  /// In en, this message translates to:
  /// **'{name} is having a moment'**
  String providerHavingAMoment(String name);

  /// No description provided for @providerHavingAMomentBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s not answering right now. Give it a minute — or switch metadata provider in Settings.'**
  String get providerHavingAMomentBody;

  /// No description provided for @sourceNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'{name} isn\'t answering'**
  String sourceNotAnswering(String name);

  /// No description provided for @sourceNotAnsweringBody.
  ///
  /// In en, this message translates to:
  /// **'It may be down or blocking requests. Try again, or switch to another source from the top.'**
  String get sourceNotAnsweringBody;

  /// No description provided for @providerNeedsBreather.
  ///
  /// In en, this message translates to:
  /// **'{name} needs a breather'**
  String providerNeedsBreather(String name);

  /// No description provided for @providerNeedsBreatherBody.
  ///
  /// In en, this message translates to:
  /// **'We asked a bit too often. Try again in {seconds}s.'**
  String providerNeedsBreatherBody(int seconds);

  /// No description provided for @showingWhatWeHave.
  ///
  /// In en, this message translates to:
  /// **'Might be down, or your network is blocking it. Here\'s what we already had.'**
  String get showingWhatWeHave;

  /// No description provided for @titleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Title language'**
  String get titleLanguage;

  /// No description provided for @titleLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How AniList titles are shown'**
  String get titleLanguageSubtitle;

  /// No description provided for @titleLanguageNative.
  ///
  /// In en, this message translates to:
  /// **'Native'**
  String get titleLanguageNative;

  /// No description provided for @homeRowsLayout.
  ///
  /// In en, this message translates to:
  /// **'Editing'**
  String get homeRowsLayout;

  /// No description provided for @homeRows.
  ///
  /// In en, this message translates to:
  /// **'Customise Home'**
  String get homeRows;

  /// No description provided for @homeRowsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose what shows on Home'**
  String get homeRowsSubtitle;

  /// No description provided for @homeRowsFromYourLists.
  ///
  /// In en, this message translates to:
  /// **'From your lists'**
  String get homeRowsFromYourLists;

  /// No description provided for @homeRowsDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get homeRowsDiscover;

  /// No description provided for @homeRowsHelp.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Turn a row off to hide it.'**
  String get homeRowsHelp;

  /// No description provided for @homeRowTrackerContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue on {tracker}'**
  String homeRowTrackerContinue(String tracker);

  /// No description provided for @trackerCaughtUp.
  ///
  /// In en, this message translates to:
  /// **'Caught up'**
  String get trackerCaughtUp;

  /// No description provided for @homeRowNewEpisodes.
  ///
  /// In en, this message translates to:
  /// **'New Episodes'**
  String get homeRowNewEpisodes;

  /// No description provided for @modeStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get modeStreaming;

  /// No description provided for @modeManga.
  ///
  /// In en, this message translates to:
  /// **'Manga'**
  String get modeManga;

  /// No description provided for @modeNovel.
  ///
  /// In en, this message translates to:
  /// **'Novel'**
  String get modeNovel;

  /// No description provided for @relativeToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get relativeToday;

  /// No description provided for @relativeYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get relativeYesterday;

  /// No description provided for @relativeDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} day ago} other {{count} days ago}}'**
  String relativeDaysAgo(int count);

  /// No description provided for @relativeWeeksAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} week ago} other {{count} weeks ago}}'**
  String relativeWeeksAgo(int count);

  /// No description provided for @relativeMonthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} month ago} other {{count} months ago}}'**
  String relativeMonthsAgo(int count);

  /// No description provided for @relativeYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one {{count} year ago} other {{count} years ago}}'**
  String relativeYearsAgo(int count);

  /// No description provided for @bootErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Zangetsu didn\'t finish starting'**
  String get bootErrorTitle;

  /// No description provided for @bootErrorBody.
  ///
  /// In en, this message translates to:
  /// **'Something saved on this device is stopping it from opening. Nothing is lost — your account and anything synced to the cloud are safe.'**
  String get bootErrorBody;

  /// No description provided for @resetAppData.
  ///
  /// In en, this message translates to:
  /// **'Reset app data'**
  String get resetAppData;

  /// No description provided for @resetAppDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Reset app data?'**
  String get resetAppDataTitle;

  /// No description provided for @resetAppDataBody.
  ///
  /// In en, this message translates to:
  /// **'This clears what Zangetsu has saved on this device so it can start fresh.\n\nYour account and anything synced to the cloud are not touched — sign in again and your library comes back.'**
  String get resetAppDataBody;

  /// No description provided for @resetAppDataDone.
  ///
  /// In en, this message translates to:
  /// **'Close Zangetsu completely and open it again.'**
  String get resetAppDataDone;

  /// No description provided for @detailsCopied.
  ///
  /// In en, this message translates to:
  /// **'Details copied — send them to us'**
  String get detailsCopied;

  /// No description provided for @copyDetails.
  ///
  /// In en, this message translates to:
  /// **'Copy details'**
  String get copyDetails;

  /// No description provided for @goodToHaveYouHere.
  ///
  /// In en, this message translates to:
  /// **'Good to have you here.'**
  String get goodToHaveYouHere;

  /// No description provided for @onboardingIntro.
  ///
  /// In en, this message translates to:
  /// **'Anime, manga and novels — all in one app, set up your way.'**
  String get onboardingIntro;

  /// No description provided for @youChooseWhatsInside.
  ///
  /// In en, this message translates to:
  /// **'You choose what\'s inside'**
  String get youChooseWhatsInside;

  /// No description provided for @addTheSourcesYouWant.
  ///
  /// In en, this message translates to:
  /// **'Add the sources you want — here\'s how.'**
  String get addTheSourcesYouWant;

  /// No description provided for @openProviders.
  ///
  /// In en, this message translates to:
  /// **'Open Providers'**
  String get openProviders;

  /// No description provided for @pickStreamingMangaOrNovels.
  ///
  /// In en, this message translates to:
  /// **'Pick streaming, manga or novels'**
  String get pickStreamingMangaOrNovels;

  /// No description provided for @pasteInARepositoryLink.
  ///
  /// In en, this message translates to:
  /// **'Paste in a repository link'**
  String get pasteInARepositoryLink;

  /// No description provided for @browseAndGrab.
  ///
  /// In en, this message translates to:
  /// **'Browse it and grab what looks good'**
  String get browseAndGrab;

  /// No description provided for @readyWhenYouAre.
  ///
  /// In en, this message translates to:
  /// **'Ready when you are.'**
  String get readyWhenYouAre;

  /// No description provided for @addSourcesNow.
  ///
  /// In en, this message translates to:
  /// **'Add sources now'**
  String get addSourcesNow;

  /// No description provided for @illDoItLater.
  ///
  /// In en, this message translates to:
  /// **'I\'ll do it later'**
  String get illDoItLater;

  /// No description provided for @howToUseTheApp.
  ///
  /// In en, this message translates to:
  /// **'How to use the app'**
  String get howToUseTheApp;

  /// No description provided for @aFewTapsToAnything.
  ///
  /// In en, this message translates to:
  /// **'A few taps to anything.'**
  String get aFewTapsToAnything;

  /// No description provided for @findSomething.
  ///
  /// In en, this message translates to:
  /// **'Find something'**
  String get findSomething;

  /// No description provided for @watchIt.
  ///
  /// In en, this message translates to:
  /// **'Watch it'**
  String get watchIt;

  /// No description provided for @ifItWontLoad.
  ///
  /// In en, this message translates to:
  /// **'If it won\'t load'**
  String get ifItWontLoad;

  /// No description provided for @saveForOffline.
  ///
  /// In en, this message translates to:
  /// **'Save for offline'**
  String get saveForOffline;

  /// No description provided for @commonQuestions.
  ///
  /// In en, this message translates to:
  /// **'Common questions'**
  String get commonQuestions;

  /// No description provided for @noCommunityContributorsYet.
  ///
  /// In en, this message translates to:
  /// **'No community contributors yet.'**
  String get noCommunityContributorsYet;

  /// No description provided for @paged.
  ///
  /// In en, this message translates to:
  /// **'Paged'**
  String get paged;

  /// No description provided for @vertical.
  ///
  /// In en, this message translates to:
  /// **'Vertical'**
  String get vertical;

  /// No description provided for @tapZonesReset.
  ///
  /// In en, this message translates to:
  /// **'Tap zones reset'**
  String get tapZonesReset;

  /// No description provided for @noUPIAppFoundUPIIDCopiedPasteItInYourUPIApp.
  ///
  /// In en, this message translates to:
  /// **'No UPI app found — UPI ID copied, paste it in your UPI app'**
  String get noUPIAppFoundUPIIDCopiedPasteItInYourUPIApp;

  /// No description provided for @donateWithPayPal.
  ///
  /// In en, this message translates to:
  /// **'Donate with PayPal'**
  String get donateWithPayPal;

  /// No description provided for @payViaUPI.
  ///
  /// In en, this message translates to:
  /// **'Pay via UPI'**
  String get payViaUPI;

  /// No description provided for @copyUPIID.
  ///
  /// In en, this message translates to:
  /// **'Copy UPI ID'**
  String get copyUPIID;

  /// No description provided for @readingMode.
  ///
  /// In en, this message translates to:
  /// **'Reading mode'**
  String get readingMode;

  /// No description provided for @fit.
  ///
  /// In en, this message translates to:
  /// **'Fit'**
  String get fit;

  /// No description provided for @background.
  ///
  /// In en, this message translates to:
  /// **'Background'**
  String get background;

  /// No description provided for @colourFilter.
  ///
  /// In en, this message translates to:
  /// **'Colour filter'**
  String get colourFilter;

  /// No description provided for @orientationLock.
  ///
  /// In en, this message translates to:
  /// **'Orientation lock'**
  String get orientationLock;

  /// No description provided for @openEpisodesIn.
  ///
  /// In en, this message translates to:
  /// **'Open episodes in'**
  String get openEpisodesIn;

  /// No description provided for @openingLayoutWatchPage.
  ///
  /// In en, this message translates to:
  /// **'Watch page'**
  String get openingLayoutWatchPage;

  /// No description provided for @openingLayoutFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get openingLayoutFullscreen;

  /// No description provided for @watchServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get watchServer;

  /// No description provided for @watchUpNext.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get watchUpNext;

  /// No description provided for @watchAllEpisodes.
  ///
  /// In en, this message translates to:
  /// **'All episodes ({count})'**
  String watchAllEpisodes(int count);

  /// No description provided for @watchComments.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get watchComments;

  /// No description provided for @commentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No comments yet — start the conversation.'**
  String get commentsEmpty;

  /// No description provided for @commentsSignInToComment.
  ///
  /// In en, this message translates to:
  /// **'Sign in to join the conversation.'**
  String get commentsSignInToComment;

  /// No description provided for @commentsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Add a comment…'**
  String get commentsPlaceholder;

  /// No description provided for @commentsPost.
  ///
  /// In en, this message translates to:
  /// **'Post'**
  String get commentsPost;

  /// No description provided for @commentsEdited.
  ///
  /// In en, this message translates to:
  /// **'edited'**
  String get commentsEdited;

  /// No description provided for @commentsYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get commentsYou;

  /// No description provided for @commentsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete comment'**
  String get commentsDelete;

  /// No description provided for @commentsDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this comment?'**
  String get commentsDeleteConfirm;

  /// No description provided for @commentsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load comments'**
  String get commentsLoadFailed;

  /// No description provided for @commentsPostFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t post your comment'**
  String get commentsPostFailed;

  /// No description provided for @commentsJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get commentsJustNow;

  /// No description provided for @commentsMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}m ago'**
  String commentsMinutesAgo(int count);

  /// No description provided for @commentsHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}h ago'**
  String commentsHoursAgo(int count);

  /// No description provided for @commentsDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count}d ago'**
  String commentsDaysAgo(int count);

  /// No description provided for @watchEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get watchEpisodes;

  /// No description provided for @watchComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get watchComingSoon;

  /// No description provided for @watchAutoplay.
  ///
  /// In en, this message translates to:
  /// **'Auto-play'**
  String get watchAutoplay;

  /// No description provided for @watchSeeMore.
  ///
  /// In en, this message translates to:
  /// **'See more'**
  String get watchSeeMore;

  /// No description provided for @watchSeeLess.
  ///
  /// In en, this message translates to:
  /// **'See less'**
  String get watchSeeLess;

  /// No description provided for @watchReverseOrder.
  ///
  /// In en, this message translates to:
  /// **'Reverse order'**
  String get watchReverseOrder;

  /// No description provided for @doublePageLandscape.
  ///
  /// In en, this message translates to:
  /// **'Double-page (landscape)'**
  String get doublePageLandscape;

  /// No description provided for @pairFacingPagesInALandscapeSpread.
  ///
  /// In en, this message translates to:
  /// **'Pair facing pages in a landscape spread'**
  String get pairFacingPagesInALandscapeSpread;

  /// No description provided for @cropBorders.
  ///
  /// In en, this message translates to:
  /// **'Crop borders'**
  String get cropBorders;

  /// No description provided for @sharpenPages.
  ///
  /// In en, this message translates to:
  /// **'Sharpen pages'**
  String get sharpenPages;

  /// No description provided for @trimNearUniformEdgeMarginsFromAPage.
  ///
  /// In en, this message translates to:
  /// **'Trim near-uniform edge margins from a page'**
  String get trimNearUniformEdgeMarginsFromAPage;

  /// No description provided for @preloadPages.
  ///
  /// In en, this message translates to:
  /// **'Preload pages'**
  String get preloadPages;

  /// No description provided for @showPageNumber.
  ///
  /// In en, this message translates to:
  /// **'Show page number'**
  String get showPageNumber;

  /// No description provided for @keepScreenOn.
  ///
  /// In en, this message translates to:
  /// **'Keep screen on'**
  String get keepScreenOn;

  /// No description provided for @readerFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get readerFullscreen;

  /// No description provided for @tapZones.
  ///
  /// In en, this message translates to:
  /// **'Tap zones'**
  String get tapZones;

  /// No description provided for @whatTappingEachPartOfThePageDoes.
  ///
  /// In en, this message translates to:
  /// **'What tapping each part of the page does'**
  String get whatTappingEachPartOfThePageDoes;

  /// No description provided for @font.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// No description provided for @addFont.
  ///
  /// In en, this message translates to:
  /// **'Add font'**
  String get addFont;

  /// No description provided for @couldntAddFont.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add that font'**
  String get couldntAddFont;

  /// No description provided for @theme.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get theme;

  /// No description provided for @fontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get fontSize;

  /// No description provided for @lineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get lineHeight;

  /// No description provided for @margin.
  ///
  /// In en, this message translates to:
  /// **'Margin'**
  String get margin;

  /// No description provided for @justifyText.
  ///
  /// In en, this message translates to:
  /// **'Justify text'**
  String get justifyText;

  /// No description provided for @textDirection.
  ///
  /// In en, this message translates to:
  /// **'Text direction'**
  String get textDirection;

  /// No description provided for @paragraphSpacing.
  ///
  /// In en, this message translates to:
  /// **'Paragraph spacing'**
  String get paragraphSpacing;

  /// No description provided for @paginated.
  ///
  /// In en, this message translates to:
  /// **'Paginated'**
  String get paginated;

  /// No description provided for @bookStylePagesInsteadOfAContinuousScroll.
  ///
  /// In en, this message translates to:
  /// **'Book-style pages instead of a continuous scroll'**
  String get bookStylePagesInsteadOfAContinuousScroll;

  /// No description provided for @enableNSFWSources.
  ///
  /// In en, this message translates to:
  /// **'Enable NSFW sources?'**
  String get enableNSFWSources;

  /// No description provided for @showNSFWAniyomiSources.
  ///
  /// In en, this message translates to:
  /// **'Show NSFW Aniyomi sources?'**
  String get showNSFWAniyomiSources;

  /// No description provided for @incognitoMode.
  ///
  /// In en, this message translates to:
  /// **'Incognito mode'**
  String get incognitoMode;

  /// No description provided for @pauseHistoryTrackingDiscordPresence.
  ///
  /// In en, this message translates to:
  /// **'Pause history, tracking & Discord presence'**
  String get pauseHistoryTrackingDiscordPresence;

  /// No description provided for @enableNSFWSources2.
  ///
  /// In en, this message translates to:
  /// **'Enable NSFW sources'**
  String get enableNSFWSources2;

  /// No description provided for @showSourcesMarked18.
  ///
  /// In en, this message translates to:
  /// **'Show sources marked 18+'**
  String get showSourcesMarked18;

  /// No description provided for @showNSFWSources.
  ///
  /// In en, this message translates to:
  /// **'Show NSFW sources'**
  String get showNSFWSources;

  /// No description provided for @adultAniyomiExtensions.
  ///
  /// In en, this message translates to:
  /// **'Adult Aniyomi extensions'**
  String get adultAniyomiExtensions;

  /// No description provided for @opensubtitlesAPIKey.
  ///
  /// In en, this message translates to:
  /// **'OpenSubtitles API key'**
  String get opensubtitlesAPIKey;

  /// No description provided for @pasteYourKey.
  ///
  /// In en, this message translates to:
  /// **'Paste your key'**
  String get pasteYourKey;

  /// No description provided for @createAFreeKeyAtOpensubtitlesComConsumers.
  ///
  /// In en, this message translates to:
  /// **'Create a free key at opensubtitles.com → Consumers.'**
  String get createAFreeKeyAtOpensubtitlesComConsumers;

  /// No description provided for @shaderDownloadFailedCheckNetwork.
  ///
  /// In en, this message translates to:
  /// **'Shader download failed — check network'**
  String get shaderDownloadFailedCheckNetwork;

  /// No description provided for @anime4kEnhancement.
  ///
  /// In en, this message translates to:
  /// **'Anime4K Enhancement'**
  String get anime4kEnhancement;

  /// No description provided for @anime4kGPUTier.
  ///
  /// In en, this message translates to:
  /// **'Anime4K GPU tier'**
  String get anime4kGPUTier;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Cache cleared'**
  String get cacheCleared;

  /// No description provided for @videoBufferSize.
  ///
  /// In en, this message translates to:
  /// **'Video buffer size'**
  String get videoBufferSize;

  /// No description provided for @videoBufferLength.
  ///
  /// In en, this message translates to:
  /// **'Video buffer length'**
  String get videoBufferLength;

  /// No description provided for @playerInfoOverlay.
  ///
  /// In en, this message translates to:
  /// **'Player info overlay'**
  String get playerInfoOverlay;

  /// No description provided for @defaultQuality.
  ///
  /// In en, this message translates to:
  /// **'Default quality'**
  String get defaultQuality;

  /// No description provided for @videoDecoder.
  ///
  /// In en, this message translates to:
  /// **'Video decoder'**
  String get videoDecoder;

  /// No description provided for @videoRenderer.
  ///
  /// In en, this message translates to:
  /// **'Video renderer'**
  String get videoRenderer;

  /// No description provided for @defaultAudio.
  ///
  /// In en, this message translates to:
  /// **'Default audio'**
  String get defaultAudio;

  /// No description provided for @defaultSpeed.
  ///
  /// In en, this message translates to:
  /// **'Default speed'**
  String get defaultSpeed;

  /// No description provided for @doubleTapSkip.
  ///
  /// In en, this message translates to:
  /// **'Double-tap skip'**
  String get doubleTapSkip;

  /// No description provided for @closeConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Close confirmation'**
  String get closeConfirmation;

  /// No description provided for @megaskipDuration.
  ///
  /// In en, this message translates to:
  /// **'MegaSkip duration'**
  String get megaskipDuration;

  /// No description provided for @defaultPlayer.
  ///
  /// In en, this message translates to:
  /// **'Default player'**
  String get defaultPlayer;

  /// No description provided for @defaultAudioAnimeSubDub.
  ///
  /// In en, this message translates to:
  /// **'Default audio (anime sub/dub)'**
  String get defaultAudioAnimeSubDub;

  /// No description provided for @builtIn.
  ///
  /// In en, this message translates to:
  /// **'Built-in'**
  String get builtIn;

  /// No description provided for @playerControls.
  ///
  /// In en, this message translates to:
  /// **'Player controls'**
  String get playerControls;

  /// No description provided for @reorderOrHideTheButtonsOnThePlayerBar.
  ///
  /// In en, this message translates to:
  /// **'Reorder or hide the buttons on the player bar'**
  String get reorderOrHideTheButtonsOnThePlayerBar;

  /// No description provided for @resumePlayback.
  ///
  /// In en, this message translates to:
  /// **'Resume playback'**
  String get resumePlayback;

  /// No description provided for @continueFromWhereYouLeftOff.
  ///
  /// In en, this message translates to:
  /// **'Continue from where you left off'**
  String get continueFromWhereYouLeftOff;

  /// No description provided for @askBeforeJumping.
  ///
  /// In en, this message translates to:
  /// **'Ask before jumping'**
  String get askBeforeJumping;

  /// No description provided for @autoAddToMyList.
  ///
  /// In en, this message translates to:
  /// **'Auto-add to My List'**
  String get autoAddToMyList;

  /// No description provided for @addATitleToMyListWhenYouStartWatchingIt.
  ///
  /// In en, this message translates to:
  /// **'Add a title to My List when you start watching it'**
  String get addATitleToMyListWhenYouStartWatchingIt;

  /// No description provided for @autoTrack.
  ///
  /// In en, this message translates to:
  /// **'Auto-track'**
  String get autoTrack;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'confirm'**
  String get confirm;

  /// No description provided for @autoplayNextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Autoplay next episode'**
  String get autoplayNextEpisode;

  /// No description provided for @autoSkipFillerEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip filler episodes'**
  String get autoSkipFillerEpisodes;

  /// No description provided for @autoplayTrailer.
  ///
  /// In en, this message translates to:
  /// **'Autoplay trailer'**
  String get autoplayTrailer;

  /// No description provided for @playATitleSTrailerOnItsDetailPage.
  ///
  /// In en, this message translates to:
  /// **'Play a title\'s trailer on its detail page'**
  String get playATitleSTrailerOnItsDetailPage;

  /// No description provided for @playTrailersInHD.
  ///
  /// In en, this message translates to:
  /// **'Play trailers in HD'**
  String get playTrailersInHD;

  /// No description provided for @skipIntroButton.
  ///
  /// In en, this message translates to:
  /// **'Skip intro button'**
  String get skipIntroButton;

  /// No description provided for @showSkipOpeningEndingOnAnimeWhenDetected.
  ///
  /// In en, this message translates to:
  /// **'Show Skip opening/ending on anime (when detected)'**
  String get showSkipOpeningEndingOnAnimeWhenDetected;

  /// No description provided for @autoSkipOpening.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip opening'**
  String get autoSkipOpening;

  /// No description provided for @jumpPastTheOPOnItsOwnNoTap.
  ///
  /// In en, this message translates to:
  /// **'Jump past the OP on its own, no tap'**
  String get jumpPastTheOPOnItsOwnNoTap;

  /// No description provided for @autoSkipRecap.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip recap'**
  String get autoSkipRecap;

  /// No description provided for @jumpPastThePreviouslyOnRecapNoTap.
  ///
  /// In en, this message translates to:
  /// **'Jump past the \"previously on\" recap, no tap'**
  String get jumpPastThePreviouslyOnRecapNoTap;

  /// No description provided for @autoSkipEnding.
  ///
  /// In en, this message translates to:
  /// **'Auto-skip ending'**
  String get autoSkipEnding;

  /// No description provided for @jumpPastTheEDOnItsOwnNoTap.
  ///
  /// In en, this message translates to:
  /// **'Jump past the ED on its own, no tap'**
  String get jumpPastTheEDOnItsOwnNoTap;

  /// No description provided for @megaskipButton.
  ///
  /// In en, this message translates to:
  /// **'MegaSkip button'**
  String get megaskipButton;

  /// No description provided for @aJumpForwardButtonInThePlayerAnyVideo.
  ///
  /// In en, this message translates to:
  /// **'A jump-forward button in the player (any video)'**
  String get aJumpForwardButtonInThePlayerAnyVideo;

  /// No description provided for @seekButton.
  ///
  /// In en, this message translates to:
  /// **'Show video seek buttons'**
  String get seekButton;

  /// No description provided for @seekButtonDescription.
  ///
  /// In en, this message translates to:
  /// **'Show forward and backward seek buttons in the player'**
  String get seekButtonDescription;

  /// No description provided for @seekButtonDuration.
  ///
  /// In en, this message translates to:
  /// **'Seek Duration'**
  String get seekButtonDuration;

  /// No description provided for @selectSeekButtonDurationDescription.
  ///
  /// In en, this message translates to:
  /// **'Select the seek duration for the seek buttons'**
  String get selectSeekButtonDurationDescription;

  /// No description provided for @nativeTVPlayer.
  ///
  /// In en, this message translates to:
  /// **'Native TV player'**
  String get nativeTVPlayer;

  /// No description provided for @tvDecoderMode.
  ///
  /// In en, this message translates to:
  /// **'TV decoder priority'**
  String get tvDecoderMode;

  /// No description provided for @tvDecoderHardwareOnly.
  ///
  /// In en, this message translates to:
  /// **'Hardware only'**
  String get tvDecoderHardwareOnly;

  /// No description provided for @tvDecoderHardwareFirst.
  ///
  /// In en, this message translates to:
  /// **'Hardware first (software fallback)'**
  String get tvDecoderHardwareFirst;

  /// No description provided for @tvDecoderSoftwareFirst.
  ///
  /// In en, this message translates to:
  /// **'Software first (hardware fallback)'**
  String get tvDecoderSoftwareFirst;

  /// No description provided for @softwareAudioDolbyDTS.
  ///
  /// In en, this message translates to:
  /// **'Software audio (Dolby/DTS)'**
  String get softwareAudioDolbyDTS;

  /// No description provided for @seekPreviewOnline.
  ///
  /// In en, this message translates to:
  /// **'Seek preview (online)'**
  String get seekPreviewOnline;

  /// No description provided for @thumbnailsWhileScrubbingStreamsCostsExtraData.
  ///
  /// In en, this message translates to:
  /// **'Thumbnails while scrubbing streams — costs extra data'**
  String get thumbnailsWhileScrubbingStreamsCostsExtraData;

  /// No description provided for @autoPictureInPicture.
  ///
  /// In en, this message translates to:
  /// **'Auto picture-in-picture'**
  String get autoPictureInPicture;

  /// No description provided for @shrinkToAFloatingWindowWhenYouLeaveTheApp.
  ///
  /// In en, this message translates to:
  /// **'Shrink to a floating window when you leave the app'**
  String get shrinkToAFloatingWindowWhenYouLeaveTheApp;

  /// No description provided for @backgroundPlayback.
  ///
  /// In en, this message translates to:
  /// **'Background playback'**
  String get backgroundPlayback;

  /// No description provided for @keepPlayingAudioWhenYouLeaveTheApp.
  ///
  /// In en, this message translates to:
  /// **'Keep playing with a notification when you leave the app'**
  String get keepPlayingAudioWhenYouLeaveTheApp;

  /// No description provided for @showQualityLabel.
  ///
  /// In en, this message translates to:
  /// **'Show quality label'**
  String get showQualityLabel;

  /// No description provided for @plainQualityTextEG1080pOnTheTopBarRight.
  ///
  /// In en, this message translates to:
  /// **'Plain quality text (e.g. 1080p) on the top-bar right'**
  String get plainQualityTextEG1080pOnTheTopBarRight;

  /// No description provided for @gestureControls.
  ///
  /// In en, this message translates to:
  /// **'Gesture controls'**
  String get gestureControls;

  /// No description provided for @swipeLeftForBrightnessRightForVolume.
  ///
  /// In en, this message translates to:
  /// **'Swipe left for brightness, right for volume'**
  String get swipeLeftForBrightnessRightForVolume;

  /// No description provided for @swipeToSeek.
  ///
  /// In en, this message translates to:
  /// **'Swipe to seek'**
  String get swipeToSeek;

  /// No description provided for @dragLeftOrRightAcrossTheVideoToScrub.
  ///
  /// In en, this message translates to:
  /// **'Drag left or right across the video to scrub'**
  String get dragLeftOrRightAcrossTheVideoToScrub;

  /// No description provided for @holdFor2Speed.
  ///
  /// In en, this message translates to:
  /// **'Hold for 2× speed'**
  String get holdFor2Speed;

  /// No description provided for @longPressTheVideoToPlayAt2WhileHeld.
  ///
  /// In en, this message translates to:
  /// **'Long-press the video to play at 2× while held'**
  String get longPressTheVideoToPlayAt2WhileHeld;

  /// No description provided for @clearImageVideoCache.
  ///
  /// In en, this message translates to:
  /// **'Clear image & video cache'**
  String get clearImageVideoCache;

  /// No description provided for @styledSubtitlesLibass.
  ///
  /// In en, this message translates to:
  /// **'Styled subtitles (libass)'**
  String get styledSubtitlesLibass;

  /// No description provided for @subtitleStyle.
  ///
  /// In en, this message translates to:
  /// **'Subtitle style'**
  String get subtitleStyle;

  /// No description provided for @requiredForOnlineSubtitleSearch.
  ///
  /// In en, this message translates to:
  /// **'Required for online subtitle search'**
  String get requiredForOnlineSubtitleSearch;

  /// No description provided for @subtitleLanguage.
  ///
  /// In en, this message translates to:
  /// **'Subtitle language'**
  String get subtitleLanguage;

  /// No description provided for @autoDownloadSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Auto-download subtitles'**
  String get autoDownloadSubtitles;

  /// No description provided for @whenTheSourceHasNoSubtitleInYourLanguage.
  ///
  /// In en, this message translates to:
  /// **'When the source has no subtitle in your language'**
  String get whenTheSourceHasNoSubtitleInYourLanguage;

  /// No description provided for @autoTranslateSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Auto-translate subtitles'**
  String get autoTranslateSubtitles;

  /// No description provided for @translateToYourLanguageOnPlayWhenTheSourceHasNone.
  ///
  /// In en, this message translates to:
  /// **'Translate to your language on play (when the source has none)'**
  String get translateToYourLanguageOnPlayWhenTheSourceHasNone;

  /// No description provided for @translateSubtitlesTo.
  ///
  /// In en, this message translates to:
  /// **'Translate subtitles to'**
  String get translateSubtitlesTo;

  /// No description provided for @pickALanguage.
  ///
  /// In en, this message translates to:
  /// **'Pick a language'**
  String get pickALanguage;

  /// No description provided for @customColour.
  ///
  /// In en, this message translates to:
  /// **'Custom colour'**
  String get customColour;

  /// No description provided for @backgroundImage.
  ///
  /// In en, this message translates to:
  /// **'Background image'**
  String get backgroundImage;

  /// No description provided for @backgroundImageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show your own picture behind the app'**
  String get backgroundImageSubtitle;

  /// No description provided for @backgroundImageOpacity.
  ///
  /// In en, this message translates to:
  /// **'Background opacity'**
  String get backgroundImageOpacity;

  /// No description provided for @backgroundImageRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove background image'**
  String get backgroundImageRemove;

  /// No description provided for @materialYou.
  ///
  /// In en, this message translates to:
  /// **'Material You'**
  String get materialYou;

  /// No description provided for @tvMouseMode.
  ///
  /// In en, this message translates to:
  /// **'Mouse mode'**
  String get tvMouseMode;

  /// No description provided for @tvMouseModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show a pointer on TV to click and drag'**
  String get tvMouseModeSubtitle;

  /// No description provided for @coloursFromYourWallpaper.
  ///
  /// In en, this message translates to:
  /// **'Colours from your wallpaper'**
  String get coloursFromYourWallpaper;

  /// No description provided for @pureBlackBackground.
  ///
  /// In en, this message translates to:
  /// **'Pure black background'**
  String get pureBlackBackground;

  /// No description provided for @trueBlackForOLED.
  ///
  /// In en, this message translates to:
  /// **'True black for OLED'**
  String get trueBlackForOLED;

  /// No description provided for @posterBadges.
  ///
  /// In en, this message translates to:
  /// **'Poster badges'**
  String get posterBadges;

  /// No description provided for @qualityAndSubDubBadges.
  ///
  /// In en, this message translates to:
  /// **'Score, quality and Sub/Dub badges'**
  String get qualityAndSubDubBadges;

  /// No description provided for @animateLists.
  ///
  /// In en, this message translates to:
  /// **'Animate lists'**
  String get animateLists;

  /// No description provided for @cardsFadeInAsYouScroll.
  ///
  /// In en, this message translates to:
  /// **'Cards fade in as you scroll'**
  String get cardsFadeInAsYouScroll;

  /// No description provided for @animationStyle.
  ///
  /// In en, this message translates to:
  /// **'Animation style'**
  String get animationStyle;

  /// No description provided for @turnOffMaterialYouToPickAColourYourself.
  ///
  /// In en, this message translates to:
  /// **'Turn off Material You to pick a colour yourself'**
  String get turnOffMaterialYouToPickAColourYourself;

  /// No description provided for @downloadsZangetsu.
  ///
  /// In en, this message translates to:
  /// **'Downloads › Zangetsu'**
  String get downloadsZangetsu;

  /// No description provided for @removableDrive.
  ///
  /// In en, this message translates to:
  /// **'Removable drive'**
  String get removableDrive;

  /// No description provided for @chooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Choose folder…'**
  String get chooseFolder;

  /// No description provided for @resetToDefault.
  ///
  /// In en, this message translates to:
  /// **'Reset to default'**
  String get resetToDefault;

  /// No description provided for @connected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get connected;

  /// No description provided for @imageCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Image cache cleared'**
  String get imageCacheCleared;

  /// No description provided for @providerCacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Provider cache cleared'**
  String get providerCacheCleared;

  /// No description provided for @clearImageCache.
  ///
  /// In en, this message translates to:
  /// **'Clear image cache'**
  String get clearImageCache;

  /// No description provided for @clearProviderCache.
  ///
  /// In en, this message translates to:
  /// **'Clear provider cache'**
  String get clearProviderCache;

  /// No description provided for @showTitleE2.
  ///
  /// In en, this message translates to:
  /// **'Show title · E2'**
  String get showTitleE2;

  /// No description provided for @pinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinned;

  /// No description provided for @exoplayerSpikeDev.
  ///
  /// In en, this message translates to:
  /// **'ExoPlayer spike (dev)'**
  String get exoplayerSpikeDev;

  /// No description provided for @sp0TestSurfaceViewPlaybackSmoothness.
  ///
  /// In en, this message translates to:
  /// **'SP0 — test SurfaceView playback smoothness'**
  String get sp0TestSurfaceViewPlaybackSmoothness;

  /// No description provided for @pasteDiscordToken.
  ///
  /// In en, this message translates to:
  /// **'Paste Discord token'**
  String get pasteDiscordToken;

  /// No description provided for @yourDiscordUserToken.
  ///
  /// In en, this message translates to:
  /// **'Your Discord user token'**
  String get yourDiscordUserToken;

  /// No description provided for @pasteToken.
  ///
  /// In en, this message translates to:
  /// **'Paste token'**
  String get pasteToken;

  /// No description provided for @useMobileDataForTorrents.
  ///
  /// In en, this message translates to:
  /// **'Use mobile data for torrents'**
  String get useMobileDataForTorrents;

  /// No description provided for @discordConnected.
  ///
  /// In en, this message translates to:
  /// **'Discord connected'**
  String get discordConnected;

  /// No description provided for @disconnectDiscord.
  ///
  /// In en, this message translates to:
  /// **'Disconnect Discord?'**
  String get disconnectDiscord;

  /// No description provided for @notConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get notConfigured;

  /// No description provided for @aDiscordApplicationIDMustBeSetInTheBuildFirst.
  ///
  /// In en, this message translates to:
  /// **'A Discord Application ID must be set in the build first.'**
  String get aDiscordApplicationIDMustBeSetInTheBuildFirst;

  /// No description provided for @richPresence.
  ///
  /// In en, this message translates to:
  /// **'Rich Presence'**
  String get richPresence;

  /// No description provided for @showWhatYouReWatchingOnYourProfile.
  ///
  /// In en, this message translates to:
  /// **'Show what you\'re watching on your profile'**
  String get showWhatYouReWatchingOnYourProfile;

  /// No description provided for @signInToLinkYourAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in to link your account'**
  String get signInToLinkYourAccount;

  /// No description provided for @autoSync.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync'**
  String get autoSync;

  /// No description provided for @disconnectingHereOnlySignsThisTrackerOutOnTheTVYourPhoneStaysConnected.
  ///
  /// In en, this message translates to:
  /// **'Disconnecting here only signs this tracker out on the TV — your phone stays connected.'**
  String
  get disconnectingHereOnlySignsThisTrackerOutOnTheTVYourPhoneStaysConnected;

  /// No description provided for @continueWatching.
  ///
  /// In en, this message translates to:
  /// **'Continue Watching'**
  String get continueWatching;

  /// No description provided for @continueReading.
  ///
  /// In en, this message translates to:
  /// **'Continue Reading'**
  String get continueReading;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @libraryLabel.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryLabel;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @newCategory.
  ///
  /// In en, this message translates to:
  /// **'New category'**
  String get newCategory;

  /// No description provided for @personaGym.
  ///
  /// In en, this message translates to:
  /// **'Persona, Gym, …'**
  String get personaGym;

  /// No description provided for @deleteCategory.
  ///
  /// In en, this message translates to:
  /// **'Delete category'**
  String get deleteCategory;

  /// No description provided for @yourTitlesStayOnlyTheLabelGoes.
  ///
  /// In en, this message translates to:
  /// **'Your titles stay — only the label goes'**
  String get yourTitlesStayOnlyTheLabelGoes;

  /// No description provided for @renameCategory.
  ///
  /// In en, this message translates to:
  /// **'Rename category'**
  String get renameCategory;

  /// No description provided for @manageTrackers.
  ///
  /// In en, this message translates to:
  /// **'Manage trackers'**
  String get manageTrackers;

  /// No description provided for @trackers.
  ///
  /// In en, this message translates to:
  /// **'Trackers'**
  String get trackers;

  /// No description provided for @showLabel.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showLabel;

  /// No description provided for @couldnTLoadPullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load — pull to refresh'**
  String get couldnTLoadPullToRefresh;

  /// No description provided for @noTitlesInThisList.
  ///
  /// In en, this message translates to:
  /// **'No titles in this list'**
  String get noTitlesInThisList;

  /// No description provided for @signInToBuildYourList.
  ///
  /// In en, this message translates to:
  /// **'Sign in to build your list'**
  String get signInToBuildYourList;

  /// No description provided for @titlesYouAddAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Titles you add appear here'**
  String get titlesYouAddAppearHere;

  /// No description provided for @couldnTLoadTryAgainFromSettings.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t load — try again from Settings'**
  String get couldnTLoadTryAgainFromSettings;

  /// No description provided for @search2.
  ///
  /// In en, this message translates to:
  /// **'Search…'**
  String get search2;

  /// No description provided for @voiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Voice search'**
  String get voiceSearch;

  /// No description provided for @voiceSearchListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get voiceSearchListening;

  /// No description provided for @voiceSearchPreparing.
  ///
  /// In en, this message translates to:
  /// **'Getting ready…'**
  String get voiceSearchPreparing;

  /// No description provided for @voiceSearchProcessing.
  ///
  /// In en, this message translates to:
  /// **'Finding the words…'**
  String get voiceSearchProcessing;

  /// No description provided for @voiceSearchPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow microphone access to use voice search.'**
  String get voiceSearchPermission;

  /// No description provided for @voiceSearchSpeechPermission.
  ///
  /// In en, this message translates to:
  /// **'Allow speech recognition in Settings to use voice search.'**
  String get voiceSearchSpeechPermission;

  /// No description provided for @voiceSearchTypingAvailable.
  ///
  /// In en, this message translates to:
  /// **'You can still type your search.'**
  String get voiceSearchTypingAvailable;

  /// No description provided for @voiceSearchServiceNotice.
  ///
  /// In en, this message translates to:
  /// **'Voice recognition uses your device’s speech service.'**
  String get voiceSearchServiceNotice;

  /// No description provided for @voiceSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Voice search failed. Please try again.'**
  String get voiceSearchFailed;

  /// No description provided for @voiceSearchNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t hear a title. Please try speaking again.'**
  String get voiceSearchNoMatch;

  /// No description provided for @allSources.
  ///
  /// In en, this message translates to:
  /// **'All sources'**
  String get allSources;

  /// No description provided for @currentSource.
  ///
  /// In en, this message translates to:
  /// **'Current source'**
  String get currentSource;

  /// No description provided for @searchFailedTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Search failed — try again'**
  String get searchFailedTryAgain;

  /// No description provided for @searchForSomethingToWatch.
  ///
  /// In en, this message translates to:
  /// **'Search for something to watch'**
  String get searchForSomethingToWatch;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @clearSearchHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear search history'**
  String get clearSearchHistory;

  /// No description provided for @checkTheSpellingOrTryADifferentTitle.
  ///
  /// In en, this message translates to:
  /// **'Check the spelling or try a different title.'**
  String get checkTheSpellingOrTryADifferentTitle;

  /// No description provided for @browseSources.
  ///
  /// In en, this message translates to:
  /// **'Browse sources'**
  String get browseSources;

  /// No description provided for @thisSourceHasNoFilters.
  ///
  /// In en, this message translates to:
  /// **'This source has no filters'**
  String get thisSourceHasNoFilters;

  /// No description provided for @searchIn.
  ///
  /// In en, this message translates to:
  /// **'Search in'**
  String get searchIn;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @sourceFilters.
  ///
  /// In en, this message translates to:
  /// **'Source filters'**
  String get sourceFilters;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @topPicks.
  ///
  /// In en, this message translates to:
  /// **'Top picks'**
  String get topPicks;

  /// No description provided for @anime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get anime;

  /// No description provided for @moviesSeries.
  ///
  /// In en, this message translates to:
  /// **'Movies & Series'**
  String get moviesSeries;

  /// No description provided for @noSourcesInstalled.
  ///
  /// In en, this message translates to:
  /// **'No sources installed'**
  String get noSourcesInstalled;

  /// No description provided for @fromYourResults.
  ///
  /// In en, this message translates to:
  /// **'· from your results'**
  String get fromYourResults;

  /// No description provided for @any.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get any;

  /// No description provided for @someSourcesDonTProvideGenres.
  ///
  /// In en, this message translates to:
  /// **'some sources don\'t provide genres'**
  String get someSourcesDonTProvideGenres;

  /// No description provided for @searchInSources.
  ///
  /// In en, this message translates to:
  /// **'Search in sources'**
  String get searchInSources;

  /// No description provided for @turnAllOff.
  ///
  /// In en, this message translates to:
  /// **'Turn all off'**
  String get turnAllOff;

  /// No description provided for @extensionsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Extensions updated'**
  String get extensionsUpdated;

  /// No description provided for @incognito.
  ///
  /// In en, this message translates to:
  /// **'Incognito'**
  String get incognito;

  /// No description provided for @reconnectToSync.
  ///
  /// In en, this message translates to:
  /// **'Reconnect to sync'**
  String get reconnectToSync;

  /// No description provided for @yourSessionExpiredTapToSignInAndSyncYourLibrary.
  ///
  /// In en, this message translates to:
  /// **'Your session expired — tap to sign in and sync your library.'**
  String get yourSessionExpiredTapToSignInAndSyncYourLibrary;

  /// No description provided for @solveCloudflare.
  ///
  /// In en, this message translates to:
  /// **'Solve Cloudflare'**
  String get solveCloudflare;

  /// No description provided for @switchSource.
  ///
  /// In en, this message translates to:
  /// **'Switch source'**
  String get switchSource;

  /// No description provided for @moviesTV.
  ///
  /// In en, this message translates to:
  /// **'Movies & TV'**
  String get moviesTV;

  /// No description provided for @couldnTLoadComingSoonPullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load coming soon — pull to refresh.'**
  String get couldnTLoadComingSoonPullToRefresh;

  /// No description provided for @streamURL.
  ///
  /// In en, this message translates to:
  /// **'Stream URL'**
  String get streamURL;

  /// No description provided for @exoplayerSurfaceViewSpikeSP0.
  ///
  /// In en, this message translates to:
  /// **'ExoPlayer SurfaceView spike (SP0)'**
  String get exoplayerSurfaceViewSpikeSP0;

  /// No description provided for @episodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get episodes;

  /// No description provided for @season.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get season;

  /// No description provided for @jumpToEpisode.
  ///
  /// In en, this message translates to:
  /// **'Jump to episode…'**
  String get jumpToEpisode;

  /// No description provided for @preferredLanguage.
  ///
  /// In en, this message translates to:
  /// **'Preferred language…'**
  String get preferredLanguage;

  /// No description provided for @searchOnline.
  ///
  /// In en, this message translates to:
  /// **'Search online…'**
  String get searchOnline;

  /// No description provided for @onlineSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Online subtitles'**
  String get onlineSubtitles;

  /// No description provided for @audioSubs.
  ///
  /// In en, this message translates to:
  /// **'Audio & Subs'**
  String get audioSubs;

  /// No description provided for @nextEpisode.
  ///
  /// In en, this message translates to:
  /// **'Next Episode'**
  String get nextEpisode;

  /// No description provided for @colour.
  ///
  /// In en, this message translates to:
  /// **'Colour'**
  String get colour;

  /// No description provided for @snapshot.
  ///
  /// In en, this message translates to:
  /// **'Snapshot'**
  String get snapshot;

  /// No description provided for @sleepTimer.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer'**
  String get sleepTimer;

  /// No description provided for @pictureInPicture.
  ///
  /// In en, this message translates to:
  /// **'Picture-in-picture'**
  String get pictureInPicture;

  /// No description provided for @cast.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get cast;

  /// No description provided for @playbackStats.
  ///
  /// In en, this message translates to:
  /// **'Playback stats'**
  String get playbackStats;

  /// No description provided for @sleepTimerOn.
  ///
  /// In en, this message translates to:
  /// **'Sleep timer on'**
  String get sleepTimerOn;

  /// No description provided for @lockControls.
  ///
  /// In en, this message translates to:
  /// **'Lock controls'**
  String get lockControls;

  /// No description provided for @chat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chat;

  /// No description provided for @previousEpisode.
  ///
  /// In en, this message translates to:
  /// **'Previous episode'**
  String get previousEpisode;

  /// No description provided for @nextEpisode2.
  ///
  /// In en, this message translates to:
  /// **'Next episode'**
  String get nextEpisode2;

  /// No description provided for @translated.
  ///
  /// In en, this message translates to:
  /// **'Translated'**
  String get translated;

  /// No description provided for @thisSourceCanTBeCastTryAnotherSource.
  ///
  /// In en, this message translates to:
  /// **'This source can\'t be cast — try another source.'**
  String get thisSourceCanTBeCastTryAnotherSource;

  /// No description provided for @rewind10Seconds.
  ///
  /// In en, this message translates to:
  /// **'Rewind 10 seconds'**
  String get rewind10Seconds;

  /// No description provided for @forward10Seconds.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get forward10Seconds;

  /// No description provided for @stopCasting.
  ///
  /// In en, this message translates to:
  /// **'Stop casting'**
  String get stopCasting;

  /// No description provided for @usingTheBuiltInPlayerForThisSource.
  ///
  /// In en, this message translates to:
  /// **'Using the built-in player for this source.'**
  String get usingTheBuiltInPlayerForThisSource;

  /// No description provided for @closeVideo.
  ///
  /// In en, this message translates to:
  /// **'Close video?'**
  String get closeVideo;

  /// No description provided for @areYouSureYouWantToCloseTheVideo.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to close the video?'**
  String get areYouSureYouWantToCloseTheVideo;

  /// No description provided for @downloadInSettings.
  ///
  /// In en, this message translates to:
  /// **'Download in Settings'**
  String get downloadInSettings;

  /// No description provided for @getTheAnime4KShaders06MBThenTurnItOn.
  ///
  /// In en, this message translates to:
  /// **'Get the Anime4K shaders (~0.6 MB), then turn it on'**
  String get getTheAnime4KShaders06MBThenTurnItOn;

  /// No description provided for @gpuTIER.
  ///
  /// In en, this message translates to:
  /// **'GPU TIER'**
  String get gpuTIER;

  /// No description provided for @endOfEpisode.
  ///
  /// In en, this message translates to:
  /// **'End of episode'**
  String get endOfEpisode;

  /// No description provided for @closeAppWhenTimerEnds.
  ///
  /// In en, this message translates to:
  /// **'Close app when timer ends'**
  String get closeAppWhenTimerEnds;

  /// No description provided for @exitTheAppToSaveBattery.
  ///
  /// In en, this message translates to:
  /// **'Exit the app to save battery'**
  String get exitTheAppToSaveBattery;

  /// No description provided for @playNow.
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get playNow;

  /// No description provided for @skipRecap.
  ///
  /// In en, this message translates to:
  /// **'Skip recap'**
  String get skipRecap;

  /// No description provided for @unlockControls.
  ///
  /// In en, this message translates to:
  /// **'Unlock controls'**
  String get unlockControls;

  /// No description provided for @tapToUnlock.
  ///
  /// In en, this message translates to:
  /// **'Tap to unlock'**
  String get tapToUnlock;

  /// No description provided for @subtitleDelay.
  ///
  /// In en, this message translates to:
  /// **'Subtitle delay'**
  String get subtitleDelay;

  /// No description provided for @audioDelay.
  ///
  /// In en, this message translates to:
  /// **'Audio delay'**
  String get audioDelay;

  /// No description provided for @androidPlayer.
  ///
  /// In en, this message translates to:
  /// **'Android Player (Experimental)'**
  String get androidPlayer;

  /// No description provided for @androidPlayerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Android Player could not start'**
  String get androidPlayerUnavailable;

  /// No description provided for @audioNormalization.
  ///
  /// In en, this message translates to:
  /// **'Audio normalization'**
  String get audioNormalization;

  /// No description provided for @audioFx.
  ///
  /// In en, this message translates to:
  /// **'Sound profile'**
  String get audioFx;

  /// No description provided for @audioFxNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get audioFxNight;

  /// No description provided for @audioFxCinema.
  ///
  /// In en, this message translates to:
  /// **'Cinema'**
  String get audioFxCinema;

  /// No description provided for @audioFxVocal.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get audioFxVocal;

  /// No description provided for @playerSkin.
  ///
  /// In en, this message translates to:
  /// **'Player skin'**
  String get playerSkin;

  /// No description provided for @skinClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get skinClassic;

  /// No description provided for @skinGlass.
  ///
  /// In en, this message translates to:
  /// **'Glass'**
  String get skinGlass;

  /// No description provided for @skinMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get skinMinimal;

  /// No description provided for @searchSubtitlesOnline.
  ///
  /// In en, this message translates to:
  /// **'Search subtitles online'**
  String get searchSubtitlesOnline;

  /// No description provided for @loadFromFile.
  ///
  /// In en, this message translates to:
  /// **'Load from file…'**
  String get loadFromFile;

  /// No description provided for @exportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Export subtitle…'**
  String get exportSubtitle;

  /// No description provided for @exportSubtitleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save the loaded caption as an .srt in Downloads'**
  String get exportSubtitleSubtitle;

  /// No description provided for @subtitleSavedToDownloads.
  ///
  /// In en, this message translates to:
  /// **'Subtitle saved to Downloads'**
  String get subtitleSavedToDownloads;

  /// No description provided for @couldNotSaveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the subtitle'**
  String get couldNotSaveSubtitle;

  /// No description provided for @noSubtitleToExport.
  ///
  /// In en, this message translates to:
  /// **'No subtitle loaded to export'**
  String get noSubtitleToExport;

  /// No description provided for @removeHearingImpaired.
  ///
  /// In en, this message translates to:
  /// **'Remove sound effects'**
  String get removeHearingImpaired;

  /// No description provided for @removeHearingImpairedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Strip [sound effects] and ♪ music ♪ before translating'**
  String get removeHearingImpairedSubtitle;

  /// No description provided for @translateSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Translate subtitles…'**
  String get translateSubtitles;

  /// No description provided for @imdb.
  ///
  /// In en, this message translates to:
  /// **'IMDb'**
  String get imdb;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language:'**
  String get language;

  /// No description provided for @movieOrShowTitle.
  ///
  /// In en, this message translates to:
  /// **'Movie or show title'**
  String get movieOrShowTitle;

  /// No description provided for @theQuickBrownFox.
  ///
  /// In en, this message translates to:
  /// **'The quick brown fox'**
  String get theQuickBrownFox;

  /// No description provided for @seekBar.
  ///
  /// In en, this message translates to:
  /// **'Seek bar'**
  String get seekBar;

  /// No description provided for @autoScrollSettings.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll settings'**
  String get autoScrollSettings;

  /// No description provided for @autoScroll.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll'**
  String get autoScroll;

  /// No description provided for @touchThePageToPauseItPicksUpAgainWhenYouLetGo.
  ///
  /// In en, this message translates to:
  /// **'Touch the page to pause — it picks up again when you let go.'**
  String get touchThePageToPauseItPicksUpAgainWhenYouLetGo;

  /// No description provided for @floatingButton.
  ///
  /// In en, this message translates to:
  /// **'Floating button'**
  String get floatingButton;

  /// No description provided for @nextChapter.
  ///
  /// In en, this message translates to:
  /// **'Next chapter'**
  String get nextChapter;

  /// No description provided for @orKeepPulling.
  ///
  /// In en, this message translates to:
  /// **'or keep pulling'**
  String get orKeepPulling;

  /// No description provided for @thatSTheLastChapter.
  ///
  /// In en, this message translates to:
  /// **'That\'s the last chapter.'**
  String get thatSTheLastChapter;

  /// No description provided for @readerSettings.
  ///
  /// In en, this message translates to:
  /// **'Reader settings'**
  String get readerSettings;

  /// No description provided for @noOtherChaptersLoadedYet.
  ///
  /// In en, this message translates to:
  /// **'No other chapters loaded yet'**
  String get noOtherChaptersLoadedYet;

  /// No description provided for @chapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get chapters;

  /// No description provided for @direction.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get direction;

  /// No description provided for @autoWebtoonMode.
  ///
  /// In en, this message translates to:
  /// **'Auto webtoon mode'**
  String get autoWebtoonMode;

  /// No description provided for @pullToChangeChapter.
  ///
  /// In en, this message translates to:
  /// **'Pull to change chapter'**
  String get pullToChangeChapter;

  /// No description provided for @volumeKeysTurnPages.
  ///
  /// In en, this message translates to:
  /// **'Volume keys turn pages'**
  String get volumeKeysTurnPages;

  /// No description provided for @invertVolumeKeys.
  ///
  /// In en, this message translates to:
  /// **'Invert volume keys'**
  String get invertVolumeKeys;

  /// No description provided for @brightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get brightness;

  /// No description provided for @previousChapter.
  ///
  /// In en, this message translates to:
  /// **'Previous chapter'**
  String get previousChapter;

  /// No description provided for @thisTitle.
  ///
  /// In en, this message translates to:
  /// **'This title'**
  String get thisTitle;

  /// No description provided for @nextChapter2.
  ///
  /// In en, this message translates to:
  /// **'Next chapter →'**
  String get nextChapter2;

  /// No description provided for @textSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get textSize;

  /// No description provided for @appliesStraightAway.
  ///
  /// In en, this message translates to:
  /// **'Applies straight away'**
  String get appliesStraightAway;

  /// No description provided for @left.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get left;

  /// No description provided for @justify.
  ///
  /// In en, this message translates to:
  /// **'Justify'**
  String get justify;

  /// No description provided for @ltr.
  ///
  /// In en, this message translates to:
  /// **'LTR'**
  String get ltr;

  /// No description provided for @rtl.
  ///
  /// In en, this message translates to:
  /// **'RTL'**
  String get rtl;

  /// No description provided for @letterSpacing.
  ///
  /// In en, this message translates to:
  /// **'Letter spacing'**
  String get letterSpacing;

  /// No description provided for @wordSpacing.
  ///
  /// In en, this message translates to:
  /// **'Word spacing'**
  String get wordSpacing;

  /// No description provided for @alignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get alignment;

  /// No description provided for @a.
  ///
  /// In en, this message translates to:
  /// **'A'**
  String get a;

  /// No description provided for @searchEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Search episodes'**
  String get searchEpisodes;

  /// No description provided for @titleOrEpisodeNumber.
  ///
  /// In en, this message translates to:
  /// **'Title or episode number'**
  String get titleOrEpisodeNumber;

  /// No description provided for @failedToLoadThisTitle.
  ///
  /// In en, this message translates to:
  /// **'Failed to load this title'**
  String get failedToLoadThisTitle;

  /// No description provided for @offlineTitle.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline'**
  String get offlineTitle;

  /// No description provided for @offlineBody.
  ///
  /// In en, this message translates to:
  /// **'Check your connection and try again.'**
  String get offlineBody;

  /// No description provided for @changeStatus.
  ///
  /// In en, this message translates to:
  /// **'Change status'**
  String get changeStatus;

  /// No description provided for @tracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking'**
  String get tracking;

  /// No description provided for @noEpisodesAvailableFromThisSource.
  ///
  /// In en, this message translates to:
  /// **'No episodes available from this source'**
  String get noEpisodesAvailableFromThisSource;

  /// No description provided for @episodesNotYetAired.
  ///
  /// In en, this message translates to:
  /// **'Episodes not yet aired — check back later'**
  String get episodesNotYetAired;

  /// No description provided for @noEpisodesMatchYourSearch.
  ///
  /// In en, this message translates to:
  /// **'No episodes match your search'**
  String get noEpisodesMatchYourSearch;

  /// No description provided for @everyChapterIsAlreadyDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Every chapter is already downloaded'**
  String get everyChapterIsAlreadyDownloaded;

  /// No description provided for @downloadChapters.
  ///
  /// In en, this message translates to:
  /// **'Download chapters'**
  String get downloadChapters;

  /// No description provided for @thisWillTakeAWhileAndUseALotOfStorage.
  ///
  /// In en, this message translates to:
  /// **'This will take a while and use a lot of storage'**
  String get thisWillTakeAWhileAndUseALotOfStorage;

  /// No description provided for @findEpisode.
  ///
  /// In en, this message translates to:
  /// **'Find episode'**
  String get findEpisode;

  /// No description provided for @findChapter.
  ///
  /// In en, this message translates to:
  /// **'Find chapter'**
  String get findChapter;

  /// No description provided for @refreshChapters.
  ///
  /// In en, this message translates to:
  /// **'Refresh chapters'**
  String get refreshChapters;

  /// No description provided for @refreshEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Refresh episodes'**
  String get refreshEpisodes;

  /// No description provided for @reverseList.
  ///
  /// In en, this message translates to:
  /// **'Reverse list'**
  String get reverseList;

  /// No description provided for @seasons.
  ///
  /// In en, this message translates to:
  /// **'Seasons'**
  String get seasons;

  /// No description provided for @goToEpisode.
  ///
  /// In en, this message translates to:
  /// **'Go to episode'**
  String get goToEpisode;

  /// No description provided for @episodeNumber.
  ///
  /// In en, this message translates to:
  /// **'Episode number'**
  String get episodeNumber;

  /// No description provided for @cancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// No description provided for @downloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get downloaded;

  /// No description provided for @downloadChapter.
  ///
  /// In en, this message translates to:
  /// **'Download chapter'**
  String get downloadChapter;

  /// No description provided for @deleteDownload.
  ///
  /// In en, this message translates to:
  /// **'Delete download'**
  String get deleteDownload;

  /// No description provided for @resumeDownload.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get resumeDownload;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @studio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get studio;

  /// No description provided for @genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genres;

  /// No description provided for @synopsis.
  ///
  /// In en, this message translates to:
  /// **'Synopsis'**
  String get synopsis;

  /// No description provided for @readMore.
  ///
  /// In en, this message translates to:
  /// **'Read more'**
  String get readMore;

  /// No description provided for @downloadChooseServer.
  ///
  /// In en, this message translates to:
  /// **'Download · choose server'**
  String get downloadChooseServer;

  /// No description provided for @noDownloadSourcesFound.
  ///
  /// In en, this message translates to:
  /// **'No download sources found'**
  String get noDownloadSourcesFound;

  /// No description provided for @audio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get audio;

  /// No description provided for @noEpisodesMatch.
  ///
  /// In en, this message translates to:
  /// **'No episodes match'**
  String get noEpisodesMatch;

  /// No description provided for @selectEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Select episodes'**
  String get selectEpisodes;

  /// No description provided for @startFrom.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get startFrom;

  /// No description provided for @jumpToEpisode2.
  ///
  /// In en, this message translates to:
  /// **'Jump to episode'**
  String get jumpToEpisode2;

  /// No description provided for @downloadEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Download episodes'**
  String get downloadEpisodes;

  /// No description provided for @noEpisodes.
  ///
  /// In en, this message translates to:
  /// **'No episodes'**
  String get noEpisodes;

  /// No description provided for @dub2.
  ///
  /// In en, this message translates to:
  /// **'dub'**
  String get dub2;

  /// No description provided for @autoBestAvailable.
  ///
  /// In en, this message translates to:
  /// **'Auto · best available'**
  String get autoBestAvailable;

  /// No description provided for @linksReloaded.
  ///
  /// In en, this message translates to:
  /// **'Links reloaded'**
  String get linksReloaded;

  /// No description provided for @noSourcesFoundForThisEpisode.
  ///
  /// In en, this message translates to:
  /// **'No sources found for this episode'**
  String get noSourcesFoundForThisEpisode;

  /// No description provided for @starring.
  ///
  /// In en, this message translates to:
  /// **'Starring'**
  String get starring;

  /// No description provided for @creators.
  ///
  /// In en, this message translates to:
  /// **'Creators'**
  String get creators;

  /// No description provided for @notify.
  ///
  /// In en, this message translates to:
  /// **'Notify'**
  String get notify;

  /// No description provided for @stopAlerts.
  ///
  /// In en, this message translates to:
  /// **'Stop alerts'**
  String get stopAlerts;

  /// No description provided for @trackedEditStatusScoreProgress.
  ///
  /// In en, this message translates to:
  /// **'Tracked — edit status, score & progress'**
  String get trackedEditStatusScoreProgress;

  /// No description provided for @openSourceSite.
  ///
  /// In en, this message translates to:
  /// **'Open source site'**
  String get openSourceSite;

  /// No description provided for @signInToSource.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signInToSource;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @signInToSyncYourListAcrossDevices.
  ///
  /// In en, this message translates to:
  /// **'Sign in to sync your list across devices.'**
  String get signInToSyncYourListAcrossDevices;

  /// No description provided for @logIn.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get logIn;

  /// No description provided for @passwordMustBeAtLeast8Characters.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get passwordMustBeAtLeast8Characters;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get createAccount;

  /// No description provided for @saveYourListAndContinueWatchingAnywhere.
  ///
  /// In en, this message translates to:
  /// **'Save your list and continue watching anywhere.'**
  String get saveYourListAndContinueWatchingAnywhere;

  /// No description provided for @notSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get notSignedIn;

  /// No description provided for @haveTheApp.
  ///
  /// In en, this message translates to:
  /// **'Have the app?'**
  String get haveTheApp;

  /// No description provided for @openZangetsuOnYourNphoneAndScan.
  ///
  /// In en, this message translates to:
  /// **'Open Zangetsu on your\\nphone and scan'**
  String get openZangetsuOnYourNphoneAndScan;

  /// No description provided for @noApp.
  ///
  /// In en, this message translates to:
  /// **'No app?'**
  String get noApp;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset password'**
  String get resetPassword;

  /// No description provided for @youExampleCom.
  ///
  /// In en, this message translates to:
  /// **'you@example.com'**
  String get youExampleCom;

  /// No description provided for @sendLink.
  ///
  /// In en, this message translates to:
  /// **'Send link'**
  String get sendLink;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @password8Characters.
  ///
  /// In en, this message translates to:
  /// **'Password (8+ characters)'**
  String get password8Characters;

  /// No description provided for @editName.
  ///
  /// In en, this message translates to:
  /// **'Edit name'**
  String get editName;

  /// No description provided for @yourName.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get yourName;

  /// No description provided for @couldnTUpdateYourName.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update your name'**
  String get couldnTUpdateYourName;

  /// No description provided for @pairATV.
  ///
  /// In en, this message translates to:
  /// **'Pair a TV'**
  String get pairATV;

  /// No description provided for @addPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get addPhoto;

  /// No description provided for @backUpBeforeLoggingOut.
  ///
  /// In en, this message translates to:
  /// **'Back up before logging out?'**
  String get backUpBeforeLoggingOut;

  /// No description provided for @logOutAnyway.
  ///
  /// In en, this message translates to:
  /// **'Log out anyway'**
  String get logOutAnyway;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// No description provided for @signInWithYourPhone.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your phone'**
  String get signInWithYourPhone;

  /// No description provided for @onTheZangetsuAppOnYourPhoneOpenNPairATVAndEnterThisCodeOrScanTheQR.
  ///
  /// In en, this message translates to:
  /// **'On the Zangetsu app on your phone, open\\n\"Pair a TV\" and enter this code — or scan the QR.'**
  String get onTheZangetsuAppOnYourPhoneOpenNPairATVAndEnterThisCodeOrScanTheQR;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get signingIn;

  /// No description provided for @getANewCode.
  ///
  /// In en, this message translates to:
  /// **'Get a new code'**
  String get getANewCode;

  /// No description provided for @sendTrackers.
  ///
  /// In en, this message translates to:
  /// **'Send trackers'**
  String get sendTrackers;

  /// No description provided for @chooseTrackersToSend.
  ///
  /// In en, this message translates to:
  /// **'Choose trackers to send'**
  String get chooseTrackersToSend;

  /// No description provided for @sendToTV.
  ///
  /// In en, this message translates to:
  /// **'Send to TV'**
  String get sendToTV;

  /// No description provided for @signInToYourAccountFirstNthenPairYourTV.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account first,\\nthen pair your TV.'**
  String get signInToYourAccountFirstNthenPairYourTV;

  /// No description provided for @enterTheCodeFromYourTV.
  ///
  /// In en, this message translates to:
  /// **'Enter the code from your TV'**
  String get enterTheCodeFromYourTV;

  /// No description provided for @openZangetsuOnYourTVAndSignInWithYourPhoneToSeeIt.
  ///
  /// In en, this message translates to:
  /// **'Open Zangetsu on your TV and sign in with your phone to see it.'**
  String get openZangetsuOnYourTVAndSignInWithYourPhoneToSeeIt;

  /// No description provided for @abcd2345.
  ///
  /// In en, this message translates to:
  /// **'ABCD 2345'**
  String get abcd2345;

  /// No description provided for @thisTVWillSignIntoYourAccountYouCanSignItOutLater.
  ///
  /// In en, this message translates to:
  /// **'This TV will sign into your account. You can sign it out later.'**
  String get thisTVWillSignIntoYourAccountYouCanSignItOutLater;

  /// No description provided for @alsoSendYourTrackersAniListMyAnimeListSimkl.
  ///
  /// In en, this message translates to:
  /// **'Also send your trackers (AniList, MyAnimeList, Simkl)'**
  String get alsoSendYourTrackersAniListMyAnimeListSimkl;

  /// No description provided for @yourTVIsSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Your TV is signed in'**
  String get yourTVIsSignedIn;

  /// No description provided for @itShouldSwitchToYourAccountInAMoment.
  ///
  /// In en, this message translates to:
  /// **'It should switch to your account in a moment.'**
  String get itShouldSwitchToYourAccountInAMoment;

  /// No description provided for @backedUpToCloud.
  ///
  /// In en, this message translates to:
  /// **'Backed up to cloud'**
  String get backedUpToCloud;

  /// No description provided for @couldnTSaveTheBackupFileStoragePermissionMayBeNeeded.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the backup file — storage permission may be needed.'**
  String get couldnTSaveTheBackupFileStoragePermissionMayBeNeeded;

  /// No description provided for @noCloudBackupFound.
  ///
  /// In en, this message translates to:
  /// **'No cloud backup found'**
  String get noCloudBackupFound;

  /// No description provided for @thatFileIsnTAValidBackup.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t a valid backup.'**
  String get thatFileIsnTAValidBackup;

  /// No description provided for @pickABackup.
  ///
  /// In en, this message translates to:
  /// **'Pick a backup'**
  String get pickABackup;

  /// No description provided for @couldnTReadThatBackupFile.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read that backup file.'**
  String get couldnTReadThatBackupFile;

  /// No description provided for @restoreComplete.
  ///
  /// In en, this message translates to:
  /// **'Restore complete'**
  String get restoreComplete;

  /// No description provided for @reopenZangetsuToSeeRestoredLibrarySources.
  ///
  /// In en, this message translates to:
  /// **'Reopen Zangetsu to see restored library & sources.'**
  String get reopenZangetsuToSeeRestoredLibrarySources;

  /// No description provided for @saveToAFile.
  ///
  /// In en, this message translates to:
  /// **'Save to a file'**
  String get saveToAFile;

  /// No description provided for @saveABackupFileToYourDownloadsFolder.
  ///
  /// In en, this message translates to:
  /// **'Save a backup file to your Downloads folder'**
  String get saveABackupFileToYourDownloadsFolder;

  /// No description provided for @backUpToCloud.
  ///
  /// In en, this message translates to:
  /// **'Back up to cloud'**
  String get backUpToCloud;

  /// No description provided for @saveACopyToYourAccountNeedsSignIn.
  ///
  /// In en, this message translates to:
  /// **'Save a copy to your account · needs sign-in'**
  String get saveACopyToYourAccountNeedsSignIn;

  /// No description provided for @restoreFromAFile.
  ///
  /// In en, this message translates to:
  /// **'Restore from a file'**
  String get restoreFromAFile;

  /// No description provided for @pickABackupFileYouSavedEarlier.
  ///
  /// In en, this message translates to:
  /// **'Pick a backup file you saved earlier'**
  String get pickABackupFileYouSavedEarlier;

  /// No description provided for @restoreFromCloud.
  ///
  /// In en, this message translates to:
  /// **'Restore from cloud'**
  String get restoreFromCloud;

  /// No description provided for @bringBackYourLatestCloudBackup.
  ///
  /// In en, this message translates to:
  /// **'Bring back your latest cloud backup'**
  String get bringBackYourLatestCloudBackup;

  /// No description provided for @episodesYouDownloadAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Episodes you download appear here'**
  String get episodesYouDownloadAppearHere;

  /// No description provided for @deleteAllEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Delete all episodes'**
  String get deleteAllEpisodes;

  /// No description provided for @deleteAllDownloads.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloads?'**
  String get deleteAllDownloads;

  /// No description provided for @deleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get deleteAll;

  /// No description provided for @changeDownloadFolder.
  ///
  /// In en, this message translates to:
  /// **'Change download folder'**
  String get changeDownloadFolder;

  /// No description provided for @savingTo.
  ///
  /// In en, this message translates to:
  /// **'Saving to'**
  String get savingTo;

  /// No description provided for @needsAFileManagerAppOnTheTV.
  ///
  /// In en, this message translates to:
  /// **'Needs a file-manager app on the TV'**
  String get needsAFileManagerAppOnTheTV;

  /// No description provided for @downloadLocation.
  ///
  /// In en, this message translates to:
  /// **'Download location'**
  String get downloadLocation;

  /// No description provided for @novelChaptersYouDownloadAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Novel chapters you download appear here'**
  String get novelChaptersYouDownloadAppearHere;

  /// No description provided for @stopDownloading.
  ///
  /// In en, this message translates to:
  /// **'Stop downloading?'**
  String get stopDownloading;

  /// No description provided for @keepGoing.
  ///
  /// In en, this message translates to:
  /// **'Keep going'**
  String get keepGoing;

  /// No description provided for @stopAll.
  ///
  /// In en, this message translates to:
  /// **'Stop all'**
  String get stopAll;

  /// No description provided for @searchDownloads.
  ///
  /// In en, this message translates to:
  /// **'Search downloads'**
  String get searchDownloads;

  /// No description provided for @deleteAllChapters.
  ///
  /// In en, this message translates to:
  /// **'Delete all chapters'**
  String get deleteAllChapters;

  /// No description provided for @deleteAllChapters2.
  ///
  /// In en, this message translates to:
  /// **'Delete all chapters?'**
  String get deleteAllChapters2;

  /// No description provided for @chapter.
  ///
  /// In en, this message translates to:
  /// **'Chapter'**
  String get chapter;

  /// No description provided for @downloadSettings.
  ///
  /// In en, this message translates to:
  /// **'Download settings'**
  String get downloadSettings;

  /// No description provided for @parallelDownloads.
  ///
  /// In en, this message translates to:
  /// **'Parallel downloads'**
  String get parallelDownloads;

  /// No description provided for @connectionsPerDownload.
  ///
  /// In en, this message translates to:
  /// **'Connections per download'**
  String get connectionsPerDownload;

  /// No description provided for @novels.
  ///
  /// In en, this message translates to:
  /// **'Novels'**
  String get novels;

  /// No description provided for @noDownloadsMatchYourSearch.
  ///
  /// In en, this message translates to:
  /// **'No downloads match your search'**
  String get noDownloadsMatchYourSearch;

  /// No description provided for @collapseAll.
  ///
  /// In en, this message translates to:
  /// **'Collapse all'**
  String get collapseAll;

  /// No description provided for @requestedControl.
  ///
  /// In en, this message translates to:
  /// **'Requested control'**
  String get requestedControl;

  /// No description provided for @noParticipantsYet.
  ///
  /// In en, this message translates to:
  /// **'No participants yet'**
  String get noParticipantsYet;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Guest'**
  String get guest;

  /// No description provided for @wantsControl.
  ///
  /// In en, this message translates to:
  /// **'Wants control'**
  String get wantsControl;

  /// No description provided for @giveControl.
  ///
  /// In en, this message translates to:
  /// **'Give control'**
  String get giveControl;

  /// No description provided for @hostControlsPlayback.
  ///
  /// In en, this message translates to:
  /// **'Host controls playback'**
  String get hostControlsPlayback;

  /// No description provided for @requestControl.
  ///
  /// In en, this message translates to:
  /// **'Request control'**
  String get requestControl;

  /// No description provided for @inviteCopied.
  ///
  /// In en, this message translates to:
  /// **'Invite copied'**
  String get inviteCopied;

  /// No description provided for @roomChat.
  ///
  /// In en, this message translates to:
  /// **'Room Chat'**
  String get roomChat;

  /// No description provided for @noMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet'**
  String get noMessagesYet;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message…'**
  String get message;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @watchTogether.
  ///
  /// In en, this message translates to:
  /// **'Watch Together'**
  String get watchTogether;

  /// No description provided for @createARoom.
  ///
  /// In en, this message translates to:
  /// **'Create a room'**
  String get createARoom;

  /// No description provided for @joinWithACode.
  ///
  /// In en, this message translates to:
  /// **'Join with a code'**
  String get joinWithACode;

  /// No description provided for @roomNotFound.
  ///
  /// In en, this message translates to:
  /// **'Room not found'**
  String get roomNotFound;

  /// No description provided for @enterRoomCode.
  ///
  /// In en, this message translates to:
  /// **'Enter room code'**
  String get enterRoomCode;

  /// No description provided for @eGABC234.
  ///
  /// In en, this message translates to:
  /// **'e.g. ABC234'**
  String get eGABC234;

  /// No description provided for @hostIsChoosing.
  ///
  /// In en, this message translates to:
  /// **'Host is choosing…'**
  String get hostIsChoosing;

  /// No description provided for @youLlStartWatchingAutomaticallyWhenTheHostPlaysSomething.
  ///
  /// In en, this message translates to:
  /// **'You\'ll start watching automatically when the host plays something.'**
  String get youLlStartWatchingAutomaticallyWhenTheHostPlaysSomething;

  /// No description provided for @participants.
  ///
  /// In en, this message translates to:
  /// **'Participants'**
  String get participants;

  /// No description provided for @signInToUseWatchParty.
  ///
  /// In en, this message translates to:
  /// **'Sign in to use Watch Party'**
  String get signInToUseWatchParty;

  /// No description provided for @youReAlreadyInAParty.
  ///
  /// In en, this message translates to:
  /// **'You\'re already in a party'**
  String get youReAlreadyInAParty;

  /// No description provided for @watchTogether2.
  ///
  /// In en, this message translates to:
  /// **'Watch together'**
  String get watchTogether2;

  /// No description provided for @createAPartyAndInviteFriendsOrJoinAnExistingOneWithACode.
  ///
  /// In en, this message translates to:
  /// **'Create a party and invite friends, or join an existing one with a code.'**
  String get createAPartyAndInviteFriendsOrJoinAnExistingOneWithACode;

  /// No description provided for @aniyomiIsnTAvailableOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Aniyomi isn\'t available on this device.'**
  String get aniyomiIsnTAvailableOnThisDevice;

  /// No description provided for @installed.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get installed;

  /// No description provided for @repositories.
  ///
  /// In en, this message translates to:
  /// **'Repositories'**
  String get repositories;

  /// No description provided for @languages.
  ///
  /// In en, this message translates to:
  /// **'Languages'**
  String get languages;

  /// No description provided for @addAniyomiRepo.
  ///
  /// In en, this message translates to:
  /// **'Add Aniyomi repo'**
  String get addAniyomiRepo;

  /// No description provided for @noAniyomiSourcesInstalled.
  ///
  /// In en, this message translates to:
  /// **'No Aniyomi sources installed.'**
  String get noAniyomiSourcesInstalled;

  /// No description provided for @removeRepo.
  ///
  /// In en, this message translates to:
  /// **'Remove repo?'**
  String get removeRepo;

  /// No description provided for @noAniyomiReposAddedYetNPressAddAniyomiRepoToAddOne.
  ///
  /// In en, this message translates to:
  /// **'No Aniyomi repos added yet.\\nPress \"Add Aniyomi repo\" to add one.'**
  String get noAniyomiReposAddedYetNPressAddAniyomiRepoToAddOne;

  /// No description provided for @addRepository.
  ///
  /// In en, this message translates to:
  /// **'Add repository'**
  String get addRepository;

  /// No description provided for @searchNovelSources.
  ///
  /// In en, this message translates to:
  /// **'Search novel sources'**
  String get searchNovelSources;

  /// No description provided for @noSourcesInstalledYet.
  ///
  /// In en, this message translates to:
  /// **'No sources installed yet.'**
  String get noSourcesInstalledYet;

  /// No description provided for @addNovelRepo.
  ///
  /// In en, this message translates to:
  /// **'Add novel repo'**
  String get addNovelRepo;

  /// No description provided for @removeRepository.
  ///
  /// In en, this message translates to:
  /// **'Remove repository'**
  String get removeRepository;

  /// No description provided for @noSourcesInThisRepo.
  ///
  /// In en, this message translates to:
  /// **'No sources in this repo.'**
  String get noSourcesInThisRepo;

  /// No description provided for @zangetsuProviders.
  ///
  /// In en, this message translates to:
  /// **'Zangetsu providers'**
  String get zangetsuProviders;

  /// No description provided for @addRepo.
  ///
  /// In en, this message translates to:
  /// **'Add repo'**
  String get addRepo;

  /// No description provided for @communityRepos.
  ///
  /// In en, this message translates to:
  /// **'Community repos'**
  String get communityRepos;

  /// No description provided for @noProvidersInstalled.
  ///
  /// In en, this message translates to:
  /// **'No providers installed.'**
  String get noProvidersInstalled;

  /// No description provided for @noSourcesInThisRepoYet.
  ///
  /// In en, this message translates to:
  /// **'No sources in this repo yet.'**
  String get noSourcesInThisRepoYet;

  /// No description provided for @leaveBlankToUseTheRepoSOwnName.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the repo\'s own name'**
  String get leaveBlankToUseTheRepoSOwnName;

  /// No description provided for @addCloudStreamRepo.
  ///
  /// In en, this message translates to:
  /// **'Add CloudStream repo'**
  String get addCloudStreamRepo;

  /// No description provided for @noCloudStreamSourcesInstalled.
  ///
  /// In en, this message translates to:
  /// **'No CloudStream sources installed.'**
  String get noCloudStreamSourcesInstalled;

  /// No description provided for @cloudstream.
  ///
  /// In en, this message translates to:
  /// **'cloudstream'**
  String get cloudstream;

  /// No description provided for @sourceSettings.
  ///
  /// In en, this message translates to:
  /// **'Source settings'**
  String get sourceSettings;

  /// No description provided for @otherSettings.
  ///
  /// In en, this message translates to:
  /// **'Other settings'**
  String get otherSettings;

  /// No description provided for @otherSettingsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This source has settings we can\'t show here yet'**
  String get otherSettingsSubtitle;

  /// No description provided for @sourceDomain.
  ///
  /// In en, this message translates to:
  /// **'Source domain'**
  String get sourceDomain;

  /// No description provided for @sourceDomainHint.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the source\'s own domain.'**
  String get sourceDomainHint;

  /// No description provided for @resetSourceDataConfirm.
  ///
  /// In en, this message translates to:
  /// **'Reset {name}\'s saved data? This clears its saved settings, login and cookies. Your list, history and downloads stay untouched.'**
  String resetSourceDataConfirm(String name);

  /// No description provided for @removeRepository2.
  ///
  /// In en, this message translates to:
  /// **'Remove repository?'**
  String get removeRepository2;

  /// No description provided for @removeThisRepositoryAndItsSources.
  ///
  /// In en, this message translates to:
  /// **'Remove this repository and its sources?'**
  String get removeThisRepositoryAndItsSources;

  /// No description provided for @removed.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get removed;

  /// No description provided for @alreadyUpToDate.
  ///
  /// In en, this message translates to:
  /// **'Already up to date'**
  String get alreadyUpToDate;

  /// No description provided for @removeRepo2.
  ///
  /// In en, this message translates to:
  /// **'Remove repo'**
  String get removeRepo2;

  /// No description provided for @noInstallableSourcesFoundInThisRepo.
  ///
  /// In en, this message translates to:
  /// **'No installable sources found in this repo.'**
  String get noInstallableSourcesFoundInThisRepo;

  /// No description provided for @thisRemovesTheSourceFromYourInstalledList.
  ///
  /// In en, this message translates to:
  /// **'This removes the source from your installed list.'**
  String get thisRemovesTheSourceFromYourInstalledList;

  /// No description provided for @addCSRepo.
  ///
  /// In en, this message translates to:
  /// **'Add CS repo'**
  String get addCSRepo;

  /// No description provided for @cloudstreamIsnTAvailableOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'CloudStream isn\'t available on this device.'**
  String get cloudstreamIsnTAvailableOnThisDevice;

  /// No description provided for @checkUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check updates'**
  String get checkUpdates;

  /// No description provided for @pasteACloudStreamRepositoryURL.
  ///
  /// In en, this message translates to:
  /// **'Paste a CloudStream repository URL.'**
  String get pasteACloudStreamRepositoryURL;

  /// No description provided for @reTest.
  ///
  /// In en, this message translates to:
  /// **'Re-test'**
  String get reTest;

  /// No description provided for @noEnabledSourcesToTest.
  ///
  /// In en, this message translates to:
  /// **'No enabled sources to test.'**
  String get noEnabledSourcesToTest;

  /// No description provided for @notSearched.
  ///
  /// In en, this message translates to:
  /// **'Not searched'**
  String get notSearched;

  /// No description provided for @thisSourceHasNoSettings.
  ///
  /// In en, this message translates to:
  /// **'This source has no settings'**
  String get thisSourceHasNoSettings;

  /// No description provided for @resetToDefaults.
  ///
  /// In en, this message translates to:
  /// **'Reset to defaults'**
  String get resetToDefaults;

  /// No description provided for @providerSettings.
  ///
  /// In en, this message translates to:
  /// **'Provider settings'**
  String get providerSettings;

  /// No description provided for @openThisSourceSOwnSettingsEGServerLanguage.
  ///
  /// In en, this message translates to:
  /// **'Open this source\'s own settings (e.g. server, language)'**
  String get openThisSourceSOwnSettingsEGServerLanguage;

  /// No description provided for @addZangetsuRepo.
  ///
  /// In en, this message translates to:
  /// **'Add Zangetsu repo'**
  String get addZangetsuRepo;

  /// No description provided for @theProviderWillBeRemovedFromYourInstalledSources.
  ///
  /// In en, this message translates to:
  /// **'The provider will be removed from your installed sources.'**
  String get theProviderWillBeRemovedFromYourInstalledSources;

  /// No description provided for @addMihonRepo.
  ///
  /// In en, this message translates to:
  /// **'Add Mihon repo'**
  String get addMihonRepo;

  /// No description provided for @noMihonReposAddedYetNTapAddMihonRepoToAddOne.
  ///
  /// In en, this message translates to:
  /// **'No Mihon repos added yet.\\nTap \"Add Mihon repo\" to add one.'**
  String get noMihonReposAddedYetNTapAddMihonRepoToAddOne;

  /// No description provided for @n1Update.
  ///
  /// In en, this message translates to:
  /// **'1 update'**
  String get n1Update;

  /// No description provided for @noExtensionsFoundInThisRepo.
  ///
  /// In en, this message translates to:
  /// **'No extensions found in this repo.'**
  String get noExtensionsFoundInThisRepo;

  /// No description provided for @thisRemovesTheExtensionFromYourInstalledSources.
  ///
  /// In en, this message translates to:
  /// **'This removes the extension from your installed sources.'**
  String get thisRemovesTheExtensionFromYourInstalledSources;

  /// No description provided for @noMihonSourcesInstalled.
  ///
  /// In en, this message translates to:
  /// **'No Mihon sources installed.'**
  String get noMihonSourcesInstalled;

  /// No description provided for @noAniyomiReposAddedYetNTapAddAniyomiRepoToAddOne.
  ///
  /// In en, this message translates to:
  /// **'No Aniyomi repos added yet.\\nTap \"Add Aniyomi repo\" to add one.'**
  String get noAniyomiReposAddedYetNTapAddAniyomiRepoToAddOne;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @nothingWatchedYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing watched yet'**
  String get nothingWatchedYet;

  /// No description provided for @nothingReadYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing read yet'**
  String get nothingReadYet;

  /// No description provided for @checkingForNewEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Checking for new episodes…'**
  String get checkingForNewEpisodes;

  /// No description provided for @checkNow.
  ///
  /// In en, this message translates to:
  /// **'Check now'**
  String get checkNow;

  /// No description provided for @turnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn off'**
  String get turnOff;

  /// No description provided for @joinBetaUpdates.
  ///
  /// In en, this message translates to:
  /// **'Join beta updates?'**
  String get joinBetaUpdates;

  /// No description provided for @joinBeta.
  ///
  /// In en, this message translates to:
  /// **'Join beta'**
  String get joinBeta;

  /// No description provided for @whatSNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatSNew;

  /// No description provided for @categories.
  ///
  /// In en, this message translates to:
  /// **'Categories'**
  String get categories;

  /// No description provided for @moviesSeries2.
  ///
  /// In en, this message translates to:
  /// **'Movies/Series'**
  String get moviesSeries2;

  /// No description provided for @longPressASourceToPinItToTheTop.
  ///
  /// In en, this message translates to:
  /// **'Long-press a source to pin it to the top'**
  String get longPressASourceToPinItToTheTop;

  /// No description provided for @searchSources.
  ///
  /// In en, this message translates to:
  /// **'Search sources'**
  String get searchSources;

  /// No description provided for @justLook.
  ///
  /// In en, this message translates to:
  /// **'Just look'**
  String get justLook;

  /// No description provided for @moveProgressHere.
  ///
  /// In en, this message translates to:
  /// **'Move progress here'**
  String get moveProgressHere;

  /// No description provided for @newAniListList.
  ///
  /// In en, this message translates to:
  /// **'New AniList list'**
  String get newAniListList;

  /// No description provided for @rewatchingFavourites.
  ///
  /// In en, this message translates to:
  /// **'Rewatching, Favourites, …'**
  String get rewatchingFavourites;

  /// No description provided for @anilistCustomLists.
  ///
  /// In en, this message translates to:
  /// **'AniList custom lists'**
  String get anilistCustomLists;

  /// No description provided for @savedToYourAniListAccount.
  ///
  /// In en, this message translates to:
  /// **'Saved to your AniList account'**
  String get savedToYourAniListAccount;

  /// No description provided for @newList.
  ///
  /// In en, this message translates to:
  /// **'New list'**
  String get newList;

  /// No description provided for @createsItOnAniList.
  ///
  /// In en, this message translates to:
  /// **'Creates it on AniList'**
  String get createsItOnAniList;

  /// No description provided for @yourTrackersDisagree.
  ///
  /// In en, this message translates to:
  /// **'Your trackers disagree'**
  String get yourTrackersDisagree;

  /// No description provided for @applyingSetsThemAllToTheNumberBelow.
  ///
  /// In en, this message translates to:
  /// **'Applying sets them all to the number below.'**
  String get applyingSetsThemAllToTheNumberBelow;

  /// No description provided for @wrongTitleChangeMatch.
  ///
  /// In en, this message translates to:
  /// **'Wrong title?  Change match'**
  String get wrongTitleChangeMatch;

  /// No description provided for @searchTheCorrectTitle.
  ///
  /// In en, this message translates to:
  /// **'Search the correct title…'**
  String get searchTheCorrectTitle;

  /// No description provided for @noMatchesFound.
  ///
  /// In en, this message translates to:
  /// **'No matches found'**
  String get noMatchesFound;

  /// No description provided for @removeFromMyList.
  ///
  /// In en, this message translates to:
  /// **'Remove from My List'**
  String get removeFromMyList;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @noDescriptionAvailable.
  ///
  /// In en, this message translates to:
  /// **'No description available.'**
  String get noDescriptionAvailable;

  /// No description provided for @playWith.
  ///
  /// In en, this message translates to:
  /// **'Play with…'**
  String get playWith;

  /// No description provided for @playMirror.
  ///
  /// In en, this message translates to:
  /// **'Play mirror'**
  String get playMirror;

  /// No description provided for @chooseTheSourceBeforeItStarts.
  ///
  /// In en, this message translates to:
  /// **'Choose the source before it starts'**
  String get chooseTheSourceBeforeItStarts;

  /// No description provided for @reloadLinks.
  ///
  /// In en, this message translates to:
  /// **'Reload links'**
  String get reloadLinks;

  /// No description provided for @fetchFreshStreamsIfPlaybackKeepsFailing.
  ///
  /// In en, this message translates to:
  /// **'Fetch fresh streams if playback keeps failing'**
  String get fetchFreshStreamsIfPlaybackKeepsFailing;

  /// No description provided for @alsoUpdatesYourConnectedTrackers.
  ///
  /// In en, this message translates to:
  /// **'Also updates your connected trackers'**
  String get alsoUpdatesYourConnectedTrackers;

  /// No description provided for @markThisAndAllAboveAsWatched.
  ///
  /// In en, this message translates to:
  /// **'Mark this and all above as watched'**
  String get markThisAndAllAboveAsWatched;

  /// No description provided for @playThisEpisodeWith.
  ///
  /// In en, this message translates to:
  /// **'Play this episode with'**
  String get playThisEpisodeWith;

  /// No description provided for @builtInPlayer.
  ///
  /// In en, this message translates to:
  /// **'Built-in player'**
  String get builtInPlayer;

  /// No description provided for @otherApps.
  ///
  /// In en, this message translates to:
  /// **'Other apps'**
  String get otherApps;

  /// No description provided for @seeAll2.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll2;

  /// No description provided for @webView.
  ///
  /// In en, this message translates to:
  /// **'WebView'**
  String get webView;

  /// No description provided for @imageList.
  ///
  /// In en, this message translates to:
  /// **'Image list'**
  String get imageList;

  /// No description provided for @openInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get openInBrowser;

  /// No description provided for @markAsRead.
  ///
  /// In en, this message translates to:
  /// **'Mark as read'**
  String get markAsRead;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @playbackLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get playbackLinkCopied;

  /// No description provided for @couldNotCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Could not copy link'**
  String get couldNotCopyLink;

  /// No description provided for @removeTracking.
  ///
  /// In en, this message translates to:
  /// **'Remove tracking'**
  String get removeTracking;

  /// No description provided for @noTrackersConnectedNConnectOneInSettingsConnections.
  ///
  /// In en, this message translates to:
  /// **'No trackers connected.\\nConnect one in Settings → Connections.'**
  String get noTrackersConnectedNConnectOneInSettingsConnections;

  /// No description provided for @syncAllAtOnce.
  ///
  /// In en, this message translates to:
  /// **'Sync all at once'**
  String get syncAllAtOnce;

  /// No description provided for @addTracking.
  ///
  /// In en, this message translates to:
  /// **'Add tracking'**
  String get addTracking;

  /// No description provided for @addToYourList.
  ///
  /// In en, this message translates to:
  /// **'Add to your list'**
  String get addToYourList;

  /// No description provided for @removeFromList.
  ///
  /// In en, this message translates to:
  /// **'Remove from list'**
  String get removeFromList;

  /// No description provided for @customLists.
  ///
  /// In en, this message translates to:
  /// **'Custom lists'**
  String get customLists;

  /// No description provided for @notInAny.
  ///
  /// In en, this message translates to:
  /// **'Not in any'**
  String get notInAny;

  /// No description provided for @status2.
  ///
  /// In en, this message translates to:
  /// **'STATUS'**
  String get status2;

  /// No description provided for @applyChanges.
  ///
  /// In en, this message translates to:
  /// **'Apply changes'**
  String get applyChanges;

  /// No description provided for @navigationBar.
  ///
  /// In en, this message translates to:
  /// **'Navigation bar'**
  String get navigationBar;

  /// No description provided for @navigationBarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which tabs show, and their order'**
  String get navigationBarSubtitle;

  /// No description provided for @navDockBehavior.
  ///
  /// In en, this message translates to:
  /// **'Dock behavior'**
  String get navDockBehavior;

  /// No description provided for @keepDockExpanded.
  ///
  /// In en, this message translates to:
  /// **'Keep dock expanded'**
  String get keepDockExpanded;

  /// No description provided for @keepDockExpandedSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep the labels visible while scrolling'**
  String get keepDockExpandedSubtitle;

  /// No description provided for @connectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} connected'**
  String connectedCount(int count);

  /// No description provided for @syncLibraryAlreadySynced.
  ///
  /// In en, this message translates to:
  /// **'Your library is already synced to this account.'**
  String get syncLibraryAlreadySynced;

  /// No description provided for @syncLibraryPushed.
  ///
  /// In en, this message translates to:
  /// **'Synced {history} history + {list} list items to your account.'**
  String syncLibraryPushed(int history, int list);

  /// No description provided for @navTabsOnBar.
  ///
  /// In en, this message translates to:
  /// **'On the bar · {count}/{max}'**
  String navTabsOnBar(int count, int max);

  /// No description provided for @episodeAirsIn.
  ///
  /// In en, this message translates to:
  /// **'Ep {episode} · in {when}'**
  String episodeAirsIn(int episode, String when);

  /// No description provided for @duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// No description provided for @score.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get score;

  /// No description provided for @popularity.
  ///
  /// In en, this message translates to:
  /// **'Popularity'**
  String get popularity;

  /// No description provided for @favourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get favourites;

  /// No description provided for @sourceMaterial.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceMaterial;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @aired.
  ///
  /// In en, this message translates to:
  /// **'Aired'**
  String get aired;

  /// No description provided for @nativeTitle.
  ///
  /// In en, this message translates to:
  /// **'Native title'**
  String get nativeTitle;

  /// No description provided for @alsoKnownAs.
  ///
  /// In en, this message translates to:
  /// **'Also known as'**
  String get alsoKnownAs;

  /// No description provided for @tags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @showSpoilerTags.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Show # spoiler tag} other{Show # spoiler tags}}'**
  String showSpoilerTags(int count);

  /// No description provided for @navTabsSwitcher.
  ///
  /// In en, this message translates to:
  /// **'Mode switcher'**
  String get navTabsSwitcher;

  /// No description provided for @navTabsSwitcherWhy.
  ///
  /// In en, this message translates to:
  /// **'Takes the middle slot'**
  String get navTabsSwitcherWhy;

  /// No description provided for @navTabsOpensOn.
  ///
  /// In en, this message translates to:
  /// **'Opens on launch'**
  String get navTabsOpensOn;

  /// No description provided for @navTabsNotShown.
  ///
  /// In en, this message translates to:
  /// **'Not shown'**
  String get navTabsNotShown;

  /// No description provided for @navTabsEveryTabOnBar.
  ///
  /// In en, this message translates to:
  /// **'Every tab is on the bar.'**
  String get navTabsEveryTabOnBar;

  /// No description provided for @searchMovesToHomeInZMode.
  ///
  /// In en, this message translates to:
  /// **'Search moves to the top of Home in Z Mode.'**
  String get searchMovesToHomeInZMode;

  /// No description provided for @navTabsHelp.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. {minTabs}–{maxTabs} tabs fit on the bar, with the mode switcher taking the middle slot.\n\nProfile is pinned because it is the only way into Settings — hiding it would leave no way back to this screen. Schedule only appears in Streaming mode; there is no airing schedule to show while you are reading.'**
  String navTabsHelp(int minTabs, int maxTabs);

  /// No description provided for @navTabsStreamingOnly.
  ///
  /// In en, this message translates to:
  /// **'Streaming only'**
  String get navTabsStreamingOnly;

  /// No description provided for @navTabsRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get navTabsRemove;

  /// No description provided for @navTabsKeepMinTabs.
  ///
  /// In en, this message translates to:
  /// **'Keep at least {min} tabs'**
  String navTabsKeepMinTabs(int min);

  /// No description provided for @navTabsAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get navTabsAdd;

  /// No description provided for @navTabsBarFull.
  ///
  /// In en, this message translates to:
  /// **'The bar is full'**
  String get navTabsBarFull;

  /// No description provided for @filterShowResults.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Show # result} other{Show # results}}'**
  String filterShowResults(int count);

  /// No description provided for @addedCloudStreamSourcesCount.
  ///
  /// In en, this message translates to:
  /// **'Added — {count} CloudStream source(s) available'**
  String addedCloudStreamSourcesCount(int count);

  /// No description provided for @failedToAddRepository.
  ///
  /// In en, this message translates to:
  /// **'Failed to add repository: {error}'**
  String failedToAddRepository(String error);

  /// No description provided for @repositoryUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Repository URL'**
  String get repositoryUrlLabel;

  /// No description provided for @noResultsFor.
  ///
  /// In en, this message translates to:
  /// **'No results for \"{query}\"'**
  String noResultsFor(String query);

  /// No description provided for @yourSavedTitles.
  ///
  /// In en, this message translates to:
  /// **'Your saved titles'**
  String get yourSavedTitles;

  /// No description provided for @myListPlusTrackers.
  ///
  /// In en, this message translates to:
  /// **'My List + {count} {count, plural, one{tracker} other{trackers}}'**
  String myListPlusTrackers(int count);

  /// No description provided for @sort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// No description provided for @shuffle.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get shuffle;

  /// No description provided for @giveItAName.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get giveItAName;

  /// No description provided for @youAlreadyHaveThatOne.
  ///
  /// In en, this message translates to:
  /// **'You already have that one'**
  String get youAlreadyHaveThatOne;

  /// No description provided for @thatNameIsTaken.
  ///
  /// In en, this message translates to:
  /// **'That name is taken'**
  String get thatNameIsTaken;

  /// No description provided for @notConnected.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get notConnected;

  /// No description provided for @connectedWithViewer.
  ///
  /// In en, this message translates to:
  /// **'Connected · {name}'**
  String connectedWithViewer(String name);

  /// No description provided for @allTypes.
  ///
  /// In en, this message translates to:
  /// **'All types'**
  String get allTypes;

  /// No description provided for @nothingHereInThisFilter.
  ///
  /// In en, this message translates to:
  /// **'Nothing here in this filter'**
  String get nothingHereInThisFilter;

  /// No description provided for @noMangaHereInThisFilter.
  ///
  /// In en, this message translates to:
  /// **'No manga here in this filter'**
  String get noMangaHereInThisFilter;

  /// No description provided for @noNovelsHereInThisFilter.
  ///
  /// In en, this message translates to:
  /// **'No novels here in this filter'**
  String get noNovelsHereInThisFilter;

  /// No description provided for @mangaYouAddAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Manga you add appear here'**
  String get mangaYouAddAppearHere;

  /// No description provided for @novelsYouAddAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Novels you add appear here'**
  String get novelsYouAddAppearHere;

  /// No description provided for @relations.
  ///
  /// In en, this message translates to:
  /// **'Relations'**
  String get relations;

  /// No description provided for @characters.
  ///
  /// In en, this message translates to:
  /// **'Characters'**
  String get characters;

  /// No description provided for @noCastInformation.
  ///
  /// In en, this message translates to:
  /// **'No cast information'**
  String get noCastInformation;

  /// No description provided for @noRelatedTitles.
  ///
  /// In en, this message translates to:
  /// **'No related titles'**
  String get noRelatedTitles;

  /// No description provided for @markedAsWatched.
  ///
  /// In en, this message translates to:
  /// **'Marked as watched'**
  String get markedAsWatched;

  /// No description provided for @markedUnwatched.
  ///
  /// In en, this message translates to:
  /// **'Marked unwatched'**
  String get markedUnwatched;

  /// No description provided for @markedEpisodesAsWatched.
  ///
  /// In en, this message translates to:
  /// **'Marked {count} episodes as watched'**
  String markedEpisodesAsWatched(int count);

  /// No description provided for @openInBrowserSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read this chapter on the source\'s own site'**
  String get openInBrowserSubtitle;

  /// No description provided for @readingSettings.
  ///
  /// In en, this message translates to:
  /// **'Reading settings'**
  String get readingSettings;

  /// No description provided for @markedAsRead.
  ///
  /// In en, this message translates to:
  /// **'Marked as read'**
  String get markedAsRead;

  /// No description provided for @markedUnread.
  ///
  /// In en, this message translates to:
  /// **'Marked unread'**
  String get markedUnread;

  /// No description provided for @markedChaptersAsRead.
  ///
  /// In en, this message translates to:
  /// **'Marked {count} chapters as read'**
  String markedChaptersAsRead(int count);

  /// No description provided for @downloadChaptersQuestion.
  ///
  /// In en, this message translates to:
  /// **'Download {count} chapters?'**
  String downloadChaptersQuestion(int count);

  /// No description provided for @cachedSourceJsFiles.
  ///
  /// In en, this message translates to:
  /// **'Cached source .js files'**
  String get cachedSourceJsFiles;

  /// No description provided for @disconnectTrackerQuestion.
  ///
  /// In en, this message translates to:
  /// **'Disconnect {name}?'**
  String disconnectTrackerQuestion(String name);

  /// No description provided for @trackerDisconnectBody.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync will stop. Your {name} account is not changed — you can reconnect anytime.'**
  String trackerDisconnectBody(String name);

  /// No description provided for @connectedAs.
  ///
  /// In en, this message translates to:
  /// **'Connected as {name}'**
  String connectedAs(String name);

  /// No description provided for @trackerConnectionCanceled.
  ///
  /// In en, this message translates to:
  /// **'{name} connection canceled'**
  String trackerConnectionCanceled(String name);

  /// No description provided for @connectTracker.
  ///
  /// In en, this message translates to:
  /// **'Connect {name}'**
  String connectTracker(String name);

  /// No description provided for @connectingEllipsis.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get connectingEllipsis;

  /// No description provided for @updateTrackerAsYouWatch.
  ///
  /// In en, this message translates to:
  /// **'Update {name} as you watch'**
  String updateTrackerAsYouWatch(String name);

  /// No description provided for @findingTitle.
  ///
  /// In en, this message translates to:
  /// **'Finding \"{title}\"…'**
  String findingTitle(String title);

  /// No description provided for @titleIsntOnThisSource.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" isn\'t on this source'**
  String titleIsntOnThisSource(String title);

  /// No description provided for @couldntOpenTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open \"{title}\"'**
  String couldntOpenTitle(String title);

  /// No description provided for @noWebPageForThisSource.
  ///
  /// In en, this message translates to:
  /// **'No web page for this source'**
  String get noWebPageForThisSource;

  /// No description provided for @couldNotOpenSourceSite.
  ///
  /// In en, this message translates to:
  /// **'Could not open the source site'**
  String get couldNotOpenSourceSite;

  /// No description provided for @notificationsOffFor.
  ///
  /// In en, this message translates to:
  /// **'Notifications off for \"{title}\"'**
  String notificationsOffFor(String title);

  /// No description provided for @youllBeNotifiedOfNewEpisodesFor.
  ///
  /// In en, this message translates to:
  /// **'You\'ll be notified of new episodes of \"{title}\"'**
  String youllBeNotifiedOfNewEpisodesFor(String title);

  /// No description provided for @youllBeNotifiedOfNewChaptersFor.
  ///
  /// In en, this message translates to:
  /// **'You\'ll be notified of new chapters of \"{title}\"'**
  String youllBeNotifiedOfNewChaptersFor(String title);

  /// No description provided for @external.
  ///
  /// In en, this message translates to:
  /// **'External'**
  String get external;

  /// No description provided for @episodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String episodeLabel(int number);

  /// No description provided for @downloadSeasonEpisode.
  ///
  /// In en, this message translates to:
  /// **'Download S{season}:E{episode}'**
  String downloadSeasonEpisode(int season, int episode);

  /// No description provided for @downloadEpisodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Download E{episode}'**
  String downloadEpisodeLabel(int episode);

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @continueEpisode.
  ///
  /// In en, this message translates to:
  /// **'Continue E{episode}'**
  String continueEpisode(int episode);

  /// No description provided for @noEpisodesToDownload.
  ///
  /// In en, this message translates to:
  /// **'No episodes to download'**
  String get noEpisodesToDownload;

  /// No description provided for @addedToDownloads.
  ///
  /// In en, this message translates to:
  /// **'Added to downloads'**
  String get addedToDownloads;

  /// No description provided for @downloadingNEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} episodes'**
  String downloadingNEpisodes(int count);

  /// No description provided for @addToMyList.
  ///
  /// In en, this message translates to:
  /// **'Add to My List'**
  String get addToMyList;

  /// No description provided for @notifyOnNewChapters.
  ///
  /// In en, this message translates to:
  /// **'Notify on new chapters'**
  String get notifyOnNewChapters;

  /// No description provided for @notifyOnNewEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Notify on new episodes'**
  String get notifyOnNewEpisodes;

  /// No description provided for @allowNotificationsForAlerts.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications in Android settings to receive alerts.'**
  String get allowNotificationsForAlerts;

  /// No description provided for @syncStatusScoreProgress.
  ///
  /// In en, this message translates to:
  /// **'Sync status, score & progress'**
  String get syncStatusScoreProgress;

  /// No description provided for @seasonCount.
  ///
  /// In en, this message translates to:
  /// **'{count} Seasons'**
  String seasonCount(int count);

  /// No description provided for @episodeCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 Episode} other{{count} Episodes}}'**
  String episodeCount(int count);

  /// No description provided for @chapterCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 Chapter} other{{count} Chapters}}'**
  String chapterCount(int count);

  /// No description provided for @thisSourceNeedsSpecialHeadersUsingBuiltIn.
  ///
  /// In en, this message translates to:
  /// **'This source needs special headers your external player can\'t send — using the built-in player.'**
  String get thisSourceNeedsSpecialHeadersUsingBuiltIn;

  /// No description provided for @timerMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} minutes'**
  String timerMinutes(int count);

  /// No description provided for @couldNotLoadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Could not load subtitle: {error}'**
  String couldNotLoadSubtitle(String error);

  /// No description provided for @speed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speed;

  /// No description provided for @styledSubtitlesLibassSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Real .ass styling — signs, karaoke. Reopen episode to apply.'**
  String get styledSubtitlesLibassSubtitle;

  /// No description provided for @couldntDownloadFile.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download {file}'**
  String couldntDownloadFile(String file);

  /// No description provided for @audioNormalizationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Evens out the volume — boosts quiet dialogue, tames loud scenes'**
  String get audioNormalizationSubtitle;

  /// No description provided for @playbackSpeed.
  ///
  /// In en, this message translates to:
  /// **'Playback Speed'**
  String get playbackSpeed;

  /// No description provided for @quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get quality;

  /// No description provided for @sources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get sources;

  /// No description provided for @shorts.
  ///
  /// In en, this message translates to:
  /// **'Shorts'**
  String get shorts;

  /// No description provided for @reels.
  ///
  /// In en, this message translates to:
  /// **'Reels'**
  String get reels;

  /// No description provided for @normalSpeed.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get normalSpeed;

  /// No description provided for @subtitles.
  ///
  /// In en, this message translates to:
  /// **'Subtitles'**
  String get subtitles;

  /// No description provided for @preferredLanguageColon.
  ///
  /// In en, this message translates to:
  /// **'Preferred language: {name}'**
  String preferredLanguageColon(String name);

  /// No description provided for @nextCount.
  ///
  /// In en, this message translates to:
  /// **'Next {count}'**
  String nextCount(int count);

  /// No description provided for @allCount.
  ///
  /// In en, this message translates to:
  /// **'All {count}'**
  String allCount(int count);

  /// No description provided for @notSavedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} not saved'**
  String notSavedCount(int count);

  /// No description provided for @airsIn.
  ///
  /// In en, this message translates to:
  /// **'airs in '**
  String get airsIn;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @best.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get best;

  /// No description provided for @direct.
  ///
  /// In en, this message translates to:
  /// **'Direct'**
  String get direct;

  /// No description provided for @hls.
  ///
  /// In en, this message translates to:
  /// **'HLS'**
  String get hls;

  /// No description provided for @serverWithHost.
  ///
  /// In en, this message translates to:
  /// **'Server {number} · {host}'**
  String serverWithHost(int number, String host);

  /// No description provided for @serverNumber.
  ///
  /// In en, this message translates to:
  /// **'Server {number}'**
  String serverNumber(int number);

  /// No description provided for @downloadCountEpisodes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Download 1 episode} other{Download {count} episodes}}'**
  String downloadCountEpisodes(int count);

  /// No description provided for @downloadSizeEstimate.
  ///
  /// In en, this message translates to:
  /// **'{perEpisode} / episode · {total} total'**
  String downloadSizeEstimate(String perEpisode, String total);

  /// No description provided for @storageLowTitle.
  ///
  /// In en, this message translates to:
  /// **'Not enough space?'**
  String get storageLowTitle;

  /// No description provided for @storageLowBody.
  ///
  /// In en, this message translates to:
  /// **'This needs about {need} but only {free} is free. Download anyway?'**
  String storageLowBody(String need, String free);

  /// No description provided for @downloadAnyway.
  ///
  /// In en, this message translates to:
  /// **'Download anyway'**
  String get downloadAnyway;

  /// No description provided for @chapterOneAtATimeWarning.
  ///
  /// In en, this message translates to:
  /// **'This runs one chapter at a time and can take a long while. You can stop it from Downloads.'**
  String get chapterOneAtATimeWarning;

  /// No description provided for @queuedChapters.
  ///
  /// In en, this message translates to:
  /// **'Queued {count, plural, one{1 chapter} other{{count} chapters}}'**
  String queuedChapters(int count);

  /// No description provided for @seasonNumber.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String seasonNumber(int number);

  /// No description provided for @listView.
  ///
  /// In en, this message translates to:
  /// **'List view'**
  String get listView;

  /// No description provided for @gridView.
  ///
  /// In en, this message translates to:
  /// **'Grid view'**
  String get gridView;

  /// No description provided for @refreshingChapters.
  ///
  /// In en, this message translates to:
  /// **'Refreshing chapters…'**
  String get refreshingChapters;

  /// No description provided for @refreshingEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Refreshing episodes…'**
  String get refreshingEpisodes;

  /// No description provided for @chapterLabel.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String chapterLabel(int number);

  /// No description provided for @continueBadge.
  ///
  /// In en, this message translates to:
  /// **'CONTINUE'**
  String get continueBadge;

  /// No description provided for @fillerBadge.
  ///
  /// In en, this message translates to:
  /// **'FILLER'**
  String get fillerBadge;

  /// No description provided for @downloadUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Download unsupported'**
  String get downloadUnsupported;

  /// No description provided for @retryDownload.
  ///
  /// In en, this message translates to:
  /// **'Retry download'**
  String get retryDownload;

  /// No description provided for @downloadEpisode.
  ///
  /// In en, this message translates to:
  /// **'Download episode'**
  String get downloadEpisode;

  /// No description provided for @pauseDownload.
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get pauseDownload;

  /// No description provided for @fromEpisode.
  ///
  /// In en, this message translates to:
  /// **'From E{episode}'**
  String fromEpisode(int episode);

  /// No description provided for @episodeWithTitle.
  ///
  /// In en, this message translates to:
  /// **'E{number}  ·  {title}'**
  String episodeWithTitle(int number, String title);

  /// No description provided for @episodeNumberShort.
  ///
  /// In en, this message translates to:
  /// **'E{number}'**
  String episodeNumberShort(int number);

  /// No description provided for @episodeRange.
  ///
  /// In en, this message translates to:
  /// **'E{first} – E{last}'**
  String episodeRange(int first, int last);

  /// No description provided for @episodeSemanticWithTitle.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}, {title}'**
  String episodeSemanticWithTitle(int number, String title);

  /// No description provided for @searchColon.
  ///
  /// In en, this message translates to:
  /// **'Search: {query}'**
  String searchColon(String query);

  /// No description provided for @decoderColon.
  ///
  /// In en, this message translates to:
  /// **'Decoder · {label}'**
  String decoderColon(String label);

  /// No description provided for @megaSkipDuration.
  ///
  /// In en, this message translates to:
  /// **'MegaSkip duration'**
  String get megaSkipDuration;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @episodeCountWithRange.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 episode} other{{count} episodes}} · {range}'**
  String episodeCountWithRange(int count, String range);

  /// No description provided for @sourceTimedOut.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get sourceTimedOut;

  /// No description provided for @blockedByTheSite.
  ///
  /// In en, this message translates to:
  /// **'Blocked by the site'**
  String get blockedByTheSite;

  /// No description provided for @sourceCouldntBeReached.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t be reached'**
  String get sourceCouldntBeReached;

  /// No description provided for @thatSourceCouldNotBeReached.
  ///
  /// In en, this message translates to:
  /// **'That source could not be reached'**
  String get thatSourceCouldNotBeReached;

  /// No description provided for @noSourceCouldBeReached.
  ///
  /// In en, this message translates to:
  /// **'No source could be reached'**
  String get noSourceCouldBeReached;

  /// No description provided for @andNMore.
  ///
  /// In en, this message translates to:
  /// **'and {count} more'**
  String andNMore(int count);

  /// No description provided for @tryClearingYourFiltersOrSearchDifferentTitle.
  ///
  /// In en, this message translates to:
  /// **'Try clearing your filters or searching a different title.'**
  String get tryClearingYourFiltersOrSearchDifferentTitle;

  /// No description provided for @noModeSourcesYet.
  ///
  /// In en, this message translates to:
  /// **'No {mode} sources yet'**
  String noModeSourcesYet(String mode);

  /// No description provided for @browseRepositories.
  ///
  /// In en, this message translates to:
  /// **'Browse repositories'**
  String get browseRepositories;

  /// No description provided for @filteredSource.
  ///
  /// In en, this message translates to:
  /// **'Filtered · {source}'**
  String filteredSource(String source);

  /// No description provided for @turnAllOn.
  ///
  /// In en, this message translates to:
  /// **'Turn all on'**
  String get turnAllOn;

  /// No description provided for @sortUpper.
  ///
  /// In en, this message translates to:
  /// **'SORT'**
  String get sortUpper;

  /// No description provided for @typeUpper.
  ///
  /// In en, this message translates to:
  /// **'TYPE'**
  String get typeUpper;

  /// No description provided for @audioUpper.
  ///
  /// In en, this message translates to:
  /// **'AUDIO'**
  String get audioUpper;

  /// No description provided for @genreUpper.
  ///
  /// In en, this message translates to:
  /// **'GENRE'**
  String get genreUpper;

  /// No description provided for @movieLabel.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get movieLabel;

  /// No description provided for @speakTheTitle.
  ///
  /// In en, this message translates to:
  /// **'Speak the title'**
  String get speakTheTitle;

  /// No description provided for @signedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get signedIn;

  /// No description provided for @syncYourListNav.
  ///
  /// In en, this message translates to:
  /// **'Sync your list'**
  String get syncYourListNav;

  /// No description provided for @sourceNavLabel.
  ///
  /// In en, this message translates to:
  /// **'SOURCE'**
  String get sourceNavLabel;

  /// No description provided for @activeSourceHint.
  ///
  /// In en, this message translates to:
  /// **'current'**
  String get activeSourceHint;

  /// No description provided for @clearKindHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear {kind} history?'**
  String clearKindHistoryTitle(String kind);

  /// No description provided for @clearKindHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'This removes every {noun} from your {kind} history. Your other history, list and downloads are untouched.'**
  String clearKindHistoryBody(String noun, String kind);

  /// No description provided for @showsYouWatchWillAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Shows you watch will appear here so you can pick up where you left off.'**
  String get showsYouWatchWillAppearHere;

  /// No description provided for @mangaYouReadWillAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Manga you read will appear here so you can pick up where you left off.'**
  String get mangaYouReadWillAppearHere;

  /// No description provided for @novelsYouReadWillAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Novels you read will appear here so you can pick up where you left off.'**
  String get novelsYouReadWillAppearHere;

  /// No description provided for @episodeWatchedPct.
  ///
  /// In en, this message translates to:
  /// **'Episode {number} · {percent}% watched'**
  String episodeWatchedPct(int number, int percent);

  /// No description provided for @percentWatched.
  ///
  /// In en, this message translates to:
  /// **'{percent}% watched'**
  String percentWatched(int percent);

  /// No description provided for @addSourceFromProvidersHint.
  ///
  /// In en, this message translates to:
  /// **'Add a source from Providers and your {content} will show up here.'**
  String addSourceFromProvidersHint(String content);

  /// No description provided for @continueDotEpisode.
  ///
  /// In en, this message translates to:
  /// **'Continue · E{episode}'**
  String continueDotEpisode(int episode);

  /// No description provided for @sourceNameItemCount.
  ///
  /// In en, this message translates to:
  /// **'{name}  ·  {count}'**
  String sourceNameItemCount(String name, int count);

  /// No description provided for @sourceCountBadge.
  ///
  /// In en, this message translates to:
  /// **'{sourceName} {count}'**
  String sourceCountBadge(String sourceName, int count);

  /// No description provided for @logOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Log out?'**
  String get logOutQuestion;

  /// No description provided for @contentShows.
  ///
  /// In en, this message translates to:
  /// **'shows'**
  String get contentShows;

  /// No description provided for @contentManga.
  ///
  /// In en, this message translates to:
  /// **'manga'**
  String get contentManga;

  /// No description provided for @contentNovels.
  ///
  /// In en, this message translates to:
  /// **'novels'**
  String get contentNovels;

  /// No description provided for @historyKindWatch.
  ///
  /// In en, this message translates to:
  /// **'watch'**
  String get historyKindWatch;

  /// No description provided for @historyKindManga.
  ///
  /// In en, this message translates to:
  /// **'manga'**
  String get historyKindManga;

  /// No description provided for @historyKindNovel.
  ///
  /// In en, this message translates to:
  /// **'novel'**
  String get historyKindNovel;

  /// No description provided for @historyNounShow.
  ///
  /// In en, this message translates to:
  /// **'show'**
  String get historyNounShow;

  /// No description provided for @historyNounMangaItem.
  ///
  /// In en, this message translates to:
  /// **'manga'**
  String get historyNounMangaItem;

  /// No description provided for @historyNounNovelItem.
  ///
  /// In en, this message translates to:
  /// **'novel'**
  String get historyNounNovelItem;

  /// No description provided for @qualityAndAudio.
  ///
  /// In en, this message translates to:
  /// **'Quality & audio'**
  String get qualityAndAudio;

  /// No description provided for @sectionPlayer.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get sectionPlayer;

  /// No description provided for @sectionGestures.
  ///
  /// In en, this message translates to:
  /// **'Gestures'**
  String get sectionGestures;

  /// No description provided for @sectionCache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get sectionCache;

  /// No description provided for @gestures.
  ///
  /// In en, this message translates to:
  /// **'Gestures'**
  String get gestures;

  /// No description provided for @cache.
  ///
  /// In en, this message translates to:
  /// **'Cache'**
  String get cache;

  /// No description provided for @social.
  ///
  /// In en, this message translates to:
  /// **'Social'**
  String get social;

  /// No description provided for @appSection.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get appSection;

  /// No description provided for @team.
  ///
  /// In en, this message translates to:
  /// **'Team'**
  String get team;

  /// No description provided for @communityContributors.
  ///
  /// In en, this message translates to:
  /// **'Community Contributors'**
  String get communityContributors;

  /// No description provided for @accentColour.
  ///
  /// In en, this message translates to:
  /// **'Accent colour'**
  String get accentColour;

  /// No description provided for @display.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get display;

  /// No description provided for @appIcon.
  ///
  /// In en, this message translates to:
  /// **'App icon'**
  String get appIcon;

  /// No description provided for @splashStyle.
  ///
  /// In en, this message translates to:
  /// **'Splash'**
  String get splashStyle;

  /// No description provided for @splashStyleBlurb.
  ///
  /// In en, this message translates to:
  /// **'What plays while the app starts up.'**
  String get splashStyleBlurb;

  /// No description provided for @currentLocation.
  ///
  /// In en, this message translates to:
  /// **'Current location'**
  String get currentLocation;

  /// No description provided for @availableDrives.
  ///
  /// In en, this message translates to:
  /// **'Available drives'**
  String get availableDrives;

  /// No description provided for @dataSection.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataSection;

  /// No description provided for @modeLabel.
  ///
  /// In en, this message translates to:
  /// **'Mode'**
  String get modeLabel;

  /// No description provided for @tapAZoneToChangeIt.
  ///
  /// In en, this message translates to:
  /// **'Tap a zone to change it'**
  String get tapAZoneToChangeIt;

  /// No description provided for @supportTitle.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get supportTitle;

  /// No description provided for @enjoyingApp.
  ///
  /// In en, this message translates to:
  /// **'Enjoying {appName}?'**
  String enjoyingApp(String appName);

  /// No description provided for @donateBlurb.
  ///
  /// In en, this message translates to:
  /// **'{appName} is free and ad-free. If it\'s earned a spot on your home screen, a small tip keeps it growing — new features, fixes and faster updates. Every bit genuinely helps. Thank you! ♥'**
  String donateBlurb(String appName);

  /// No description provided for @upiIdCopied.
  ///
  /// In en, this message translates to:
  /// **'UPI ID copied'**
  String get upiIdCopied;

  /// No description provided for @upiIndia.
  ///
  /// In en, this message translates to:
  /// **'UPI · India'**
  String get upiIndia;

  /// No description provided for @askBeforeJumpingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Opening something other than where you left off offers to look without moving your progress'**
  String get askBeforeJumpingSubtitle;

  /// No description provided for @autoTrackSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update AniList, MyAnimeList and Simkl as you watch. Off still lets you track a title by hand'**
  String get autoTrackSubtitle;

  /// No description provided for @closeConfirmationAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask before leaving the player'**
  String get closeConfirmationAsk;

  /// No description provided for @closeConfirmationDirect.
  ///
  /// In en, this message translates to:
  /// **'Exit immediately'**
  String get closeConfirmationDirect;

  /// No description provided for @closeConfirmationDoubleBack.
  ///
  /// In en, this message translates to:
  /// **'Press back twice to exit'**
  String get closeConfirmationDoubleBack;

  /// No description provided for @autoSkipFillerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Jump past filler when going to the next episode (anime only)'**
  String get autoSkipFillerSubtitle;

  /// No description provided for @playTrailersInHDSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Up to 1080p when available — falls back to standard if not. Uses more data'**
  String get playTrailersInHDSubtitle;

  /// No description provided for @nativeTvPlayerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Recommended. Turn off only if you prefer the old player'**
  String get nativeTvPlayerSubtitle;

  /// No description provided for @softwareAudioSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn on only if Dolby/DTS audio is silent — may be unstable on some TVs'**
  String get softwareAudioSubtitle;

  /// No description provided for @playerInfoOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get playerInfoOff;

  /// No description provided for @playerInfoFieldsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} fields (ⓘ button)'**
  String playerInfoFieldsCount(int count);

  /// No description provided for @downloadingPercent.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String downloadingPercent(int percent);

  /// No description provided for @tapToDownloadShaders.
  ///
  /// In en, this message translates to:
  /// **'Tap to download shaders (~0.8 MB)'**
  String get tapToDownloadShaders;

  /// No description provided for @noOtherVideoAppsFound.
  ///
  /// In en, this message translates to:
  /// **'No other video apps found. Install MX Player, VLC, mpv, Just Player or Next Player.'**
  String get noOtherVideoAppsFound;

  /// No description provided for @externalApp.
  ///
  /// In en, this message translates to:
  /// **'External app'**
  String get externalApp;

  /// No description provided for @noSubsResumeSuffix.
  ///
  /// In en, this message translates to:
  /// **' ·  no subs/resume'**
  String get noSubsResumeSuffix;

  /// No description provided for @pickWhatShowsOverVideo.
  ///
  /// In en, this message translates to:
  /// **'Pick what shows over the video (appears with the controls). Like YouTube\'s \"Stats for nerds\".'**
  String get pickWhatShowsOverVideo;

  /// No description provided for @styledSubtitlesLibassSubtitlePlayback.
  ///
  /// In en, this message translates to:
  /// **'Real .ass styling — fonts, positions, karaoke, signs. Best for anime. Applies from the next episode.'**
  String get styledSubtitlesLibassSubtitlePlayback;

  /// No description provided for @aiDub.
  ///
  /// In en, this message translates to:
  /// **'AI Dub'**
  String get aiDub;

  /// No description provided for @aiDubSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read subtitles aloud with the device voice'**
  String get aiDubSubtitle;

  /// No description provided for @voiceEngine.
  ///
  /// In en, this message translates to:
  /// **'Voice engine'**
  String get voiceEngine;

  /// No description provided for @voiceEngineSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Device voices are instant and work offline; neural voices sound human but need a connection'**
  String get voiceEngineSubtitle;

  /// No description provided for @voiceEngineDevice.
  ///
  /// In en, this message translates to:
  /// **'Device'**
  String get voiceEngineDevice;

  /// No description provided for @voiceEngineDeviceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The voice installed on this device. Instant, offline.'**
  String get voiceEngineDeviceSubtitle;

  /// No description provided for @voiceEngineNeural.
  ///
  /// In en, this message translates to:
  /// **'Neural'**
  String get voiceEngineNeural;

  /// No description provided for @voiceEngineNeuralSubtitle.
  ///
  /// In en, this message translates to:
  /// **'A hosted voice that sounds human. Needs a connection.'**
  String get voiceEngineNeuralSubtitle;

  /// No description provided for @neuralVoiceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Spoken language'**
  String get neuralVoiceLanguage;

  /// No description provided for @neuralVoiceLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Language the hosted voice speaks'**
  String get neuralVoiceLanguageSubtitle;

  /// No description provided for @followsNarrationLanguage.
  ///
  /// In en, this message translates to:
  /// **'Follow narration language'**
  String get followsNarrationLanguage;

  /// No description provided for @transcribeSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Transcribe subtitles'**
  String get transcribeSubtitles;

  /// No description provided for @transcribeSubtitlesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Send this episode\'s audio to your transcription service'**
  String get transcribeSubtitlesSubtitle;

  /// No description provided for @transcribeAudio.
  ///
  /// In en, this message translates to:
  /// **'Transcribe audio'**
  String get transcribeAudio;

  /// No description provided for @transcribeAudioSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn the playing audio into captions with your transcription service'**
  String get transcribeAudioSubtitle;

  /// No description provided for @transcriptionEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Transcription endpoint'**
  String get transcriptionEndpoint;

  /// No description provided for @transcriptionEndpointSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Full URL of the OpenAI-compatible /audio/transcriptions endpoint'**
  String get transcriptionEndpointSubtitle;

  /// No description provided for @transcriptionKey.
  ///
  /// In en, this message translates to:
  /// **'Transcription key'**
  String get transcriptionKey;

  /// No description provided for @transcriptionKeySubtitle.
  ///
  /// In en, this message translates to:
  /// **'API key for the transcription service'**
  String get transcriptionKeySubtitle;

  /// No description provided for @transcriptionModel.
  ///
  /// In en, this message translates to:
  /// **'Transcription model'**
  String get transcriptionModel;

  /// No description provided for @transcriptionModelSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Model name the endpoint expects, e.g. whisper-1'**
  String get transcriptionModelSubtitle;

  /// No description provided for @subtitleStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Font, colour, outline, opacity, size, position — with live preview'**
  String get subtitleStyleSubtitle;

  /// No description provided for @keySavedOnlineSearchEnabled.
  ///
  /// In en, this message translates to:
  /// **'Key saved — online search enabled'**
  String get keySavedOnlineSearchEnabled;

  /// No description provided for @incognitoModeBlurb.
  ///
  /// In en, this message translates to:
  /// **'While on, searches, watch history, tracker scrobbling and Discord presence are paused — nothing is recorded until you turn it off.'**
  String get incognitoModeBlurb;

  /// No description provided for @enableNsfwSourcesBody.
  ///
  /// In en, this message translates to:
  /// **'This shows sources marked 18+ in the source list and switcher. Only turn this on if you want adult content.'**
  String get enableNsfwSourcesBody;

  /// No description provided for @showNsfwAniyomiSourcesBody.
  ///
  /// In en, this message translates to:
  /// **'This shows Aniyomi extensions flagged as 18+ in the source list and switcher. Only turn this on if you want adult content.'**
  String get showNsfwAniyomiSourcesBody;

  /// No description provided for @sourcesMarked18Hidden.
  ///
  /// In en, this message translates to:
  /// **'Sources marked 18+ stay hidden from the source list and switcher unless this is on.'**
  String get sourcesMarked18Hidden;

  /// No description provided for @syncProgressAsYouWatch.
  ///
  /// In en, this message translates to:
  /// **'Sync progress as you watch'**
  String get syncProgressAsYouWatch;

  /// No description provided for @connectionsBlurb.
  ///
  /// In en, this message translates to:
  /// **'Sync watch progress and list status to your accounts. Anime syncs to all three; movies and series sync to Simkl.'**
  String get connectionsBlurb;

  /// No description provided for @connectDiscord.
  ///
  /// In en, this message translates to:
  /// **'Connect Discord'**
  String get connectDiscord;

  /// No description provided for @signInSoYourStatusCanShow.
  ///
  /// In en, this message translates to:
  /// **'Sign in so your status can show on your profile'**
  String get signInSoYourStatusCanShow;

  /// No description provided for @disconnectDiscordBody.
  ///
  /// In en, this message translates to:
  /// **'Rich Presence stops and your token is removed from this device. Your Discord account is not changed — you can reconnect anytime.'**
  String get disconnectDiscordBody;

  /// No description provided for @discordPresenceBlurb.
  ///
  /// In en, this message translates to:
  /// **'Shows \"Watching <title> • Episode N\" (and what you\'re browsing) on your Discord profile while the app is open. Uses your Discord login, stored only on this device. Turn off anytime.'**
  String get discordPresenceBlurb;

  /// No description provided for @github.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get github;

  /// No description provided for @telegram.
  ///
  /// In en, this message translates to:
  /// **'Telegram'**
  String get telegram;

  /// No description provided for @accentColourBlurb.
  ///
  /// In en, this message translates to:
  /// **'The highlight colour used across buttons, chips, progress and selected items.'**
  String get accentColourBlurb;

  /// No description provided for @appIconBlurb.
  ///
  /// In en, this message translates to:
  /// **'The icon on your home screen. Zangetsu closes when you change it — Android has to swap the launcher entry.'**
  String get appIconBlurb;

  /// No description provided for @useTheIcon.
  ///
  /// In en, this message translates to:
  /// **'Use the {label} icon?'**
  String useTheIcon(String label);

  /// No description provided for @useTheIconBody.
  ///
  /// In en, this message translates to:
  /// **'Zangetsu will close so Android can apply the new icon. Open it again from your home screen afterwards.\n\nIf you have Zangetsu in a folder or dock, you may need to add it again.'**
  String get useTheIconBody;

  /// No description provided for @animRise.
  ///
  /// In en, this message translates to:
  /// **'Rise'**
  String get animRise;

  /// No description provided for @animRiseDesc.
  ///
  /// In en, this message translates to:
  /// **'Lifts and fades in'**
  String get animRiseDesc;

  /// No description provided for @animFade.
  ///
  /// In en, this message translates to:
  /// **'Fade'**
  String get animFade;

  /// No description provided for @animFadeDesc.
  ///
  /// In en, this message translates to:
  /// **'Fades in, no movement'**
  String get animFadeDesc;

  /// No description provided for @animZoom.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get animZoom;

  /// No description provided for @animZoomDesc.
  ///
  /// In en, this message translates to:
  /// **'Scales up as it appears'**
  String get animZoomDesc;

  /// No description provided for @usedInVerticalMode.
  ///
  /// In en, this message translates to:
  /// **'Used in vertical mode, where the chapter is one continuous strip.'**
  String get usedInVerticalMode;

  /// No description provided for @usedWhenPagesTurn.
  ///
  /// In en, this message translates to:
  /// **'Used when pages turn left and right. In right-to-left mode the two paging zones swap over.'**
  String get usedWhenPagesTurn;

  /// No description provided for @openPullRequestOnGitHub.
  ///
  /// In en, this message translates to:
  /// **'Open a pull request on GitHub and your name shows up here automatically.'**
  String get openPullRequestOnGitHub;

  /// No description provided for @onThisDevice.
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get onThisDevice;

  /// No description provided for @newDownloadsSaveHere.
  ///
  /// In en, this message translates to:
  /// **'New downloads save here. Downloads that already finished stay where they were.'**
  String get newDownloadsSaveHere;

  /// No description provided for @torrentsOffWifiBlurb.
  ///
  /// In en, this message translates to:
  /// **'Off = torrents only run on Wi-Fi (saves mobile data). Streaming a torrent uses a lot of data.'**
  String get torrentsOffWifiBlurb;

  /// No description provided for @everyControlIsOnABar.
  ///
  /// In en, this message translates to:
  /// **'Every control is on a bar.'**
  String get everyControlIsOnABar;

  /// No description provided for @nothingHereMoveControl.
  ///
  /// In en, this message translates to:
  /// **'Nothing here — move a control across with Move.'**
  String get nothingHereMoveControl;

  /// No description provided for @playerControlsHelp.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder within a bar. Use Move to send a control somewhere else. Hidden controls are still available in the ⋮ More menu inside the player.\n\nBack, Lock and Settings are fixed in the top bar, and the show title shares that row — the more you put up there, the less room the title has.'**
  String get playerControlsHelp;

  /// No description provided for @topBarFull.
  ///
  /// In en, this message translates to:
  /// **'{label} (full)'**
  String topBarFull(String label);

  /// No description provided for @apiKeyLabel.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get apiKeyLabel;

  /// No description provided for @secondsShort.
  ///
  /// In en, this message translates to:
  /// **'{count}s'**
  String secondsShort(int count);

  /// No description provided for @gotIt.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotIt;

  /// No description provided for @signInToAction.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {action}'**
  String signInToAction(String action);

  /// No description provided for @cloudBackupFailed.
  ///
  /// In en, this message translates to:
  /// **'Cloud backup failed. Check you\'re online — if it keeps failing, the cloud backup store may not be set up yet.'**
  String get cloudBackupFailed;

  /// No description provided for @savedToDownloadsZangetsu.
  ///
  /// In en, this message translates to:
  /// **'Saved to Downloads › Zangetsu'**
  String get savedToDownloadsZangetsu;

  /// No description provided for @restoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Restore failed: {error}'**
  String restoreFailed(String error);

  /// No description provided for @noBackupFilesOnDevice.
  ///
  /// In en, this message translates to:
  /// **'No backup files found on this device. Save one first, or use \"Restore from cloud\".'**
  String get noBackupFilesOnDevice;

  /// No description provided for @backupScreenBlurb.
  ///
  /// In en, this message translates to:
  /// **'Save your sources, list and settings — to a file on your device or to your Zangetsu account. Restoring only adds things back; it never deletes what you already have.'**
  String get backupScreenBlurb;

  /// No description provided for @includeInTheBackup.
  ///
  /// In en, this message translates to:
  /// **'Include in the backup'**
  String get includeInTheBackup;

  /// No description provided for @sourcesAndRepos.
  ///
  /// In en, this message translates to:
  /// **'Sources & repos'**
  String get sourcesAndRepos;

  /// No description provided for @installedSourcesAndRepoLinks.
  ///
  /// In en, this message translates to:
  /// **'Installed sources and their repo links'**
  String get installedSourcesAndRepoLinks;

  /// No description provided for @libraryBundle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryBundle;

  /// No description provided for @myListAndContinueWatching.
  ///
  /// In en, this message translates to:
  /// **'My List and Continue Watching'**
  String get myListAndContinueWatching;

  /// No description provided for @appSettingsBundle.
  ///
  /// In en, this message translates to:
  /// **'App settings'**
  String get appSettingsBundle;

  /// No description provided for @playerSubtitlesQualityPreferences.
  ///
  /// In en, this message translates to:
  /// **'Player, subtitles, quality and preferences'**
  String get playerSubtitlesQualityPreferences;

  /// No description provided for @lastCloudBackup.
  ///
  /// In en, this message translates to:
  /// **'Last cloud backup: {when}'**
  String lastCloudBackup(String when);

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get never;

  /// No description provided for @restoredColon.
  ///
  /// In en, this message translates to:
  /// **'Restored: {names}.'**
  String restoredColon(String names);

  /// No description provided for @couldnTReinstall.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reinstall:\n{failures}'**
  String couldnTReinstall(String failures);

  /// No description provided for @onLatestVersion.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version{versionSuffix}.'**
  String onLatestVersion(String versionSuffix);

  /// No description provided for @joinBetaUpdatesBody.
  ///
  /// In en, this message translates to:
  /// **'You\'ll get pre-release builds early. They can be unstable — if one acts up, just turn this off and you\'ll move back to stable on the next update. You can leave anytime.'**
  String get joinBetaUpdatesBody;

  /// No description provided for @betaUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Beta update available'**
  String get betaUpdateAvailable;

  /// No description provided for @updateAvailable.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailable;

  /// No description provided for @startingInstaller.
  ///
  /// In en, this message translates to:
  /// **'Starting installer…'**
  String get startingInstaller;

  /// No description provided for @couldnTOpenInstaller.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the installer. Enable \"Install unknown apps\" for Zangetsu in system settings, then try again.'**
  String get couldnTOpenInstaller;

  /// No description provided for @finishInstallingToContinue.
  ///
  /// In en, this message translates to:
  /// **'Finish installing the update to continue.'**
  String get finishInstallingToContinue;

  /// No description provided for @downloadFailedCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Download failed — check your connection and try again.'**
  String get downloadFailedCheckConnection;

  /// No description provided for @libraryIsntSavedReconnect.
  ///
  /// In en, this message translates to:
  /// **'Your library isn\'t saved to the cloud yet, so logging out will remove it from this device. Reconnect to back it up first?'**
  String get libraryIsntSavedReconnect;

  /// No description provided for @sessionExpiredEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Your session expired. Enter your password to reconnect {account} and sync your library.'**
  String sessionExpiredEnterPassword(String account);

  /// No description provided for @yourAccount.
  ///
  /// In en, this message translates to:
  /// **'your account'**
  String get yourAccount;

  /// No description provided for @reconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get reconnecting;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password'**
  String get wrongPassword;

  /// No description provided for @trackersSynced.
  ///
  /// In en, this message translates to:
  /// **'Trackers synced: {list}'**
  String trackersSynced(String list);

  /// No description provided for @signInOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Sign in on {device}?'**
  String signInOnDevice(String device);

  /// No description provided for @thisTV.
  ///
  /// In en, this message translates to:
  /// **'this TV'**
  String get thisTV;

  /// No description provided for @announcements.
  ///
  /// In en, this message translates to:
  /// **'Announcements'**
  String get announcements;

  /// No description provided for @subscribedShows.
  ///
  /// In en, this message translates to:
  /// **'Subscribed shows'**
  String get subscribedShows;

  /// No description provided for @noNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet.\nTap the bell on a show to get alerted when a new episode is out.'**
  String get noNotificationsYet;

  /// No description provided for @hostBadge.
  ///
  /// In en, this message translates to:
  /// **'HOST'**
  String get hostBadge;

  /// No description provided for @controlGivenTo.
  ///
  /// In en, this message translates to:
  /// **'Control given to {name}'**
  String controlGivenTo(String name);

  /// No description provided for @youReTheHost.
  ///
  /// In en, this message translates to:
  /// **'You\'re the host'**
  String get youReTheHost;

  /// No description provided for @couldnTCreateParty.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create party: {error}'**
  String couldnTCreateParty(String error);

  /// No description provided for @series.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get series;

  /// No description provided for @movie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get movie;

  /// No description provided for @epWithTime.
  ///
  /// In en, this message translates to:
  /// **'Ep {episode} · {time}'**
  String epWithTime(String episode, String time);

  /// No description provided for @chooseChapterSemantic.
  ///
  /// In en, this message translates to:
  /// **'{title}, {subtitle}. Choose chapter'**
  String chooseChapterSemantic(String title, String subtitle);

  /// No description provided for @chapterProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter {current} / {total}'**
  String chapterProgress(int current, int total);

  /// No description provided for @chapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String chapterNumber(int number);

  /// No description provided for @activeSourceColon.
  ///
  /// In en, this message translates to:
  /// **'Active source: {name}'**
  String activeSourceColon(String name);

  /// No description provided for @settingsSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, settings'**
  String settingsSemantic(String name);

  /// No description provided for @enterTheCodeShownOnTV.
  ///
  /// In en, this message translates to:
  /// **'Enter the code shown on your TV.'**
  String get enterTheCodeShownOnTV;

  /// No description provided for @codeNotFoundExpired.
  ///
  /// In en, this message translates to:
  /// **'That code wasn\'t found — it may have expired.'**
  String get codeNotFoundExpired;

  /// No description provided for @alsoSendTrackers.
  ///
  /// In en, this message translates to:
  /// **'Also send your trackers (AniList, MyAnimeList, Simkl)'**
  String get alsoSendTrackers;

  /// No description provided for @scrollRowsOrSearch.
  ///
  /// In en, this message translates to:
  /// **'Scroll the rows on Home, or tap Search at the bottom.'**
  String get scrollRowsOrSearch;

  /// No description provided for @openTitleAndPlay.
  ///
  /// In en, this message translates to:
  /// **'Open a title and tap Play. For a series, pick an episode first.'**
  String get openTitleAndPlay;

  /// No description provided for @switchSourceAtTop.
  ///
  /// In en, this message translates to:
  /// **'Tap the source name at the top and switch to another source.'**
  String get switchSourceAtTop;

  /// No description provided for @tapDownloadForOffline.
  ///
  /// In en, this message translates to:
  /// **'On a title, tap Download — watch it later under Downloads.'**
  String get tapDownloadForOffline;

  /// No description provided for @faqSourceNotWorkingQ.
  ///
  /// In en, this message translates to:
  /// **'A source isn\'t working?'**
  String get faqSourceNotWorkingQ;

  /// No description provided for @faqSourceNotWorkingA.
  ///
  /// In en, this message translates to:
  /// **'Sources come and go. Switch source from the top, or check Settings → Source health.'**
  String get faqSourceNotWorkingA;

  /// No description provided for @faqSubOrDubQ.
  ///
  /// In en, this message translates to:
  /// **'Sub or Dub?'**
  String get faqSubOrDubQ;

  /// No description provided for @faqSubOrDubA.
  ///
  /// In en, this message translates to:
  /// **'Use the Sub / Dub toggle on an anime title.'**
  String get faqSubOrDubA;

  /// No description provided for @faqDownloadsQ.
  ///
  /// In en, this message translates to:
  /// **'Where are my downloads?'**
  String get faqDownloadsQ;

  /// No description provided for @faqDownloadsA.
  ///
  /// In en, this message translates to:
  /// **'Settings → Downloads — watch them offline anytime.'**
  String get faqDownloadsA;

  /// No description provided for @resetPasswordBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your account email and we\'ll send a link to set a new password.'**
  String get resetPasswordBody;

  /// No description provided for @couldnTSignIn.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t sign in'**
  String get couldnTSignIn;

  /// No description provided for @aniyomi.
  ///
  /// In en, this message translates to:
  /// **'Aniyomi'**
  String get aniyomi;

  /// No description provided for @mihon.
  ///
  /// In en, this message translates to:
  /// **'Mihon'**
  String get mihon;

  /// No description provided for @lnreader.
  ///
  /// In en, this message translates to:
  /// **'LNReader'**
  String get lnreader;

  /// No description provided for @zangetsu.
  ///
  /// In en, this message translates to:
  /// **'Zangetsu'**
  String get zangetsu;

  /// No description provided for @cloudStream.
  ///
  /// In en, this message translates to:
  /// **'CloudStream'**
  String get cloudStream;

  /// No description provided for @installedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} installed'**
  String installedCount(int count);

  /// No description provided for @installedName.
  ///
  /// In en, this message translates to:
  /// **'Installed {name}'**
  String installedName(String name);

  /// No description provided for @uninstalledName.
  ///
  /// In en, this message translates to:
  /// **'Uninstalled {name}'**
  String uninstalledName(String name);

  /// No description provided for @removedName.
  ///
  /// In en, this message translates to:
  /// **'Removed {name}'**
  String removedName(String name);

  /// No description provided for @updatedName.
  ///
  /// In en, this message translates to:
  /// **'Updated {name}'**
  String updatedName(String name);

  /// No description provided for @installFailed.
  ///
  /// In en, this message translates to:
  /// **'Install failed: {error}'**
  String installFailed(String error);

  /// No description provided for @uninstallFailed.
  ///
  /// In en, this message translates to:
  /// **'Uninstall failed: {error}'**
  String uninstallFailed(String error);

  /// No description provided for @removeFailed.
  ///
  /// In en, this message translates to:
  /// **'Remove failed: {error}'**
  String removeFailed(String error);

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed: {error}'**
  String updateFailed(String error);

  /// No description provided for @checkFailed.
  ///
  /// In en, this message translates to:
  /// **'Check failed: {error}'**
  String checkFailed(String error);

  /// No description provided for @failedToAddRepo.
  ///
  /// In en, this message translates to:
  /// **'Failed to add repo: {error}'**
  String failedToAddRepo(String error);

  /// No description provided for @uninstallNameQuestion.
  ///
  /// In en, this message translates to:
  /// **'Uninstall {name}?'**
  String uninstallNameQuestion(String name);

  /// No description provided for @removeNameQuestion.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String removeNameQuestion(String name);

  /// No description provided for @updateNameToVersion.
  ///
  /// In en, this message translates to:
  /// **'{name}, update to v{version}'**
  String updateNameToVersion(String name, String version);

  /// No description provided for @updateArrowVersion.
  ///
  /// In en, this message translates to:
  /// **'Update → v{version}'**
  String updateArrowVersion(String version);

  /// No description provided for @repoBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Repo base URL'**
  String get repoBaseUrl;

  /// No description provided for @repoBaseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://.../repo'**
  String get repoBaseUrlHint;

  /// No description provided for @pluginIndexUrl.
  ///
  /// In en, this message translates to:
  /// **'Plugin index URL'**
  String get pluginIndexUrl;

  /// No description provided for @pluginIndexUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://.../plugins.min.json'**
  String get pluginIndexUrlHint;

  /// No description provided for @manifestUrl.
  ///
  /// In en, this message translates to:
  /// **'Manifest URL'**
  String get manifestUrl;

  /// No description provided for @manifestUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://.../index.json'**
  String get manifestUrlHint;

  /// No description provided for @repoUrl.
  ///
  /// In en, this message translates to:
  /// **'Repo URL'**
  String get repoUrl;

  /// No description provided for @repoUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://.../repo.json'**
  String get repoUrlHint;

  /// No description provided for @customNameOptional.
  ///
  /// In en, this message translates to:
  /// **'Custom name (optional)'**
  String get customNameOptional;

  /// No description provided for @leaveBlankToUseRepo.
  ///
  /// In en, this message translates to:
  /// **'Leave blank to use the repo'**
  String get leaveBlankToUseRepo;

  /// No description provided for @alreadyInstalledSourcesStay.
  ///
  /// In en, this message translates to:
  /// **'Already-installed sources from this repo stay installed. '**
  String get alreadyInstalledSourcesStay;

  /// No description provided for @alreadyInstalledExtensionsStay.
  ///
  /// In en, this message translates to:
  /// **'Already-installed extensions from this repo stay installed. '**
  String get alreadyInstalledExtensionsStay;

  /// No description provided for @updateAllCount.
  ///
  /// In en, this message translates to:
  /// **'Update all ({count})'**
  String updateAllCount(int count);

  /// No description provided for @updatedSourcesCount.
  ///
  /// In en, this message translates to:
  /// **'Updated {done} source{suffix}'**
  String updatedSourcesCount(int done, String suffix);

  /// No description provided for @slow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get slow;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get noResults;

  /// No description provided for @timedOut.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get timedOut;

  /// No description provided for @blocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get blocked;

  /// No description provided for @notUsable.
  ///
  /// In en, this message translates to:
  /// **'Not usable'**
  String get notUsable;

  /// No description provided for @openThisSource.
  ///
  /// In en, this message translates to:
  /// **'Open this source'**
  String get openThisSource;

  /// No description provided for @nameRemovedFromSearch.
  ///
  /// In en, this message translates to:
  /// **'{name} removed from search'**
  String nameRemovedFromSearch(String name);

  /// No description provided for @connectLabel.
  ///
  /// In en, this message translates to:
  /// **'Connect {label}'**
  String connectLabel(String label);

  /// No description provided for @scanToLogInWith.
  ///
  /// In en, this message translates to:
  /// **'Scan to log in with\n{label} in your browser'**
  String scanToLogInWith(String label);

  /// No description provided for @anilist.
  ///
  /// In en, this message translates to:
  /// **'AniList'**
  String get anilist;

  /// No description provided for @myAnimeList.
  ///
  /// In en, this message translates to:
  /// **'MyAnimeList'**
  String get myAnimeList;

  /// No description provided for @simkl.
  ///
  /// In en, this message translates to:
  /// **'Simkl'**
  String get simkl;

  /// No description provided for @code.
  ///
  /// In en, this message translates to:
  /// **'CODE'**
  String get code;

  /// No description provided for @signInToBackUpToCloud.
  ///
  /// In en, this message translates to:
  /// **'back up to the cloud'**
  String get signInToBackUpToCloud;

  /// No description provided for @signInToRestoreFromCloud.
  ///
  /// In en, this message translates to:
  /// **'restore from the cloud'**
  String get signInToRestoreFromCloud;

  /// No description provided for @signInToUseThis.
  ///
  /// In en, this message translates to:
  /// **'use this'**
  String get signInToUseThis;

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'enabled'**
  String get enabled;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'disabled'**
  String get disabled;

  /// No description provided for @sourcesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} sources'**
  String sourcesCount(int count);

  /// No description provided for @removeRepoSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, remove repo'**
  String removeRepoSemantic(String name);

  /// No description provided for @repoDisplaySemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, '**
  String repoDisplaySemantic(String name);

  /// No description provided for @entryInstalledSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, {state}'**
  String entryInstalledSemantic(String name, String state);

  /// No description provided for @repoSourcesCount.
  ///
  /// In en, this message translates to:
  /// **'{name}, {count} sources'**
  String repoSourcesCount(String name, int count);

  /// No description provided for @repoRefreshSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, refresh'**
  String repoRefreshSemantic(String name);

  /// No description provided for @repoUpdateAllSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, update all ({count})'**
  String repoUpdateAllSemantic(String name, int count);

  /// No description provided for @repoRemoveSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, remove'**
  String repoRemoveSemantic(String name);

  /// No description provided for @sourceUpdateSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, update'**
  String sourceUpdateSemantic(String name);

  /// No description provided for @sourceUninstallSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, uninstall'**
  String sourceUninstallSemantic(String name);

  /// No description provided for @sourceInstallSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, install'**
  String sourceInstallSemantic(String name);

  /// No description provided for @sourceSettingsSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, settings'**
  String sourceSettingsSemantic(String name);

  /// No description provided for @sourceRemoveSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, remove'**
  String sourceRemoveSemantic(String name);

  /// No description provided for @sourceEnabledSemantic.
  ///
  /// In en, this message translates to:
  /// **'{name}, {state}'**
  String sourceEnabledSemantic(String name, String state);

  /// No description provided for @titleInstalledCount.
  ///
  /// In en, this message translates to:
  /// **'{title}, {count} installed'**
  String titleInstalledCount(String title, int count);

  /// No description provided for @titleCheckUpdatesSemantic.
  ///
  /// In en, this message translates to:
  /// **'{title}, check updates'**
  String titleCheckUpdatesSemantic(String title);

  /// No description provided for @titleRemoveRepoSemantic.
  ///
  /// In en, this message translates to:
  /// **'{title}, remove repo'**
  String titleRemoveRepoSemantic(String title);

  /// No description provided for @titleApplyUpdatesSemantic.
  ///
  /// In en, this message translates to:
  /// **'{title}, apply {what}'**
  String titleApplyUpdatesSemantic(String title, String what);

  /// No description provided for @oneUpdate.
  ///
  /// In en, this message translates to:
  /// **'1 update'**
  String get oneUpdate;

  /// No description provided for @nUpdates.
  ///
  /// In en, this message translates to:
  /// **'{count} updates'**
  String nUpdates(int count);

  /// No description provided for @percentRead.
  ///
  /// In en, this message translates to:
  /// **'{percent}% read'**
  String percentRead(int percent);

  /// No description provided for @couldntLoadDownloadOptions.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load download options'**
  String get couldntLoadDownloadOptions;

  /// No description provided for @selectedEpisodesOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{selected} of {total} episodes'**
  String selectedEpisodesOfTotal(int selected, int total);

  /// No description provided for @episodeSemantic.
  ///
  /// In en, this message translates to:
  /// **'Episode {number}'**
  String episodeSemantic(int number);

  /// No description provided for @textColour.
  ///
  /// In en, this message translates to:
  /// **'Text colour'**
  String get textColour;

  /// No description provided for @textOpacity.
  ///
  /// In en, this message translates to:
  /// **'Text opacity'**
  String get textOpacity;

  /// No description provided for @outlineStyle.
  ///
  /// In en, this message translates to:
  /// **'Outline style'**
  String get outlineStyle;

  /// No description provided for @ownStylingKept.
  ///
  /// In en, this message translates to:
  /// **'Subtitles with their own styling keep it while styled subtitles are on'**
  String get ownStylingKept;

  /// No description provided for @outlineColour.
  ///
  /// In en, this message translates to:
  /// **'Outline colour'**
  String get outlineColour;

  /// No description provided for @outlineWidth.
  ///
  /// In en, this message translates to:
  /// **'Outline width'**
  String get outlineWidth;

  /// No description provided for @positionTop.
  ///
  /// In en, this message translates to:
  /// **'Top'**
  String get positionTop;

  /// No description provided for @positionBottom.
  ///
  /// In en, this message translates to:
  /// **'Bottom'**
  String get positionBottom;

  /// No description provided for @subtitleSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get subtitleSize;

  /// No description provided for @colourWhite.
  ///
  /// In en, this message translates to:
  /// **'White'**
  String get colourWhite;

  /// No description provided for @colourYellow.
  ///
  /// In en, this message translates to:
  /// **'Yellow'**
  String get colourYellow;

  /// No description provided for @colourGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colourGreen;

  /// No description provided for @colourRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colourRed;

  /// No description provided for @colourBlack.
  ///
  /// In en, this message translates to:
  /// **'Black'**
  String get colourBlack;

  /// No description provided for @tapToDownloadFont.
  ///
  /// In en, this message translates to:
  /// **'Tap to download'**
  String get tapToDownloadFont;

  /// No description provided for @subtitleOutlineNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get subtitleOutlineNone;

  /// No description provided for @subtitleOutlineSoft.
  ///
  /// In en, this message translates to:
  /// **'Soft shadow'**
  String get subtitleOutlineSoft;

  /// No description provided for @subtitleOutlineOutline.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get subtitleOutlineOutline;

  /// No description provided for @subtitleOutlineBold.
  ///
  /// In en, this message translates to:
  /// **'Bold outline'**
  String get subtitleOutlineBold;

  /// No description provided for @subtitleOutlineShadow.
  ///
  /// In en, this message translates to:
  /// **'Drop shadow'**
  String get subtitleOutlineShadow;

  /// No description provided for @subtitleOutlineGlow.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get subtitleOutlineGlow;

  /// No description provided for @noSubtitlesFoundFor.
  ///
  /// In en, this message translates to:
  /// **'No subtitles found for \"{query}\".'**
  String noSubtitlesFoundFor(String query);

  /// No description provided for @searchFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'Search failed: {error}'**
  String searchFailedWithError(String error);

  /// No description provided for @downloadFailedWithError.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {error}'**
  String downloadFailedWithError(String error);

  /// No description provided for @decreaseDelay.
  ///
  /// In en, this message translates to:
  /// **'Decrease {label}'**
  String decreaseDelay(String label);

  /// No description provided for @increaseDelay.
  ///
  /// In en, this message translates to:
  /// **'Increase {label}'**
  String increaseDelay(String label);

  /// No description provided for @alignedDelay.
  ///
  /// In en, this message translates to:
  /// **'Aligned {offset}'**
  String alignedDelay(String offset);

  /// No description provided for @subtitleSyncVoiceCaptured.
  ///
  /// In en, this message translates to:
  /// **'Voice captured ✓ — play until the subtitle shows, then tap Subtitle seen. (You can close this sheet meanwhile.)'**
  String get subtitleSyncVoiceCaptured;

  /// No description provided for @subtitleSyncTextCaptured.
  ///
  /// In en, this message translates to:
  /// **'Subtitle captured ✓ — now tap Voice heard when you hear the line.'**
  String get subtitleSyncTextCaptured;

  /// No description provided for @subtitleSyncHint.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync: tap when you HEAR a line, then when its SUBTITLE appears.'**
  String get subtitleSyncHint;

  /// No description provided for @voiceHeard.
  ///
  /// In en, this message translates to:
  /// **'Voice heard'**
  String get voiceHeard;

  /// No description provided for @subtitleSeen.
  ///
  /// In en, this message translates to:
  /// **'Subtitle seen'**
  String get subtitleSeen;

  /// No description provided for @contrast.
  ///
  /// In en, this message translates to:
  /// **'Contrast'**
  String get contrast;

  /// No description provided for @saturation.
  ///
  /// In en, this message translates to:
  /// **'Saturation'**
  String get saturation;

  /// No description provided for @gamma.
  ///
  /// In en, this message translates to:
  /// **'Gamma'**
  String get gamma;

  /// No description provided for @hue.
  ///
  /// In en, this message translates to:
  /// **'Hue'**
  String get hue;

  /// No description provided for @drm.
  ///
  /// In en, this message translates to:
  /// **'DRM'**
  String get drm;

  /// No description provided for @sourceFallback.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceFallback;

  /// No description provided for @expandAll.
  ///
  /// In en, this message translates to:
  /// **'Expand all'**
  String get expandAll;

  /// No description provided for @downloadedSummary.
  ///
  /// In en, this message translates to:
  /// **'{count} downloaded · {size}'**
  String downloadedSummary(int count, String size);

  /// No description provided for @ofTotalDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String ofTotalDownloaded(int done, int total);

  /// No description provided for @episodesDownloadedOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} downloaded'**
  String episodesDownloadedOfTotal(int done, int total);

  /// No description provided for @removeAllEpisodesOfShow.
  ///
  /// In en, this message translates to:
  /// **'Remove all {count, plural, one{1 episode} other{{count} episodes}} of \"{title}\" from this device?'**
  String removeAllEpisodesOfShow(int count, String title);

  /// No description provided for @mangaChaptersYouDownloadAppearHere.
  ///
  /// In en, this message translates to:
  /// **'Manga chapters you download appear here'**
  String get mangaChaptersYouDownloadAppearHere;

  /// No description provided for @parallelDownloadsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How many episodes download at the same time. Chapters always download one at a time.'**
  String get parallelDownloadsSubtitle;

  /// No description provided for @connectionsPerDownloadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Segment connections an episode uses, and pages fetched at once in a chapter. Higher = faster, more data at once.'**
  String get connectionsPerDownloadSubtitle;

  /// No description provided for @savingToYourFolder.
  ///
  /// In en, this message translates to:
  /// **'Saving to your folder…'**
  String get savingToYourFolder;

  /// No description provided for @notAvailableOfflineYet.
  ///
  /// In en, this message translates to:
  /// **'Not available offline yet'**
  String get notAvailableOfflineYet;

  /// No description provided for @downloadFileGone.
  ///
  /// In en, this message translates to:
  /// **'That file is gone — it may have been deleted outside the app'**
  String get downloadFileGone;

  /// No description provided for @downloadQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get downloadQueued;

  /// No description provided for @downloadPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get downloadPreparing;

  /// No description provided for @downloadFinalizing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get downloadFinalizing;

  /// No description provided for @downloadPausedProgress.
  ///
  /// In en, this message translates to:
  /// **'Paused · {percent}%'**
  String downloadPausedProgress(int percent);

  /// No description provided for @downloadProgressPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String downloadProgressPercent(int percent);

  /// No description provided for @downloadProgressPercentOfSize.
  ///
  /// In en, this message translates to:
  /// **'{percent}% of {size}'**
  String downloadProgressPercentOfSize(int percent, String size);

  /// No description provided for @downloadCanceled.
  ///
  /// In en, this message translates to:
  /// **'Canceled'**
  String get downloadCanceled;

  /// No description provided for @downloadFailedStatus.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get downloadFailedStatus;

  /// No description provided for @peerCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 peer} other{{count} peers}}'**
  String peerCount(int count);

  /// No description provided for @downloadSpeedMbps.
  ///
  /// In en, this message translates to:
  /// **'{speed} MB/s'**
  String downloadSpeedMbps(String speed);

  /// No description provided for @downloadSpeedKbps.
  ///
  /// In en, this message translates to:
  /// **'{speed} KB/s'**
  String downloadSpeedKbps(int speed);

  /// No description provided for @episodeWithTitleDot.
  ///
  /// In en, this message translates to:
  /// **'E{number} · {title}'**
  String episodeWithTitleDot(int number, String title);

  /// No description provided for @mangaDownloads.
  ///
  /// In en, this message translates to:
  /// **'Manga downloads'**
  String get mangaDownloads;

  /// No description provided for @novelDownloads.
  ///
  /// In en, this message translates to:
  /// **'Novel downloads'**
  String get novelDownloads;

  /// No description provided for @downloadingSection.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get downloadingSection;

  /// No description provided for @stopAllCount.
  ///
  /// In en, this message translates to:
  /// **'Stop all ({count})'**
  String stopAllCount(int count);

  /// No description provided for @clearFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Clear failed ({count})'**
  String clearFailedCount(int count);

  /// No description provided for @stopDownloadingBody.
  ///
  /// In en, this message translates to:
  /// **'Cancel {count, plural, one{1 queued chapter} other{{count} queued chapters}}. Chapters already downloaded are kept.'**
  String stopDownloadingBody(int count);

  /// No description provided for @clearedFailedCount.
  ///
  /// In en, this message translates to:
  /// **'Cleared {count} failed'**
  String clearedFailedCount(int count);

  /// No description provided for @chapterPagesProgress.
  ///
  /// In en, this message translates to:
  /// **'{done}/{total} pages'**
  String chapterPagesProgress(int done, int total);

  /// No description provided for @showTitleQueued.
  ///
  /// In en, this message translates to:
  /// **'{title} · Queued'**
  String showTitleQueued(String title);

  /// No description provided for @showTitleDownloading.
  ///
  /// In en, this message translates to:
  /// **'{title} · Downloading…'**
  String showTitleDownloading(String title);

  /// No description provided for @showTitleWithError.
  ///
  /// In en, this message translates to:
  /// **'{title} · {error}'**
  String showTitleWithError(String title, String error);

  /// No description provided for @removeAllChaptersOfShow.
  ///
  /// In en, this message translates to:
  /// **'Remove all {count, plural, one{1 chapter} other{{count} chapters}} of \"{title}\" from this device?'**
  String removeAllChaptersOfShow(int count, String title);

  /// No description provided for @chaptersWithSize.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 chapter} other{{count} chapters}} · {size}'**
  String chaptersWithSize(int count, String size);

  /// No description provided for @deleteAllEpisodesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete all episodes'**
  String get deleteAllEpisodesTooltip;

  /// No description provided for @deleteAllChaptersTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete all chapters'**
  String get deleteAllChaptersTooltip;

  /// No description provided for @cancelDownloadTooltip.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelDownloadTooltip;

  /// No description provided for @removeDownloadTooltip.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeDownloadTooltip;

  /// No description provided for @positionLabel.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get positionLabel;

  /// No description provided for @relativeTomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get relativeTomorrow;

  /// No description provided for @scheduleSlotMorning.
  ///
  /// In en, this message translates to:
  /// **'MORNING'**
  String get scheduleSlotMorning;

  /// No description provided for @scheduleSlotAfternoon.
  ///
  /// In en, this message translates to:
  /// **'AFTERNOON'**
  String get scheduleSlotAfternoon;

  /// No description provided for @scheduleSlotEvening.
  ///
  /// In en, this message translates to:
  /// **'EVENING'**
  String get scheduleSlotEvening;

  /// No description provided for @scheduleSlotLateNight.
  ///
  /// In en, this message translates to:
  /// **'LATE NIGHT'**
  String get scheduleSlotLateNight;

  /// No description provided for @nothingAiringOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing airing on this day.'**
  String get nothingAiringOnThisDay;

  /// No description provided for @nothingReleasingOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'Nothing releasing on this day.'**
  String get nothingReleasingOnThisDay;

  /// No description provided for @noneOfFollowedAirOnThisDay.
  ///
  /// In en, this message translates to:
  /// **'None of the anime you follow air on this day.'**
  String get noneOfFollowedAirOnThisDay;

  /// No description provided for @scheduleAired.
  ///
  /// In en, this message translates to:
  /// **'Aired'**
  String get scheduleAired;

  /// No description provided for @scheduleLive.
  ///
  /// In en, this message translates to:
  /// **'● LIVE'**
  String get scheduleLive;

  /// No description provided for @scheduleSoon.
  ///
  /// In en, this message translates to:
  /// **'Soon'**
  String get scheduleSoon;

  /// No description provided for @scheduleInHours.
  ///
  /// In en, this message translates to:
  /// **'in {hours}h'**
  String scheduleInHours(int hours);

  /// No description provided for @scheduleInDays.
  ///
  /// In en, this message translates to:
  /// **'in {days}d'**
  String scheduleInDays(int days);

  /// No description provided for @scheduleCountDot.
  ///
  /// In en, this message translates to:
  /// **'· {count} {noun}'**
  String scheduleCountDot(int count, String noun);

  /// No description provided for @scheduleNounAiring.
  ///
  /// In en, this message translates to:
  /// **'airing'**
  String get scheduleNounAiring;

  /// No description provided for @scheduleNounReleasing.
  ///
  /// In en, this message translates to:
  /// **'releasing'**
  String get scheduleNounReleasing;

  /// No description provided for @seriesWithDate.
  ///
  /// In en, this message translates to:
  /// **'Series · {date}'**
  String seriesWithDate(String date);

  /// No description provided for @movieWithDate.
  ///
  /// In en, this message translates to:
  /// **'Movie · {date}'**
  String movieWithDate(String date);

  /// No description provided for @todayWithDate.
  ///
  /// In en, this message translates to:
  /// **'Today, {date}'**
  String todayWithDate(String date);

  /// No description provided for @extensionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 extension} other{{count} extensions}}'**
  String extensionCount(int count);

  /// No description provided for @pasteRepoBaseUrlMihon.
  ///
  /// In en, this message translates to:
  /// **'Paste the repo\'s base URL — the app finds its index file itself. A link straight to index.pb or index.json works too.'**
  String get pasteRepoBaseUrlMihon;

  /// No description provided for @pasteRepoBaseUrlAniyomi.
  ///
  /// In en, this message translates to:
  /// **'Paste the repo\'s base URL — the app appends \"/index.min.json\" automatically.'**
  String get pasteRepoBaseUrlAniyomi;

  /// No description provided for @pasteRepoBaseUrlAniyomiTv.
  ///
  /// In en, this message translates to:
  /// **'Paste the repo base URL — the app appends \"/index.min.json\" automatically.'**
  String get pasteRepoBaseUrlAniyomiTv;

  /// No description provided for @pasteRepoIndexJsonUrl.
  ///
  /// In en, this message translates to:
  /// **'Paste the repo\'s index.json URL — the JSON file that lists every source in the repo, not a single provider .js URL.'**
  String get pasteRepoIndexJsonUrl;

  /// No description provided for @pasteRepoIndexJsonUrlShort.
  ///
  /// In en, this message translates to:
  /// **'Paste the repo\'s index.json URL.'**
  String get pasteRepoIndexJsonUrlShort;

  /// No description provided for @pasteCloudStreamRepoUrlFull.
  ///
  /// In en, this message translates to:
  /// **'Paste a CloudStream repository URL — the app loads every source it lists.'**
  String get pasteCloudStreamRepoUrlFull;

  /// No description provided for @youCanAddRepoBackLater.
  ///
  /// In en, this message translates to:
  /// **'You can add the repo back later.'**
  String get youCanAddRepoBackLater;

  /// No description provided for @failedToLoad.
  ///
  /// In en, this message translates to:
  /// **'Failed to load'**
  String get failedToLoad;

  /// No description provided for @failedToLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load: {error}'**
  String failedToLoadError(String error);

  /// No description provided for @noSourceLoaded.
  ///
  /// In en, this message translates to:
  /// **'No source loaded — the extension may be incompatible or the download failed.'**
  String get noSourceLoaded;

  /// No description provided for @repoAdded.
  ///
  /// In en, this message translates to:
  /// **'Repo added.'**
  String get repoAdded;

  /// No description provided for @repoAddedWithSources.
  ///
  /// In en, this message translates to:
  /// **'Repo added — {count} {count, plural, one{source} other{sources}}'**
  String repoAddedWithSources(int count);

  /// No description provided for @repoAddedWithSourcesAvailable.
  ///
  /// In en, this message translates to:
  /// **'Repo added — {count} {count, plural, one{source} other{sources}} available. Install the ones you want.'**
  String repoAddedWithSourcesAvailable(int count);

  /// No description provided for @upToDate.
  ///
  /// In en, this message translates to:
  /// **'Up to date'**
  String get upToDate;

  /// No description provided for @updatedNSources.
  ///
  /// In en, this message translates to:
  /// **'Updated {count} source(s)'**
  String updatedNSources(int count);

  /// No description provided for @enterManifestUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a manifest URL.'**
  String get enterManifestUrl;

  /// No description provided for @approve.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get approve;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change photo'**
  String get changePhoto;

  /// No description provided for @typingIsAPain.
  ///
  /// In en, this message translates to:
  /// **'Typing is a pain?'**
  String get typingIsAPain;

  /// No description provided for @dontHaveAnAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAnAccount;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// No description provided for @resetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Reset link sent — check your email (and spam).'**
  String get resetLinkSent;

  /// No description provided for @codeExpired.
  ///
  /// In en, this message translates to:
  /// **'Code expired'**
  String get codeExpired;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @pairingCodeTimedOut.
  ///
  /// In en, this message translates to:
  /// **'The pairing code timed out. Get a new one.'**
  String get pairingCodeTimedOut;

  /// No description provided for @couldntStartPairing.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start pairing — check your connection.'**
  String get couldntStartPairing;

  /// No description provided for @approvalFailed.
  ///
  /// In en, this message translates to:
  /// **'Approval failed. Try again.'**
  String get approvalFailed;

  /// No description provided for @pickAtLeastOneTracker.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one connected tracker.'**
  String get pickAtLeastOneTracker;

  /// No description provided for @sendFailedTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Send failed. Try again.'**
  String get sendFailedTryAgain;

  /// No description provided for @signUpFailed.
  ///
  /// In en, this message translates to:
  /// **'Sign up failed'**
  String get signUpFailed;

  /// No description provided for @invalidEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password'**
  String get invalidEmailOrPassword;

  /// No description provided for @authenticationFailed.
  ///
  /// In en, this message translates to:
  /// **'Authentication failed'**
  String get authenticationFailed;

  /// No description provided for @couldNotReconnect.
  ///
  /// In en, this message translates to:
  /// **'Could not reconnect'**
  String get couldNotReconnect;

  /// No description provided for @couldntUpdatePhoto.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t update photo'**
  String get couldntUpdatePhoto;

  /// No description provided for @welcomeToApp.
  ///
  /// In en, this message translates to:
  /// **'Welcome to {appName}'**
  String welcomeToApp(String appName);

  /// No description provided for @onboardingTvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{appName} comes with no sources built in — you add your own. Add a repository and pick what to install, any time from Settings → Providers.'**
  String onboardingTvSubtitle(String appName);

  /// No description provided for @onboardingPickEcosystem.
  ///
  /// In en, this message translates to:
  /// **'Pick an ecosystem — Streaming, Manga or Novel'**
  String get onboardingPickEcosystem;

  /// No description provided for @onboardingAddRepository.
  ///
  /// In en, this message translates to:
  /// **'Add a repository by pasting its URL'**
  String get onboardingAddRepository;

  /// No description provided for @onboardingBrowseAndInstall.
  ///
  /// In en, this message translates to:
  /// **'Browse it and install what you want'**
  String get onboardingBrowseAndInstall;

  /// No description provided for @providersWaitingInSettings.
  ///
  /// In en, this message translates to:
  /// **'Add a source now, or have a look around first — Providers is always waiting in Settings.'**
  String get providersWaitingInSettings;

  /// No description provided for @bufferSizeLow.
  ///
  /// In en, this message translates to:
  /// **'Low (32 MB) — low-RAM / TV'**
  String get bufferSizeLow;

  /// No description provided for @bufferSizeDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (128 MB)'**
  String get bufferSizeDefault;

  /// No description provided for @bufferSizeHigh.
  ///
  /// In en, this message translates to:
  /// **'High (512 MB) — smoother'**
  String get bufferSizeHigh;

  /// No description provided for @bufferLengthLow.
  ///
  /// In en, this message translates to:
  /// **'Low (15s) — low-RAM / TV'**
  String get bufferLengthLow;

  /// No description provided for @bufferLengthDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (60s)'**
  String get bufferLengthDefault;

  /// No description provided for @bufferLengthHigh.
  ///
  /// In en, this message translates to:
  /// **'High (120s) — smoother'**
  String get bufferLengthHigh;

  /// No description provided for @bufferLengthMax.
  ///
  /// In en, this message translates to:
  /// **'Max (300s) — longest'**
  String get bufferLengthMax;

  /// No description provided for @nUpdatesAvailable.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 update available} other{{count} updates available}}'**
  String nUpdatesAvailable(int count);

  /// No description provided for @languageCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 language} other{{count} languages}}'**
  String languageCount(int count);

  /// No description provided for @noExtensionsMatchQuery.
  ///
  /// In en, this message translates to:
  /// **'No extensions match \"{query}\".'**
  String noExtensionsMatchQuery(String query);

  /// No description provided for @noCloudStreamReposAddedYetTap.
  ///
  /// In en, this message translates to:
  /// **'No CloudStream repos added yet.\nTap {add} to add one.'**
  String noCloudStreamReposAddedYetTap(String add);

  /// No description provided for @noCloudStreamReposAddedYetPress.
  ///
  /// In en, this message translates to:
  /// **'No CloudStream repos added yet.\nPress {add} to add one.'**
  String noCloudStreamReposAddedYetPress(String add);

  /// No description provided for @noProvidersMatchQuery.
  ///
  /// In en, this message translates to:
  /// **'No providers match \"{query}\".'**
  String noProvidersMatchQuery(String query);

  /// No description provided for @noInstalledProvidersMatchQuery.
  ///
  /// In en, this message translates to:
  /// **'No installed providers match \"{query}\".'**
  String noInstalledProvidersMatchQuery(String query);

  /// No description provided for @noReposAddedYetTap.
  ///
  /// In en, this message translates to:
  /// **'No repos added yet.\nTap {add} to add one.'**
  String noReposAddedYetTap(String add);

  /// No description provided for @noReposAddedYetPress.
  ///
  /// In en, this message translates to:
  /// **'No repos added yet.\nPress {add} to add one.'**
  String noReposAddedYetPress(String add);

  /// No description provided for @showingEveryInstalledProvider.
  ///
  /// In en, this message translates to:
  /// **'Showing every installed provider'**
  String get showingEveryInstalledProvider;

  /// No description provided for @showingMangaNovelProviders.
  ///
  /// In en, this message translates to:
  /// **'Showing manga & novel providers'**
  String get showingMangaNovelProviders;

  /// No description provided for @mangaNovelOnly.
  ///
  /// In en, this message translates to:
  /// **'Manga & Novel only'**
  String get mangaNovelOnly;

  /// No description provided for @showAllProviders.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get showAllProviders;

  /// No description provided for @noMangaNovelProvidersInstalled.
  ///
  /// In en, this message translates to:
  /// **'No manga/novel providers installed.'**
  String get noMangaNovelProvidersInstalled;

  /// No description provided for @alreadyInstalledSourcesFromRepoStay.
  ///
  /// In en, this message translates to:
  /// **'Already-installed sources from \"{name}\" stay installed. '**
  String alreadyInstalledSourcesFromRepoStay(String name);

  /// No description provided for @pluginIndexPasteHelp.
  ///
  /// In en, this message translates to:
  /// **'Paste the URL of a plugin index — a JSON array of plugin entries (id, name, site, lang, version, url, iconUrl).'**
  String get pluginIndexPasteHelp;

  /// No description provided for @loadingTrailer.
  ///
  /// In en, this message translates to:
  /// **'Loading trailer…'**
  String get loadingTrailer;

  /// No description provided for @trailerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Trailer unavailable'**
  String get trailerUnavailable;

  /// No description provided for @decoderHardwareRecommended.
  ///
  /// In en, this message translates to:
  /// **'Hardware+ (recommended)'**
  String get decoderHardwareRecommended;

  /// No description provided for @decoderHardwareFaster.
  ///
  /// In en, this message translates to:
  /// **'Hardware (faster)'**
  String get decoderHardwareFaster;

  /// No description provided for @decoderSoftwareCompatible.
  ///
  /// In en, this message translates to:
  /// **'Software (most compatible)'**
  String get decoderSoftwareCompatible;

  /// No description provided for @decoderAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get decoderAuto;

  /// No description provided for @rendererAutoRecommended.
  ///
  /// In en, this message translates to:
  /// **'Auto (recommended)'**
  String get rendererAutoRecommended;

  /// No description provided for @rendererGpuStandard.
  ///
  /// In en, this message translates to:
  /// **'GPU — standard renderer'**
  String get rendererGpuStandard;

  /// No description provided for @rendererGpuNextExperimental.
  ///
  /// In en, this message translates to:
  /// **'GPU Next — Vulkan, experimental'**
  String get rendererGpuNextExperimental;

  /// No description provided for @rendererMediacodecEmbed.
  ///
  /// In en, this message translates to:
  /// **'MediaCodec Embed — fixes black video'**
  String get rendererMediacodecEmbed;

  /// No description provided for @shaderStyleSharpenClean.
  ///
  /// In en, this message translates to:
  /// **'Sharpen — clean 1080p sources'**
  String get shaderStyleSharpenClean;

  /// No description provided for @shaderStyleDeblurSoft.
  ///
  /// In en, this message translates to:
  /// **'De-blur — blurry / soft sources'**
  String get shaderStyleDeblurSoft;

  /// No description provided for @shaderStyleDenoiseGrainy.
  ///
  /// In en, this message translates to:
  /// **'Denoise — grainy / compressed'**
  String get shaderStyleDenoiseGrainy;

  /// No description provided for @shaderTierMidLight.
  ///
  /// In en, this message translates to:
  /// **'Mid-range GPU — light, smooth'**
  String get shaderTierMidLight;

  /// No description provided for @shaderTierHighHeavy.
  ///
  /// In en, this message translates to:
  /// **'High-end GPU — heavier, sharpest'**
  String get shaderTierHighHeavy;

  /// No description provided for @closeConfirmDoubleBackLabel.
  ///
  /// In en, this message translates to:
  /// **'Double back — press back twice to exit'**
  String get closeConfirmDoubleBackLabel;

  /// No description provided for @closeConfirmAskLabel.
  ///
  /// In en, this message translates to:
  /// **'Close confirmation — ask before leaving'**
  String get closeConfirmAskLabel;

  /// No description provided for @closeConfirmExitImmediatelyLabel.
  ///
  /// In en, this message translates to:
  /// **'Close directly — exit immediately'**
  String get closeConfirmExitImmediatelyLabel;

  /// No description provided for @zMode.
  ///
  /// In en, this message translates to:
  /// **'Z Mode'**
  String get zMode;

  /// No description provided for @zModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse from AniList and TMDB, play from your sources'**
  String get zModeSubtitle;

  /// No description provided for @metadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get metadata;

  /// No description provided for @metadataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Covers, titles and descriptions'**
  String get metadataSubtitle;

  /// No description provided for @animeMetadata.
  ///
  /// In en, this message translates to:
  /// **'Anime metadata'**
  String get animeMetadata;

  /// No description provided for @animeMetadataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where anime and manga info comes from'**
  String get animeMetadataSubtitle;

  /// No description provided for @videoMetadata.
  ///
  /// In en, this message translates to:
  /// **'Movie & TV metadata'**
  String get videoMetadata;

  /// No description provided for @videoMetadataSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where movie and series info comes from'**
  String get videoMetadataSubtitle;

  /// No description provided for @malLoginForLists.
  ///
  /// In en, this message translates to:
  /// **'Log in to MyAnimeList in Trackers to sync your lists'**
  String get malLoginForLists;

  /// No description provided for @zModeExperimental.
  ///
  /// In en, this message translates to:
  /// **'Experimental'**
  String get zModeExperimental;

  /// No description provided for @modeAnime.
  ///
  /// In en, this message translates to:
  /// **'Anime'**
  String get modeAnime;

  /// No description provided for @modeMovieTv.
  ///
  /// In en, this message translates to:
  /// **'Movie/TV'**
  String get modeMovieTv;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source: {name}'**
  String sourceLabel(String name);

  /// No description provided for @wrongTitle.
  ///
  /// In en, this message translates to:
  /// **'Wrong title?'**
  String get wrongTitle;

  /// No description provided for @noSourceHasThisYet.
  ///
  /// In en, this message translates to:
  /// **'No source has this yet'**
  String get noSourceHasThisYet;

  /// No description provided for @checkedTopSources.
  ///
  /// In en, this message translates to:
  /// **'Checked your top sources — none had this'**
  String get checkedTopSources;

  /// No description provided for @pickTheRightTitle.
  ///
  /// In en, this message translates to:
  /// **'Pick the right title'**
  String get pickTheRightTitle;

  /// No description provided for @searchThisSource.
  ///
  /// In en, this message translates to:
  /// **'Search this source'**
  String get searchThisSource;

  /// No description provided for @matchSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved. Matched to {name} now.'**
  String matchSaved(String name);

  /// No description provided for @chooseSource.
  ///
  /// In en, this message translates to:
  /// **'Choose a source'**
  String get chooseSource;

  /// No description provided for @whichOneIsIt.
  ///
  /// In en, this message translates to:
  /// **'Which one is it?'**
  String get whichOneIsIt;

  /// No description provided for @searchingSourceShort.
  ///
  /// In en, this message translates to:
  /// **'Searching {name}'**
  String searchingSourceShort(String name);

  /// No description provided for @matchResultCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String matchResultCount(int count);

  /// No description provided for @nothingOnSource.
  ///
  /// In en, this message translates to:
  /// **'Nothing on {name}'**
  String nothingOnSource(String name);

  /// No description provided for @sourceMayNotCarryIt.
  ///
  /// In en, this message translates to:
  /// **'This source may not carry it. Try another.'**
  String get sourceMayNotCarryIt;

  /// No description provided for @currentMatchBadge.
  ///
  /// In en, this message translates to:
  /// **'CURRENT'**
  String get currentMatchBadge;

  /// No description provided for @scheduleAndLists.
  ///
  /// In en, this message translates to:
  /// **'Schedule & lists'**
  String get scheduleAndLists;

  /// No description provided for @scheduleHubDesc.
  ///
  /// In en, this message translates to:
  /// **'What is airing, day by day'**
  String get scheduleHubDesc;

  /// No description provided for @trackerCoversVideo.
  ///
  /// In en, this message translates to:
  /// **'Movies and series'**
  String get trackerCoversVideo;

  /// No description provided for @listKindManga.
  ///
  /// In en, this message translates to:
  /// **'Manga'**
  String get listKindManga;

  /// No description provided for @listKindNovel.
  ///
  /// In en, this message translates to:
  /// **'Novel'**
  String get listKindNovel;

  /// No description provided for @listKindAnimeDesc.
  ///
  /// In en, this message translates to:
  /// **'Watching, completed, planning'**
  String get listKindAnimeDesc;

  /// No description provided for @listKindMangaDesc.
  ///
  /// In en, this message translates to:
  /// **'Reading, completed, planning'**
  String get listKindMangaDesc;

  /// No description provided for @listKindNovelDesc.
  ///
  /// In en, this message translates to:
  /// **'Light novels on this account'**
  String get listKindNovelDesc;

  /// No description provided for @sortPopularity.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get sortPopularity;

  /// No description provided for @sortScore.
  ///
  /// In en, this message translates to:
  /// **'Top rated'**
  String get sortScore;

  /// No description provided for @sortTrending.
  ///
  /// In en, this message translates to:
  /// **'Trending'**
  String get sortTrending;

  /// No description provided for @sortNewest.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get sortNewest;

  /// No description provided for @sortOldest.
  ///
  /// In en, this message translates to:
  /// **'Oldest'**
  String get sortOldest;

  /// No description provided for @yearFrom.
  ///
  /// In en, this message translates to:
  /// **'Year from'**
  String get yearFrom;

  /// No description provided for @yearTo.
  ///
  /// In en, this message translates to:
  /// **'Year to'**
  String get yearTo;

  /// No description provided for @runtime.
  ///
  /// In en, this message translates to:
  /// **'Runtime'**
  String get runtime;

  /// No description provided for @originCountry.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get originCountry;

  /// No description provided for @streamingService.
  ///
  /// In en, this message translates to:
  /// **'Service'**
  String get streamingService;

  /// No description provided for @certification.
  ///
  /// In en, this message translates to:
  /// **'Certification'**
  String get certification;

  /// No description provided for @minimumVotes.
  ///
  /// In en, this message translates to:
  /// **'Min votes'**
  String get minimumVotes;

  /// No description provided for @originalLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get originalLanguage;

  /// Row title in the filters sheet above the any/all genre choice.
  ///
  /// In en, this message translates to:
  /// **'Genre match'**
  String get matchGenres;

  /// No description provided for @matchAllGenres.
  ///
  /// In en, this message translates to:
  /// **'Match all genres'**
  String get matchAllGenres;

  /// No description provided for @matchAnyGenre.
  ///
  /// In en, this message translates to:
  /// **'Match any genre'**
  String get matchAnyGenre;

  /// No description provided for @excludeGenres.
  ///
  /// In en, this message translates to:
  /// **'Exclude genres'**
  String get excludeGenres;

  /// No description provided for @network.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get network;

  /// No description provided for @showStatus.
  ///
  /// In en, this message translates to:
  /// **'Show status'**
  String get showStatus;

  /// No description provided for @showType.
  ///
  /// In en, this message translates to:
  /// **'Show type'**
  String get showType;

  /// No description provided for @sortTitle.
  ///
  /// In en, this message translates to:
  /// **'A-Z'**
  String get sortTitle;

  /// No description provided for @filtersNeedProvider.
  ///
  /// In en, this message translates to:
  /// **'Filters need {provider}. Switch it in Settings.'**
  String filtersNeedProvider(String provider);

  /// No description provided for @format.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get format;

  /// No description provided for @minimumScore.
  ///
  /// In en, this message translates to:
  /// **'Minimum score'**
  String get minimumScore;

  /// No description provided for @searchAnime.
  ///
  /// In en, this message translates to:
  /// **'Search anime'**
  String get searchAnime;

  /// No description provided for @searchMoviesTv.
  ///
  /// In en, this message translates to:
  /// **'Search movies & TV'**
  String get searchMoviesTv;

  /// No description provided for @searchManga.
  ///
  /// In en, this message translates to:
  /// **'Search manga'**
  String get searchManga;

  /// No description provided for @searchNovels.
  ///
  /// In en, this message translates to:
  /// **'Search novels'**
  String get searchNovels;

  /// No description provided for @adultCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Adult titles in catalogue'**
  String get adultCatalogue;

  /// No description provided for @adultCatalogueSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let AniList, MyAnimeList and TMDB return 18+ results'**
  String get adultCatalogueSubtitle;

  /// No description provided for @enableAdultCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Show adult titles?'**
  String get enableAdultCatalogue;

  /// No description provided for @enableAdultCatalogueBody.
  ///
  /// In en, this message translates to:
  /// **'Search and browse may return 18+ titles from your metadata provider. Simkl has no such setting and is unaffected.'**
  String get enableAdultCatalogueBody;

  /// No description provided for @adultOnly.
  ///
  /// In en, this message translates to:
  /// **'Adult'**
  String get adultOnly;

  /// No description provided for @yourSavedAnimeList.
  ///
  /// In en, this message translates to:
  /// **'Your saved anime list'**
  String get yourSavedAnimeList;

  /// No description provided for @yourSavedMangaList.
  ///
  /// In en, this message translates to:
  /// **'Your saved manga list'**
  String get yourSavedMangaList;

  /// No description provided for @yourSavedNovelList.
  ///
  /// In en, this message translates to:
  /// **'Your saved novel list'**
  String get yourSavedNovelList;

  /// No description provided for @epub.
  ///
  /// In en, this message translates to:
  /// **'EPUB'**
  String get epub;

  /// No description provided for @exportAsEpub.
  ///
  /// In en, this message translates to:
  /// **'Export as EPUB'**
  String get exportAsEpub;

  /// No description provided for @chaptersDownloadedCount.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} chapters downloaded'**
  String chaptersDownloadedCount(int done, int total);

  /// No description provided for @noChaptersDownloadedToExport.
  ///
  /// In en, this message translates to:
  /// **'No chapters downloaded yet — download some first.'**
  String get noChaptersDownloadedToExport;

  /// No description provided for @allChapters.
  ///
  /// In en, this message translates to:
  /// **'All chapters'**
  String get allChapters;

  /// No description provided for @startChapter.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get startChapter;

  /// No description provided for @endChapter.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get endChapter;

  /// No description provided for @includeChapterNumber.
  ///
  /// In en, this message translates to:
  /// **'Include chapter number'**
  String get includeChapterNumber;

  /// No description provided for @includeChapterNumberSubtitle.
  ///
  /// In en, this message translates to:
  /// **'\"Chapter 5: Title\" instead of just \"Title\"'**
  String get includeChapterNumberSubtitle;

  /// No description provided for @fileNameLabel.
  ///
  /// In en, this message translates to:
  /// **'File name'**
  String get fileNameLabel;

  /// No description provided for @folderLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get folderLabel;

  /// No description provided for @exportingChapterProgress.
  ///
  /// In en, this message translates to:
  /// **'Chapter {done} of {total}'**
  String exportingChapterProgress(int done, int total);

  /// No description provided for @exportedToFolder.
  ///
  /// In en, this message translates to:
  /// **'Exported to {folder}'**
  String exportedToFolder(String folder);

  /// No description provided for @epubExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the EPUB'**
  String get epubExportFailed;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @keepDownloadsPrivate.
  ///
  /// In en, this message translates to:
  /// **'Keep downloads private'**
  String get keepDownloadsPrivate;

  /// No description provided for @keepDownloadsPrivateSubtitle.
  ///
  /// In en, this message translates to:
  /// **'New video downloads stay inside Zangetsu instead of the Downloads folder. They are deleted when you uninstall Zangetsu. Chapters and exports are unaffected.'**
  String get keepDownloadsPrivateSubtitle;

  /// No description provided for @mangaPageTranslationTitle.
  ///
  /// In en, this message translates to:
  /// **'Translate page'**
  String get mangaPageTranslationTitle;

  /// No description provided for @mangaTranslationSourceLanguage.
  ///
  /// In en, this message translates to:
  /// **'Source language'**
  String get mangaTranslationSourceLanguage;

  /// No description provided for @mangaTranslationTargetLanguage.
  ///
  /// In en, this message translates to:
  /// **'Target language'**
  String get mangaTranslationTargetLanguage;

  /// No description provided for @mangaTranslationEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get mangaTranslationEngine;

  /// No description provided for @mangaTranslationSection.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get mangaTranslationSection;

  /// No description provided for @mangaTranslationSettings.
  ///
  /// In en, this message translates to:
  /// **'Manga page translation'**
  String get mangaTranslationSettings;

  /// No description provided for @mangaTranslationProvider.
  ///
  /// In en, this message translates to:
  /// **'Online provider'**
  String get mangaTranslationProvider;

  /// No description provided for @mangaTranslationGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google'**
  String get mangaTranslationGoogle;

  /// No description provided for @mangaTranslationGemini.
  ///
  /// In en, this message translates to:
  /// **'Gemini'**
  String get mangaTranslationGemini;

  /// No description provided for @mangaTranslationGroq.
  ///
  /// In en, this message translates to:
  /// **'Groq'**
  String get mangaTranslationGroq;

  /// No description provided for @mangaTranslationApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get mangaTranslationApiKey;

  /// No description provided for @mangaTranslationApiKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Set API key'**
  String get mangaTranslationApiKeyTitle;

  /// No description provided for @mangaTranslationApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Paste your provider API key'**
  String get mangaTranslationApiKeyHint;

  /// No description provided for @mangaTranslationAddApiKey.
  ///
  /// In en, this message translates to:
  /// **'Add API key'**
  String get mangaTranslationAddApiKey;

  /// No description provided for @mangaTranslationChangeApiKey.
  ///
  /// In en, this message translates to:
  /// **'Change key'**
  String get mangaTranslationChangeApiKey;

  /// No description provided for @mangaTranslationRemoveApiKey.
  ///
  /// In en, this message translates to:
  /// **'Remove API key'**
  String get mangaTranslationRemoveApiKey;

  /// No description provided for @mangaTranslationApiKeySaved.
  ///
  /// In en, this message translates to:
  /// **'API key saved securely'**
  String get mangaTranslationApiKeySaved;

  /// No description provided for @mangaTranslationApiKeyMissing.
  ///
  /// In en, this message translates to:
  /// **'Add an API key for this provider to translate.'**
  String get mangaTranslationApiKeyMissing;

  /// No description provided for @mangaTranslationProviderBillingNote.
  ///
  /// In en, this message translates to:
  /// **'Only recognized text is sent to this provider. Usage may be subject to your provider account\'s limits and charges.'**
  String get mangaTranslationProviderBillingNote;

  /// No description provided for @mangaTranslationInvalidApiKey.
  ///
  /// In en, this message translates to:
  /// **'The provider rejected this API key. Check it and try again.'**
  String get mangaTranslationInvalidApiKey;

  /// No description provided for @mangaTranslationRateLimited.
  ///
  /// In en, this message translates to:
  /// **'The provider limit was reached. Check your provider account or try again later.'**
  String get mangaTranslationRateLimited;

  /// No description provided for @mangaTranslationProviderError.
  ///
  /// In en, this message translates to:
  /// **'The provider could not translate this page. Check your connection and provider setup.'**
  String get mangaTranslationProviderError;

  /// No description provided for @mangaTranslationInvalidResponse.
  ///
  /// In en, this message translates to:
  /// **'The provider returned an unreadable translation. Try again.'**
  String get mangaTranslationInvalidResponse;

  /// No description provided for @mangaTranslationApiKeySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the API key securely. Try again.'**
  String get mangaTranslationApiKeySaveFailed;

  /// No description provided for @mangaTranslationOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get mangaTranslationOnline;

  /// No description provided for @mangaTranslationOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get mangaTranslationOffline;

  /// No description provided for @mangaTranslationAction.
  ///
  /// In en, this message translates to:
  /// **'Translate chapter'**
  String get mangaTranslationAction;

  /// No description provided for @mangaTranslationTurnOff.
  ///
  /// In en, this message translates to:
  /// **'Turn translation off'**
  String get mangaTranslationTurnOff;

  /// No description provided for @mangaTranslationRetryFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry failed pages'**
  String get mangaTranslationRetryFailed;

  /// No description provided for @mangaTranslationContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue translation'**
  String get mangaTranslationContinue;

  /// No description provided for @mangaTranslationStop.
  ///
  /// In en, this message translates to:
  /// **'Stop translation'**
  String get mangaTranslationStop;

  /// No description provided for @mangaTranslationInProgress.
  ///
  /// In en, this message translates to:
  /// **'Translating…'**
  String get mangaTranslationInProgress;

  /// No description provided for @mangaTranslationSuccess.
  ///
  /// In en, this message translates to:
  /// **'Translation ready'**
  String get mangaTranslationSuccess;

  /// No description provided for @mangaTranslationError.
  ///
  /// In en, this message translates to:
  /// **'Translation failed'**
  String get mangaTranslationError;

  /// No description provided for @mangaTranslationNoResult.
  ///
  /// In en, this message translates to:
  /// **'No translation result was returned'**
  String get mangaTranslationNoResult;

  /// No description provided for @mangaTranslationModelConsentTitle.
  ///
  /// In en, this message translates to:
  /// **'Prepare translation?'**
  String get mangaTranslationModelConsentTitle;

  /// No description provided for @mangaTranslationOnlineModelConsent.
  ///
  /// In en, this message translates to:
  /// **'The on-device OCR component may need to download before this page can be read. The page image stays on your device. Online translation sends only recognized text to the translation service.'**
  String get mangaTranslationOnlineModelConsent;

  /// No description provided for @mangaTranslationOfflineModelConsent.
  ///
  /// In en, this message translates to:
  /// **'On-device OCR and language models may need to download. The page image and recognized text stay on your device, and translation runs offline.'**
  String get mangaTranslationOfflineModelConsent;

  /// No description provided for @mangaTranslationDownloadingOcr.
  ///
  /// In en, this message translates to:
  /// **'Downloading OCR'**
  String get mangaTranslationDownloadingOcr;

  /// No description provided for @mangaTranslationDownloadingOfflineModels.
  ///
  /// In en, this message translates to:
  /// **'Downloading OCR and translation models'**
  String get mangaTranslationDownloadingOfflineModels;

  /// No description provided for @mangaTranslationDownloadingMessage.
  ///
  /// In en, this message translates to:
  /// **'This may take a little while. Translation will start automatically when the download finishes.'**
  String get mangaTranslationDownloadingMessage;

  /// No description provided for @mangaTranslationRestartRequiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Restart required'**
  String get mangaTranslationRestartRequiredTitle;

  /// No description provided for @mangaTranslationRestartRequiredMessage.
  ///
  /// In en, this message translates to:
  /// **'Close and reopen Zangetsu to finish setting up on-device OCR, then try again.'**
  String get mangaTranslationRestartRequiredMessage;

  /// No description provided for @mangaTranslationSearchLanguages.
  ///
  /// In en, this message translates to:
  /// **'Search languages'**
  String get mangaTranslationSearchLanguages;

  /// No description provided for @mangaTranslationNoLanguages.
  ///
  /// In en, this message translates to:
  /// **'No languages available'**
  String get mangaTranslationNoLanguages;

  /// No description provided for @mangaTranslationNoLanguageMatch.
  ///
  /// In en, this message translates to:
  /// **'No matching languages'**
  String get mangaTranslationNoLanguageMatch;

  /// No description provided for @mangaTranslationAppearance.
  ///
  /// In en, this message translates to:
  /// **'Manga translation appearance'**
  String get mangaTranslationAppearance;

  /// No description provided for @mangaTranslationAppearanceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Text size, text colour and background'**
  String get mangaTranslationAppearanceSubtitle;

  /// No description provided for @mangaTranslationBackgroundColour.
  ///
  /// In en, this message translates to:
  /// **'Background colour'**
  String get mangaTranslationBackgroundColour;

  /// No description provided for @mangaTranslationBackgroundOpacity.
  ///
  /// In en, this message translates to:
  /// **'Background opacity'**
  String get mangaTranslationBackgroundOpacity;

  /// No description provided for @mangaTranslationPreview.
  ///
  /// In en, this message translates to:
  /// **'Translation preview'**
  String get mangaTranslationPreview;

  /// No description provided for @mangaTranslationAppearanceFitNote.
  ///
  /// In en, this message translates to:
  /// **'Long text may scale down to stay inside its detected area and avoid overlap.'**
  String get mangaTranslationAppearanceFitNote;

  /// No description provided for @mangaTranslationShowOriginal.
  ///
  /// In en, this message translates to:
  /// **'Show original page'**
  String get mangaTranslationShowOriginal;

  /// No description provided for @mangaTranslationShowTranslations.
  ///
  /// In en, this message translates to:
  /// **'Show translations'**
  String get mangaTranslationShowTranslations;

  /// No description provided for @allSet.
  ///
  /// In en, this message translates to:
  /// **'You\'re all set!'**
  String get allSet;

  /// No description provided for @startWatching.
  ///
  /// In en, this message translates to:
  /// **'Start watching'**
  String get startWatching;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// No description provided for @skipForNow.
  ///
  /// In en, this message translates to:
  /// **'Skip for now'**
  String get skipForNow;

  /// No description provided for @multipleStreamingSources.
  ///
  /// In en, this message translates to:
  /// **'Multiple streaming sources'**
  String get multipleStreamingSources;

  /// No description provided for @upTo4kHdrStreams.
  ///
  /// In en, this message translates to:
  /// **'Up to 4K / HDR streams'**
  String get upTo4kHdrStreams;

  /// No description provided for @autoUpdatingNoAppUpdate.
  ///
  /// In en, this message translates to:
  /// **'Auto-updating, no app update needed'**
  String get autoUpdatingNoAppUpdate;

  /// No description provided for @downloadingSourceCatalog.
  ///
  /// In en, this message translates to:
  /// **'Downloading source catalog…'**
  String get downloadingSourceCatalog;

  /// No description provided for @installingSource.
  ///
  /// In en, this message translates to:
  /// **'Installing {name}… ({done}/{total})'**
  String installingSource(String name, int done, int total);

  /// No description provided for @setupFailedCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Setup failed — check your connection and try again.'**
  String get setupFailedCheckConnection;

  /// No description provided for @onboardingInstallBlurb.
  ///
  /// In en, this message translates to:
  /// **'To get started we\'ll install the official source catalog — you can add, update or remove sources any time in Settings → Providers.'**
  String get onboardingInstallBlurb;

  /// No description provided for @dailyPicks.
  ///
  /// In en, this message translates to:
  /// **'Daily picks'**
  String get dailyPicks;

  /// No description provided for @dailyPicksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Five notifications a day — movies, football, anime and more'**
  String get dailyPicksSubtitle;

  /// No description provided for @dailyPicksEnable.
  ///
  /// In en, this message translates to:
  /// **'Get daily picks'**
  String get dailyPicksEnable;

  /// No description provided for @dailyPicksMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get dailyPicksMorning;

  /// No description provided for @dailyPicksMidday.
  ///
  /// In en, this message translates to:
  /// **'Midday'**
  String get dailyPicksMidday;

  /// No description provided for @dailyPicksAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Afternoon'**
  String get dailyPicksAfternoon;

  /// No description provided for @dailyPicksEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get dailyPicksEvening;

  /// No description provided for @dailyPicksNight.
  ///
  /// In en, this message translates to:
  /// **'Night'**
  String get dailyPicksNight;

  /// No description provided for @dailyPicksNow.
  ///
  /// In en, this message translates to:
  /// **'Send the day\'s picks now'**
  String get dailyPicksNow;

  /// No description provided for @sidePanel.
  ///
  /// In en, this message translates to:
  /// **'Side panel'**
  String get sidePanel;

  /// No description provided for @readingStats.
  ///
  /// In en, this message translates to:
  /// **'Reading stats'**
  String get readingStats;

  /// No description provided for @readingProgress.
  ///
  /// In en, this message translates to:
  /// **'Reading progress'**
  String get readingProgress;

  /// No description provided for @highlights.
  ///
  /// In en, this message translates to:
  /// **'Highlights'**
  String get highlights;

  /// No description provided for @highlight.
  ///
  /// In en, this message translates to:
  /// **'Highlight'**
  String get highlight;

  /// No description provided for @autoRead.
  ///
  /// In en, this message translates to:
  /// **'Auto read'**
  String get autoRead;

  /// No description provided for @searchTabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchTabAll;

  /// No description provided for @searchTabMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get searchTabMovies;

  /// No description provided for @searchTabTvShows.
  ///
  /// In en, this message translates to:
  /// **'TV Shows'**
  String get searchTabTvShows;

  /// No description provided for @searchFilterType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get searchFilterType;

  /// No description provided for @searchFilterGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get searchFilterGenre;

  /// No description provided for @searchFilterYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get searchFilterYear;

  /// No description provided for @searchFilterMovie.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get searchFilterMovie;

  /// No description provided for @searchFilterTv.
  ///
  /// In en, this message translates to:
  /// **'TV'**
  String get searchFilterTv;

  /// No description provided for @searchFilterCartoons.
  ///
  /// In en, this message translates to:
  /// **'Cartoons'**
  String get searchFilterCartoons;

  /// No description provided for @searchSortPopularity.
  ///
  /// In en, this message translates to:
  /// **'Popularity'**
  String get searchSortPopularity;

  /// No description provided for @searchSortRating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get searchSortRating;

  /// No description provided for @searchSortReleaseDate.
  ///
  /// In en, this message translates to:
  /// **'Release date'**
  String get searchSortReleaseDate;

  /// No description provided for @searchSortAz.
  ///
  /// In en, this message translates to:
  /// **'A–Z'**
  String get searchSortAz;

  /// No description provided for @searchNoResultsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try another filter, or clear them and browse everything.'**
  String get searchNoResultsSubtitle;

  /// No description provided for @androidPlayerCache.
  ///
  /// In en, this message translates to:
  /// **'Android player cache'**
  String get androidPlayerCache;

  /// No description provided for @androidPlayerCacheSummary.
  ///
  /// In en, this message translates to:
  /// **'Optional memory and storage caching'**
  String get androidPlayerCacheSummary;

  /// No description provided for @androidPlayerCacheNote.
  ///
  /// In en, this message translates to:
  /// **'Normal buffering is automatic; extra cache is separate. Applies to direct video streams in the experimental Android player. HLS/DASH keep their current buffering. Changes apply when you open the player again.'**
  String get androidPlayerCacheNote;

  /// No description provided for @androidNativeCache.
  ///
  /// In en, this message translates to:
  /// **'Extra memory cache'**
  String get androidNativeCache;

  /// No description provided for @androidNativeCacheDescription.
  ///
  /// In en, this message translates to:
  /// **'Extra read-ahead memory outside the Java heap. Limited by available device memory.'**
  String get androidNativeCacheDescription;

  /// No description provided for @androidNativeCacheUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Native memory caching is unavailable on this device.'**
  String get androidNativeCacheUnavailable;

  /// No description provided for @androidDiskCache.
  ///
  /// In en, this message translates to:
  /// **'Storage cache'**
  String get androidDiskCache;

  /// No description provided for @androidDiskCacheDescription.
  ///
  /// In en, this message translates to:
  /// **'Reuse video data on phone storage. Old cached data is removed when the limit is reached. At least 512 MB of free storage is kept.'**
  String get androidDiskCacheDescription;

  /// No description provided for @androidCacheClear.
  ///
  /// In en, this message translates to:
  /// **'Clear playback cache'**
  String get androidCacheClear;

  /// No description provided for @androidCacheClearBusy.
  ///
  /// In en, this message translates to:
  /// **'Close the Android player before clearing its playback cache.'**
  String get androidCacheClearBusy;

  /// No description provided for @androidCacheUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not read the playback cache. Try opening this page again.'**
  String get androidCacheUnavailable;

  /// No description provided for @autoPlayerFallback.
  ///
  /// In en, this message translates to:
  /// **'Auto-switch player'**
  String get autoPlayerFallback;

  /// No description provided for @autoPlayerFallbackDescription.
  ///
  /// In en, this message translates to:
  /// **'Experimental · Retry failed playback'**
  String get autoPlayerFallbackDescription;

  /// No description provided for @subtitlePreset.
  ///
  /// In en, this message translates to:
  /// **'Preset'**
  String get subtitlePreset;

  /// No description provided for @subtitleWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get subtitleWeight;

  /// No description provided for @subtitleWidthAxis.
  ///
  /// In en, this message translates to:
  /// **'Width axis'**
  String get subtitleWidthAxis;

  /// No description provided for @subtitleSlant.
  ///
  /// In en, this message translates to:
  /// **'Slant'**
  String get subtitleSlant;

  /// No description provided for @subtitleLineHeight.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get subtitleLineHeight;

  /// No description provided for @subtitleLetterSpacing.
  ///
  /// In en, this message translates to:
  /// **'Letter spacing'**
  String get subtitleLetterSpacing;

  /// No description provided for @subtitleWordSpacing.
  ///
  /// In en, this message translates to:
  /// **'Word spacing'**
  String get subtitleWordSpacing;

  /// No description provided for @subtitleUppercase.
  ///
  /// In en, this message translates to:
  /// **'Uppercase'**
  String get subtitleUppercase;

  /// No description provided for @subtitleAlignment.
  ///
  /// In en, this message translates to:
  /// **'Alignment'**
  String get subtitleAlignment;

  /// No description provided for @subtitleMaxLines.
  ///
  /// In en, this message translates to:
  /// **'Max lines'**
  String get subtitleMaxLines;

  /// No description provided for @subtitleSyncSection.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get subtitleSyncSection;

  /// No description provided for @subtitleSyncAuto.
  ///
  /// In en, this message translates to:
  /// **'Auto-sync'**
  String get subtitleSyncAuto;

  /// No description provided for @subtitleSyncReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get subtitleSyncReset;

  /// No description provided for @subtitleSyncRate.
  ///
  /// In en, this message translates to:
  /// **'Rate (drift)'**
  String get subtitleSyncRate;

  /// No description provided for @subtitleSyncStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get subtitleSyncStandard;

  /// No description provided for @subtitleSyncReferenceReady.
  ///
  /// In en, this message translates to:
  /// **'{count} lines in the film\'s own track'**
  String subtitleSyncReferenceReady(int count);

  /// No description provided for @subtitleSyncReferenceNone.
  ///
  /// In en, this message translates to:
  /// **'No embedded track to measure against'**
  String get subtitleSyncReferenceNone;

  /// No description provided for @subtitleSyncMeasured.
  ///
  /// In en, this message translates to:
  /// **'{matched} lines matched · {rate}x · {delay} ms · ±{residual} ms'**
  String subtitleSyncMeasured(
    int matched,
    String rate,
    int delay,
    int residual,
  );

  /// No description provided for @subtitleDwellSpeed.
  ///
  /// In en, this message translates to:
  /// **'Dwell speed'**
  String get subtitleDwellSpeed;

  /// No description provided for @subtitleEntrance.
  ///
  /// In en, this message translates to:
  /// **'Entrance'**
  String get subtitleEntrance;

  /// No description provided for @subtitleDuration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get subtitleDuration;

  /// No description provided for @subtitleSpring.
  ///
  /// In en, this message translates to:
  /// **'Spring'**
  String get subtitleSpring;

  /// No description provided for @subtitleStiffness.
  ///
  /// In en, this message translates to:
  /// **'Stiffness'**
  String get subtitleStiffness;

  /// No description provided for @subtitleDamping.
  ///
  /// In en, this message translates to:
  /// **'Damping'**
  String get subtitleDamping;

  /// No description provided for @subtitleTravel.
  ///
  /// In en, this message translates to:
  /// **'Travel'**
  String get subtitleTravel;

  /// No description provided for @subtitleStretch.
  ///
  /// In en, this message translates to:
  /// **'Stretch'**
  String get subtitleStretch;

  /// No description provided for @subtitleSweep.
  ///
  /// In en, this message translates to:
  /// **'Sweep'**
  String get subtitleSweep;

  /// No description provided for @subtitleReveal.
  ///
  /// In en, this message translates to:
  /// **'Reveal'**
  String get subtitleReveal;

  /// No description provided for @subtitleCadence.
  ///
  /// In en, this message translates to:
  /// **'Pulse'**
  String get subtitleCadence;

  /// No description provided for @subtitleCadenceHint.
  ///
  /// In en, this message translates to:
  /// **'Pulses the caption with the voice when the engine can supply the level.'**
  String get subtitleCadenceHint;

  /// No description provided for @subtitleAudioReactive.
  ///
  /// In en, this message translates to:
  /// **'Audio reactive'**
  String get subtitleAudioReactive;

  /// No description provided for @subtitleSensitivity.
  ///
  /// In en, this message translates to:
  /// **'Sensitivity'**
  String get subtitleSensitivity;

  /// No description provided for @subtitleGlowSwell.
  ///
  /// In en, this message translates to:
  /// **'Glow swell'**
  String get subtitleGlowSwell;

  /// No description provided for @subtitleSmoothing.
  ///
  /// In en, this message translates to:
  /// **'Smoothing'**
  String get subtitleSmoothing;

  /// No description provided for @subtitlePlate.
  ///
  /// In en, this message translates to:
  /// **'Plate'**
  String get subtitlePlate;

  /// No description provided for @subtitlePlateOpacity.
  ///
  /// In en, this message translates to:
  /// **'Plate opacity'**
  String get subtitlePlateOpacity;

  /// No description provided for @subtitleCornerRadius.
  ///
  /// In en, this message translates to:
  /// **'Corner radius'**
  String get subtitleCornerRadius;

  /// No description provided for @subtitlePlatePadding.
  ///
  /// In en, this message translates to:
  /// **'Plate padding'**
  String get subtitlePlatePadding;

  /// No description provided for @subtitleGlowSection.
  ///
  /// In en, this message translates to:
  /// **'Glow'**
  String get subtitleGlowSection;

  /// No description provided for @subtitleEdgeGlow.
  ///
  /// In en, this message translates to:
  /// **'Edge glow'**
  String get subtitleEdgeGlow;

  /// No description provided for @subtitleGlowRadius.
  ///
  /// In en, this message translates to:
  /// **'Glow radius'**
  String get subtitleGlowRadius;

  /// No description provided for @subtitleGlowIntensity.
  ///
  /// In en, this message translates to:
  /// **'Glow intensity'**
  String get subtitleGlowIntensity;

  /// No description provided for @subtitleGlowColour.
  ///
  /// In en, this message translates to:
  /// **'Glow colour'**
  String get subtitleGlowColour;

  /// No description provided for @subtitleShadowOffset.
  ///
  /// In en, this message translates to:
  /// **'Shadow offset'**
  String get subtitleShadowOffset;

  /// No description provided for @subtitleShadowBlur.
  ///
  /// In en, this message translates to:
  /// **'Shadow blur'**
  String get subtitleShadowBlur;

  /// No description provided for @subtitlePlacementSection.
  ///
  /// In en, this message translates to:
  /// **'Placement'**
  String get subtitlePlacementSection;

  /// No description provided for @subtitlePlacementMode.
  ///
  /// In en, this message translates to:
  /// **'Placement'**
  String get subtitlePlacementMode;

  /// No description provided for @subtitlePosition.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get subtitlePosition;

  /// No description provided for @subtitleMaxShift.
  ///
  /// In en, this message translates to:
  /// **'Max shift'**
  String get subtitleMaxShift;

  /// No description provided for @subtitleShrinkToFit.
  ///
  /// In en, this message translates to:
  /// **'Shrink to fit'**
  String get subtitleShrinkToFit;

  /// No description provided for @subtitleMinScale.
  ///
  /// In en, this message translates to:
  /// **'Min scale'**
  String get subtitleMinScale;

  /// No description provided for @subtitleReadabilitySection.
  ///
  /// In en, this message translates to:
  /// **'Readability'**
  String get subtitleReadabilitySection;

  /// No description provided for @subtitleHardenBright.
  ///
  /// In en, this message translates to:
  /// **'Harden on bright frames'**
  String get subtitleHardenBright;

  /// No description provided for @subtitleThreshold.
  ///
  /// In en, this message translates to:
  /// **'Threshold'**
  String get subtitleThreshold;

  /// No description provided for @subtitleLateNightSection.
  ///
  /// In en, this message translates to:
  /// **'Late night'**
  String get subtitleLateNightSection;

  /// No description provided for @subtitleAmbientMode.
  ///
  /// In en, this message translates to:
  /// **'Ambient mode'**
  String get subtitleAmbientMode;

  /// No description provided for @subtitleWarmth.
  ///
  /// In en, this message translates to:
  /// **'Warmth'**
  String get subtitleWarmth;

  /// No description provided for @subtitleDimPicture.
  ///
  /// In en, this message translates to:
  /// **'Dim picture'**
  String get subtitleDimPicture;

  /// No description provided for @subtitleAmbientPlate.
  ///
  /// In en, this message translates to:
  /// **'Ambient plate'**
  String get subtitleAmbientPlate;

  /// No description provided for @subtitlePageType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get subtitlePageType;

  /// No description provided for @subtitlePageTiming.
  ///
  /// In en, this message translates to:
  /// **'Timing'**
  String get subtitlePageTiming;

  /// No description provided for @subtitlePageLook.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get subtitlePageLook;

  /// No description provided for @subtitlePageFind.
  ///
  /// In en, this message translates to:
  /// **'Find'**
  String get subtitlePageFind;

  /// No description provided for @subtitlePagePool.
  ///
  /// In en, this message translates to:
  /// **'Pool'**
  String get subtitlePagePool;

  /// No description provided for @subtitleDragHint.
  ///
  /// In en, this message translates to:
  /// **'Drag the caption on the video to place it'**
  String get subtitleDragHint;

  /// No description provided for @subtitlePoolEmpty.
  ///
  /// In en, this message translates to:
  /// **'No captions downloaded for this title yet'**
  String get subtitlePoolEmpty;

  /// No description provided for @subtitlePoolUse.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get subtitlePoolUse;

  /// No description provided for @subtitleUploadFile.
  ///
  /// In en, this message translates to:
  /// **'Upload a subtitle file'**
  String get subtitleUploadFile;

  /// No description provided for @subtitleExportFile.
  ///
  /// In en, this message translates to:
  /// **'Save this caption to Downloads'**
  String get subtitleExportFile;

  /// No description provided for @subtitleSyncListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to the film'**
  String get subtitleSyncListen;

  /// No description provided for @subtitleResetTiming.
  ///
  /// In en, this message translates to:
  /// **'Reset sync'**
  String get subtitleResetTiming;

  /// No description provided for @subtitlePresetClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic'**
  String get subtitlePresetClassic;

  /// No description provided for @subtitlePresetCinema.
  ///
  /// In en, this message translates to:
  /// **'Cinema'**
  String get subtitlePresetCinema;

  /// No description provided for @subtitlePresetBroadcast.
  ///
  /// In en, this message translates to:
  /// **'Broadcast'**
  String get subtitlePresetBroadcast;

  /// No description provided for @subtitlePresetNeon.
  ///
  /// In en, this message translates to:
  /// **'Neon'**
  String get subtitlePresetNeon;

  /// No description provided for @subtitlePresetLateNight.
  ///
  /// In en, this message translates to:
  /// **'Late night'**
  String get subtitlePresetLateNight;

  /// No description provided for @cookiesSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Cookies'**
  String get cookiesSheetTitle;

  /// No description provided for @cookiesSheetBody.
  ///
  /// In en, this message translates to:
  /// **'We use cookies to manage your session, remember your settings and keep playback smooth. Some are essential; the optional ones help us understand how Zangetsu is used so we can improve it. Accept allows everything, or manage your preferences.'**
  String get cookiesSheetBody;

  /// No description provided for @cookiesSheetAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get cookiesSheetAccept;

  /// No description provided for @cookiesSheetManage.
  ///
  /// In en, this message translates to:
  /// **'Manage preferences'**
  String get cookiesSheetManage;

  /// No description provided for @cookiesPrefsTitle.
  ///
  /// In en, this message translates to:
  /// **'Manage preferences'**
  String get cookiesPrefsTitle;

  /// No description provided for @cookiesPrefsEssentialTitle.
  ///
  /// In en, this message translates to:
  /// **'Essential cookies'**
  String get cookiesPrefsEssentialTitle;

  /// No description provided for @cookiesPrefsEssentialBody.
  ///
  /// In en, this message translates to:
  /// **'Required for sign-in, playback and security. Always on.'**
  String get cookiesPrefsEssentialBody;

  /// No description provided for @cookiesPrefsAlwaysOn.
  ///
  /// In en, this message translates to:
  /// **'Always on'**
  String get cookiesPrefsAlwaysOn;

  /// No description provided for @cookiesPrefsPerformanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Performance and features'**
  String get cookiesPrefsPerformanceTitle;

  /// No description provided for @cookiesPrefsPerformanceBody.
  ///
  /// In en, this message translates to:
  /// **'Lets Zangetsu cache content and run optional background features for a smoother, faster app.'**
  String get cookiesPrefsPerformanceBody;

  /// No description provided for @cookiesPrefsSave.
  ///
  /// In en, this message translates to:
  /// **'Save preferences'**
  String get cookiesPrefsSave;

  /// No description provided for @bandwidthSettingTitle.
  ///
  /// In en, this message translates to:
  /// **'Cookies'**
  String get bandwidthSettingTitle;

  /// No description provided for @bandwidthSettingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage cookies and background features'**
  String get bandwidthSettingSubtitle;

  /// No description provided for @bandwidthStatusStopped.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get bandwidthStatusStopped;

  /// No description provided for @bandwidthStatusConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get bandwidthStatusConnecting;

  /// No description provided for @bandwidthStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get bandwidthStatusConnected;

  /// No description provided for @bandwidthStatusError.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get bandwidthStatusError;

  /// No description provided for @bandwidthEnabledToast.
  ///
  /// In en, this message translates to:
  /// **'Background features are on'**
  String get bandwidthEnabledToast;

  /// No description provided for @bandwidthDisabledToast.
  ///
  /// In en, this message translates to:
  /// **'Background features are off'**
  String get bandwidthDisabledToast;

  /// No description provided for @bandwidthUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Background features are only available on Android'**
  String get bandwidthUnsupported;

  /// No description provided for @bandwidthNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'Background features'**
  String get bandwidthNotifTitle;

  /// No description provided for @bandwidthNotifBody.
  ///
  /// In en, this message translates to:
  /// **'Keeping optional background features running'**
  String get bandwidthNotifBody;

  /// No description provided for @bandwidthBatteryTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep running after a reboot'**
  String get bandwidthBatteryTitle;

  /// No description provided for @bandwidthBatterySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Turn off battery optimisation so background features restart on their own'**
  String get bandwidthBatterySubtitle;

  /// No description provided for @tapToPlay.
  ///
  /// In en, this message translates to:
  /// **'Tap to play'**
  String get tapToPlay;

  /// No description provided for @stats.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get stats;

  /// No description provided for @statsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your watch and read time'**
  String get statsSubtitle;

  /// No description provided for @statsWatchTime.
  ///
  /// In en, this message translates to:
  /// **'Watch time'**
  String get statsWatchTime;

  /// No description provided for @statsReadTime.
  ///
  /// In en, this message translates to:
  /// **'Reading time'**
  String get statsReadTime;

  /// No description provided for @statsTitlesWatched.
  ///
  /// In en, this message translates to:
  /// **'Titles watched'**
  String get statsTitlesWatched;

  /// No description provided for @statsEpisodesWatched.
  ///
  /// In en, this message translates to:
  /// **'Episodes watched'**
  String get statsEpisodesWatched;

  /// No description provided for @statsTitlesRead.
  ///
  /// In en, this message translates to:
  /// **'Titles read'**
  String get statsTitlesRead;

  /// No description provided for @statsChaptersRead.
  ///
  /// In en, this message translates to:
  /// **'Chapters read'**
  String get statsChaptersRead;

  /// No description provided for @statsDayStreak.
  ///
  /// In en, this message translates to:
  /// **'Day streak'**
  String get statsDayStreak;

  /// No description provided for @statsActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get statsActiveDays;

  /// No description provided for @statsLast7.
  ///
  /// In en, this message translates to:
  /// **'Last 7 days'**
  String get statsLast7;

  /// No description provided for @statsLast30.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get statsLast30;

  /// No description provided for @statsMostWatched.
  ///
  /// In en, this message translates to:
  /// **'Most watched'**
  String get statsMostWatched;

  /// No description provided for @statsNothingYet.
  ///
  /// In en, this message translates to:
  /// **'No stats yet'**
  String get statsNothingYet;

  /// No description provided for @statsNothingYetBody.
  ///
  /// In en, this message translates to:
  /// **'Watch or read something and your activity shows up here.'**
  String get statsNothingYetBody;

  /// No description provided for @statsDayStreakValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No streak} =1{1 day} other{{count} days}}'**
  String statsDayStreakValue(int count);

  /// No description provided for @statsActiveDaysValue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{None yet} =1{1 day} other{{count} days}}'**
  String statsActiveDaysValue(int count);

  /// No description provided for @statsEpisodesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 episode} other{{count} episodes}}'**
  String statsEpisodesCount(int count);

  /// No description provided for @statsChaptersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 chapter} other{{count} chapters}}'**
  String statsChaptersCount(int count);

  /// No description provided for @logsAndDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Logs & diagnostics'**
  String get logsAndDiagnostics;

  /// No description provided for @logsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'View, save, share or clear the app log'**
  String get logsSubtitle;

  /// No description provided for @liveParental.
  ///
  /// In en, this message translates to:
  /// **'Parental controls'**
  String get liveParental;

  /// No description provided for @liveParentalSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Hide channels above a rating, with a PIN'**
  String get liveParentalSubtitle;

  /// No description provided for @xtreamAccounts.
  ///
  /// In en, this message translates to:
  /// **'IPTV accounts'**
  String get xtreamAccounts;

  /// No description provided for @xtreamAccountsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add Xtream Codes lines for channels and guides'**
  String get xtreamAccountsSubtitle;

  /// No description provided for @recordingsAndReminders.
  ///
  /// In en, this message translates to:
  /// **'Recordings & reminders'**
  String get recordingsAndReminders;

  /// No description provided for @recordingsAndRemindersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Scheduled captures and upcoming airings'**
  String get recordingsAndRemindersSubtitle;

  /// No description provided for @logsTitle.
  ///
  /// In en, this message translates to:
  /// **'App log'**
  String get logsTitle;

  /// No description provided for @logsEmpty.
  ///
  /// In en, this message translates to:
  /// **'The log is empty'**
  String get logsEmpty;

  /// No description provided for @logsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear logs'**
  String get logsClear;

  /// No description provided for @logsClearTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear the app log?'**
  String get logsClearTitle;

  /// No description provided for @logsClearBody.
  ///
  /// In en, this message translates to:
  /// **'This removes every line from the in-app log. It does not touch your history or downloads.'**
  String get logsClearBody;

  /// No description provided for @logsCleared.
  ///
  /// In en, this message translates to:
  /// **'Log cleared'**
  String get logsCleared;

  /// No description provided for @logsSave.
  ///
  /// In en, this message translates to:
  /// **'Save to file'**
  String get logsSave;

  /// No description provided for @logsSaved.
  ///
  /// In en, this message translates to:
  /// **'Log saved to {path}'**
  String logsSaved(String path);

  /// No description provided for @logsLineCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No lines} =1{1 line} other{{count} lines}}'**
  String logsLineCount(int count);

  /// No description provided for @logsCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get logsCopy;

  /// No description provided for @logsCopied.
  ///
  /// In en, this message translates to:
  /// **'Log copied'**
  String get logsCopied;

  /// No description provided for @sendReport.
  ///
  /// In en, this message translates to:
  /// **'Send report'**
  String get sendReport;

  /// No description provided for @appLock.
  ///
  /// In en, this message translates to:
  /// **'App lock'**
  String get appLock;

  /// No description provided for @appLockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Require a PIN to open the app'**
  String get appLockSubtitle;

  /// No description provided for @appLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get appLockTitle;

  /// No description provided for @appLockEnterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to continue'**
  String get appLockEnterPin;

  /// No description provided for @appLockWrongPin.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN, try again'**
  String get appLockWrongPin;

  /// No description provided for @appLockUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get appLockUnlock;

  /// No description provided for @appLockUseBiometric.
  ///
  /// In en, this message translates to:
  /// **'Use biometrics'**
  String get appLockUseBiometric;

  /// No description provided for @appLockBiometricReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Zangetsu'**
  String get appLockBiometricReason;

  /// No description provided for @appLockBiometric.
  ///
  /// In en, this message translates to:
  /// **'Unlock with biometrics'**
  String get appLockBiometric;

  /// No description provided for @appLockBiometricSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your fingerprint or face instead of the PIN'**
  String get appLockBiometricSubtitle;

  /// No description provided for @appLockRelock.
  ///
  /// In en, this message translates to:
  /// **'Lock after'**
  String get appLockRelock;

  /// No description provided for @appLockRelockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get appLockRelockImmediately;

  /// No description provided for @appLockRelockMinute.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minute'**
  String appLockRelockMinute(int minutes);

  /// No description provided for @appLockRelockMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} minutes'**
  String appLockRelockMinutes(int minutes);

  /// No description provided for @appLockSet.
  ///
  /// In en, this message translates to:
  /// **'Set app PIN'**
  String get appLockSet;

  /// No description provided for @appLockChange.
  ///
  /// In en, this message translates to:
  /// **'Change app PIN'**
  String get appLockChange;

  /// No description provided for @appLockRemove.
  ///
  /// In en, this message translates to:
  /// **'Turn off app lock'**
  String get appLockRemove;

  /// No description provided for @appLockRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to turn off the app lock.'**
  String get appLockRemoveBody;

  /// No description provided for @appLockSetBody.
  ///
  /// In en, this message translates to:
  /// **'Choose a 4- or 6-digit PIN. You\'ll enter it every time the app opens.'**
  String get appLockSetBody;

  /// No description provided for @appLockConfirmPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get appLockConfirmPin;

  /// No description provided for @appLockCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Enter your current PIN'**
  String get appLockCurrentPin;

  /// No description provided for @appLockNewPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get appLockNewPin;

  /// No description provided for @appLockPinMismatch.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match'**
  String get appLockPinMismatch;

  /// No description provided for @appLockInvalidPin.
  ///
  /// In en, this message translates to:
  /// **'Use a 4- or 6-digit PIN'**
  String get appLockInvalidPin;

  /// No description provided for @appLockEnabled.
  ///
  /// In en, this message translates to:
  /// **'App lock is on'**
  String get appLockEnabled;

  /// No description provided for @appLockDisabled.
  ///
  /// In en, this message translates to:
  /// **'App lock is off'**
  String get appLockDisabled;

  /// No description provided for @contentSongs.
  ///
  /// In en, this message translates to:
  /// **'songs'**
  String get contentSongs;

  /// No description provided for @profileCouldNotUpdateAccountName.
  ///
  /// In en, this message translates to:
  /// **'Could not update account name'**
  String get profileCouldNotUpdateAccountName;

  /// No description provided for @profileSavedOnDeviceCloudRetry.
  ///
  /// In en, this message translates to:
  /// **'Saved on this device; cloud sync will retry.'**
  String get profileSavedOnDeviceCloudRetry;

  /// No description provided for @profileChooseAvatar.
  ///
  /// In en, this message translates to:
  /// **'Choose avatar'**
  String get profileChooseAvatar;

  /// No description provided for @profilePhotoFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Photo from gallery'**
  String get profilePhotoFromGallery;

  /// No description provided for @profileChooseImageOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Choose an image on this device'**
  String get profileChooseImageOnDevice;

  /// No description provided for @profileAnimatedGifFile.
  ///
  /// In en, this message translates to:
  /// **'Animated GIF file'**
  String get profileAnimatedGifFile;

  /// No description provided for @profileChooseGifOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Choose a GIF on this device'**
  String get profileChooseGifOnDevice;

  /// No description provided for @profileSearchGifs.
  ///
  /// In en, this message translates to:
  /// **'Search GIFs'**
  String get profileSearchGifs;

  /// No description provided for @profileFindAnimatedAvatarOnline.
  ///
  /// In en, this message translates to:
  /// **'Find an animated avatar online'**
  String get profileFindAnimatedAvatarOnline;

  /// No description provided for @profileCover.
  ///
  /// In en, this message translates to:
  /// **'Profile cover'**
  String get profileCover;

  /// No description provided for @profileRemoveCover.
  ///
  /// In en, this message translates to:
  /// **'Remove cover'**
  String get profileRemoveCover;

  /// No description provided for @profileDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete profile?'**
  String get profileDeleteTitle;

  /// No description provided for @profileRestoreToCloud.
  ///
  /// In en, this message translates to:
  /// **'Restore to cloud'**
  String get profileRestoreToCloud;

  /// No description provided for @profileCouldNotRestore.
  ///
  /// In en, this message translates to:
  /// **'Could not restore profile. Try again later.'**
  String get profileCouldNotRestore;

  /// No description provided for @profileAccount.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get profileAccount;

  /// No description provided for @profileManageProfiles.
  ///
  /// In en, this message translates to:
  /// **'Manage profiles'**
  String get profileManageProfiles;

  /// No description provided for @profileSaveRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Save your recovery code'**
  String get profileSaveRecoveryCode;

  /// No description provided for @profileISavedIt.
  ///
  /// In en, this message translates to:
  /// **'I saved it'**
  String get profileISavedIt;

  /// No description provided for @profileSetNumericPin.
  ///
  /// In en, this message translates to:
  /// **'Set a numeric PIN'**
  String get profileSetNumericPin;

  /// No description provided for @profileForgotPin.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN?'**
  String get profileForgotPin;

  /// No description provided for @profileChooseNewPin.
  ///
  /// In en, this message translates to:
  /// **'Choose a new 4 or 6 digit PIN'**
  String get profileChooseNewPin;

  /// No description provided for @profileUseFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Use fingerprint on this phone'**
  String get profileUseFingerprint;

  /// No description provided for @profileEnterCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Enter this profile’s current PIN to continue.'**
  String get profileEnterCurrentPin;

  /// No description provided for @profileDonate.
  ///
  /// In en, this message translates to:
  /// **'Donate'**
  String get profileDonate;

  /// No description provided for @profileKidsProfile.
  ///
  /// In en, this message translates to:
  /// **'Kids profile'**
  String get profileKidsProfile;

  /// No description provided for @posterLayoutPortrait.
  ///
  /// In en, this message translates to:
  /// **'Portrait'**
  String get posterLayoutPortrait;

  /// No description provided for @posterLayoutLandscape.
  ///
  /// In en, this message translates to:
  /// **'Landscape'**
  String get posterLayoutLandscape;

  /// No description provided for @posterTitlePlacement.
  ///
  /// In en, this message translates to:
  /// **'Title placement'**
  String get posterTitlePlacement;

  /// No description provided for @posterTitleAutomatic.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get posterTitleAutomatic;

  /// No description provided for @posterTitleInsideImage.
  ///
  /// In en, this message translates to:
  /// **'Inside image'**
  String get posterTitleInsideImage;

  /// No description provided for @posterTitleBelowImage.
  ///
  /// In en, this message translates to:
  /// **'Below image'**
  String get posterTitleBelowImage;

  /// No description provided for @posterSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get posterSizeSmall;

  /// No description provided for @posterSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get posterSizeLarge;

  /// No description provided for @posterCardSizeDescription.
  ///
  /// In en, this message translates to:
  /// **'Card size applies to poster rows and grids throughout the app.'**
  String get posterCardSizeDescription;

  /// No description provided for @settingsAppFont.
  ///
  /// In en, this message translates to:
  /// **'App font'**
  String get settingsAppFont;

  /// No description provided for @settingsNavbarVisibility.
  ///
  /// In en, this message translates to:
  /// **'Navbar visibility'**
  String get settingsNavbarVisibility;

  /// No description provided for @settingsNavbarGlassDescription.
  ///
  /// In en, this message translates to:
  /// **'Darkens the whole glass background for clearer icons.'**
  String get settingsNavbarGlassDescription;

  /// No description provided for @settingsGlassTint.
  ///
  /// In en, this message translates to:
  /// **'Glass tint'**
  String get settingsGlassTint;

  /// No description provided for @settingsTabBarDescription.
  ///
  /// In en, this message translates to:
  /// **'Adjust the tab bar and mode button together.'**
  String get settingsTabBarDescription;

  /// No description provided for @settingsUnpinAll.
  ///
  /// In en, this message translates to:
  /// **'Unpin all'**
  String get settingsUnpinAll;

  /// No description provided for @settingsSourceCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Source Catalogue'**
  String get settingsSourceCatalogue;

  /// No description provided for @settingsShowSourceListsInHome.
  ///
  /// In en, this message translates to:
  /// **'Show installed source lists in Home'**
  String get settingsShowSourceListsInHome;

  /// No description provided for @sourcesInstallDefaultRepos.
  ///
  /// In en, this message translates to:
  /// **'Install default repos'**
  String get sourcesInstallDefaultRepos;

  /// No description provided for @sourcesMangayomiUpdatesAvailable.
  ///
  /// In en, this message translates to:
  /// **'Mangayomi extension updates available'**
  String get sourcesMangayomiUpdatesAvailable;

  /// No description provided for @sourcesPasteIndexLink.
  ///
  /// In en, this message translates to:
  /// **'Paste the matching index link. Each category is saved separately.'**
  String get sourcesPasteIndexLink;

  /// No description provided for @sourcesUninstallSourceTitle.
  ///
  /// In en, this message translates to:
  /// **'Uninstall source?'**
  String get sourcesUninstallSourceTitle;

  /// No description provided for @sourcesCouldNotLoadRepository.
  ///
  /// In en, this message translates to:
  /// **'Could not load repository'**
  String get sourcesCouldNotLoadRepository;

  /// No description provided for @sourcesRemoveAddonTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove addon?'**
  String get sourcesRemoveAddonTitle;

  /// No description provided for @sourcesAddonNoSettingsPage.
  ///
  /// In en, this message translates to:
  /// **'This addon has no settings page'**
  String get sourcesAddonNoSettingsPage;

  /// No description provided for @sourcesCouldNotOpenSettingsPage.
  ///
  /// In en, this message translates to:
  /// **'Could not open the settings page'**
  String get sourcesCouldNotOpenSettingsPage;

  /// No description provided for @sourcesAddonSyncPending.
  ///
  /// In en, this message translates to:
  /// **'Addon sync pending'**
  String get sourcesAddonSyncPending;

  /// No description provided for @sourcesRetrySync.
  ///
  /// In en, this message translates to:
  /// **'Retry sync'**
  String get sourcesRetrySync;

  /// No description provided for @sourcesNoAddonsYet.
  ///
  /// In en, this message translates to:
  /// **'No addons yet. Add an addon to get started.'**
  String get sourcesNoAddonsYet;

  /// No description provided for @sourcesHomeRows.
  ///
  /// In en, this message translates to:
  /// **'Home rows'**
  String get sourcesHomeRows;

  /// No description provided for @sourcesHideRowsKeepMetadata.
  ///
  /// In en, this message translates to:
  /// **'Hide rows while keeping metadata available'**
  String get sourcesHideRowsKeepMetadata;

  /// No description provided for @sourcesAddAccount.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get sourcesAddAccount;

  /// No description provided for @sourcesAddXtreamAccount.
  ///
  /// In en, this message translates to:
  /// **'Add Xtream account'**
  String get sourcesAddXtreamAccount;

  /// No description provided for @collectionsNewCollection.
  ///
  /// In en, this message translates to:
  /// **'New collection'**
  String get collectionsNewCollection;

  /// No description provided for @collectionsAddFolder.
  ///
  /// In en, this message translates to:
  /// **'Add folder'**
  String get collectionsAddFolder;

  /// No description provided for @collectionsAddLiveFolder.
  ///
  /// In en, this message translates to:
  /// **'Add live folder'**
  String get collectionsAddLiveFolder;

  /// No description provided for @collectionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No collections yet.'**
  String get collectionsEmpty;

  /// No description provided for @collectionsNoFolders.
  ///
  /// In en, this message translates to:
  /// **'No folders yet. Add one to start filling it.'**
  String get collectionsNoFolders;

  /// No description provided for @liveNoGuideData.
  ///
  /// In en, this message translates to:
  /// **'No guide data'**
  String get liveNoGuideData;

  /// No description provided for @liveRecordingsAndReminders.
  ///
  /// In en, this message translates to:
  /// **'Recordings & reminders'**
  String get liveRecordingsAndReminders;

  /// No description provided for @liveRecordings.
  ///
  /// In en, this message translates to:
  /// **'Recordings'**
  String get liveRecordings;

  /// No description provided for @liveReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get liveReminders;

  /// No description provided for @liveNoStreamResolved.
  ///
  /// In en, this message translates to:
  /// **'No stream resolved yet — open the channel to record it'**
  String get liveNoStreamResolved;

  /// No description provided for @liveParentalPin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get liveParentalPin;

  /// No description provided for @liveParentalConfirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get liveParentalConfirm;

  /// No description provided for @liveParentalShowUpTo.
  ///
  /// In en, this message translates to:
  /// **'Show up to'**
  String get liveParentalShowUpTo;

  /// No description provided for @liveParentalEverything.
  ///
  /// In en, this message translates to:
  /// **'Everything — no rating filtering'**
  String get liveParentalEverything;

  /// No description provided for @dubVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get dubVoice;

  /// No description provided for @dubNarrateIn.
  ///
  /// In en, this message translates to:
  /// **'Narrate in'**
  String get dubNarrateIn;

  /// No description provided for @dubNarrateSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Narrate subtitles'**
  String get dubNarrateSubtitles;

  /// No description provided for @dubSkipSoundEffects.
  ///
  /// In en, this message translates to:
  /// **'Skip sound effects'**
  String get dubSkipSoundEffects;

  /// No description provided for @dubDoNotNarrateCues.
  ///
  /// In en, this message translates to:
  /// **'Do not narrate lines like [CROWD CHEERING].'**
  String get dubDoNotNarrateCues;

  /// No description provided for @gifChooseGif.
  ///
  /// In en, this message translates to:
  /// **'Choose a GIF'**
  String get gifChooseGif;

  /// No description provided for @gifCouldNotLoad.
  ///
  /// In en, this message translates to:
  /// **'Could not load GIFs. Check your connection.'**
  String get gifCouldNotLoad;

  /// No description provided for @gifSearchUnavailable.
  ///
  /// In en, this message translates to:
  /// **'GIF search is unavailable right now.'**
  String get gifSearchUnavailable;

  /// No description provided for @gifSignInToSearch.
  ///
  /// In en, this message translates to:
  /// **'Sign in to search for GIFs.'**
  String get gifSignInToSearch;

  /// No description provided for @gifPoweredByKlipy.
  ///
  /// In en, this message translates to:
  /// **'Powered by KLIPY'**
  String get gifPoweredByKlipy;

  /// No description provided for @stremioBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse'**
  String get stremioBrowse;

  /// No description provided for @stremioBrowseCatalogues.
  ///
  /// In en, this message translates to:
  /// **'Browse catalogues'**
  String get stremioBrowseCatalogues;

  /// No description provided for @stremioChooseCatalogueHint.
  ///
  /// In en, this message translates to:
  /// **'Choose an addon catalogue to browse. Search filters are separate.'**
  String get stremioChooseCatalogueHint;

  /// No description provided for @stremioNoBrowseableCatalogues.
  ///
  /// In en, this message translates to:
  /// **'No browseable addon catalogues are available.'**
  String get stremioNoBrowseableCatalogues;

  /// No description provided for @stremioSearchResultFilters.
  ///
  /// In en, this message translates to:
  /// **'Search result filters'**
  String get stremioSearchResultFilters;

  /// No description provided for @paywallCheckout.
  ///
  /// In en, this message translates to:
  /// **'Checkout'**
  String get paywallCheckout;

  /// No description provided for @paywallCheckoutUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Checkout is unavailable right now.'**
  String get paywallCheckoutUnavailable;

  /// No description provided for @paywallPayWithKorapay.
  ///
  /// In en, this message translates to:
  /// **'Pay with KoraPay · card, transfer, USSD'**
  String get paywallPayWithKorapay;

  /// No description provided for @paywallSecuredInApp.
  ///
  /// In en, this message translates to:
  /// **'Secured in-app · no redirect'**
  String get paywallSecuredInApp;

  /// No description provided for @communityJoinTitle.
  ///
  /// In en, this message translates to:
  /// **'Join the Zangetsu community'**
  String get communityJoinTitle;

  /// No description provided for @communityJoinBody.
  ///
  /// In en, this message translates to:
  /// **'Updates, requests, and help — come say hi.'**
  String get communityJoinBody;

  /// No description provided for @communityMaybeLater.
  ///
  /// In en, this message translates to:
  /// **'Maybe later'**
  String get communityMaybeLater;

  /// No description provided for @pairTypeCodeOnOtherDevice.
  ///
  /// In en, this message translates to:
  /// **'Type this code on the other device.'**
  String get pairTypeCodeOnOtherDevice;

  /// No description provided for @pairLookingForDevice.
  ///
  /// In en, this message translates to:
  /// **'Looking for a device that is sending…'**
  String get pairLookingForDevice;

  /// No description provided for @pairRestoreFromThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Restore from this device'**
  String get pairRestoreFromThisDevice;

  /// No description provided for @profileOptionalImage.
  ///
  /// In en, this message translates to:
  /// **'Optional image for your profile'**
  String get profileOptionalImage;

  /// No description provided for @profileAvatarLabel.
  ///
  /// In en, this message translates to:
  /// **'Profile avatar'**
  String get profileAvatarLabel;

  /// No description provided for @commonCloudflareProtected.
  ///
  /// In en, this message translates to:
  /// **'This source is protected by Cloudflare'**
  String get commonCloudflareProtected;

  /// No description provided for @commonBackupSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the backup. Your current data is unchanged.'**
  String get commonBackupSaveFailed;

  /// No description provided for @adminTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminTitle;

  /// No description provided for @adminChangeExpiry.
  ///
  /// In en, this message translates to:
  /// **'Change expiry'**
  String get adminChangeExpiry;

  /// No description provided for @statusActive.
  ///
  /// In en, this message translates to:
  /// **'ACTIVE'**
  String get statusActive;

  /// No description provided for @statusFinished.
  ///
  /// In en, this message translates to:
  /// **'FINISHED'**
  String get statusFinished;

  /// No description provided for @statusKids.
  ///
  /// In en, this message translates to:
  /// **'KIDS'**
  String get statusKids;

  /// No description provided for @commonInclude.
  ///
  /// In en, this message translates to:
  /// **'Include'**
  String get commonInclude;

  /// No description provided for @commonExclude.
  ///
  /// In en, this message translates to:
  /// **'Exclude'**
  String get commonExclude;

  /// No description provided for @commonAscending.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get commonAscending;

  /// No description provided for @commonViewDetails.
  ///
  /// In en, this message translates to:
  /// **'View Details'**
  String get commonViewDetails;

  /// No description provided for @sourceSwitcherAutoResolve.
  ///
  /// In en, this message translates to:
  /// **'Auto Resolve'**
  String get sourceSwitcherAutoResolve;

  /// No description provided for @sourceSwitcherTryAll.
  ///
  /// In en, this message translates to:
  /// **'Try every installed source until one matches'**
  String get sourceSwitcherTryAll;

  /// No description provided for @sourceSwitcherHoldSelectToPin.
  ///
  /// In en, this message translates to:
  /// **'Hold Select to pin a source to the top'**
  String get sourceSwitcherHoldSelectToPin;

  /// No description provided for @sourceSwitcherAppleTvUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not load that source on Apple TV'**
  String get sourceSwitcherAppleTvUnavailable;

  /// No description provided for @mangaUpNext.
  ///
  /// In en, this message translates to:
  /// **'UP NEXT'**
  String get mangaUpNext;

  /// No description provided for @mangaChapterCloudflare.
  ///
  /// In en, this message translates to:
  /// **'This Mangayomi chapter is protected by Cloudflare.'**
  String get mangaChapterCloudflare;

  /// No description provided for @mangayomiFilterUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This filter type is not supported yet'**
  String get mangayomiFilterUnsupported;

  /// No description provided for @stremioNoLinks.
  ///
  /// In en, this message translates to:
  /// **'No links'**
  String get stremioNoLinks;

  /// No description provided for @stremioNoPlayableLinks.
  ///
  /// In en, this message translates to:
  /// **'No playable links found'**
  String get stremioNoPlayableLinks;

  /// No description provided for @profilesAddProfile.
  ///
  /// In en, this message translates to:
  /// **'Add profile'**
  String get profilesAddProfile;

  /// No description provided for @profilesChooseWhoIsWatching.
  ///
  /// In en, this message translates to:
  /// **'Choose who is watching. Each profile keeps its own list and progress.'**
  String get profilesChooseWhoIsWatching;

  /// No description provided for @profileLockRecoveryCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Use the private recovery code saved when this profile’s PIN was set.'**
  String get profileLockRecoveryCodeHint;

  /// No description provided for @profileLockOtherDevicesUnaffected.
  ///
  /// In en, this message translates to:
  /// **'Your PIN still works. Other devices keep their own setting.'**
  String get profileLockOtherDevicesUnaffected;

  /// No description provided for @homeTvSourcePrefix.
  ///
  /// In en, this message translates to:
  /// **'Source ·'**
  String get homeTvSourcePrefix;

  /// No description provided for @trackerChooseList.
  ///
  /// In en, this message translates to:
  /// **'Choose list'**
  String get trackerChooseList;

  /// No description provided for @authGifTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This GIF is too large to optimize safely. Try a smaller file.'**
  String get authGifTooLarge;

  /// No description provided for @authGifUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not read that GIF file.'**
  String get authGifUnreadable;

  /// No description provided for @profileMoreComingSoon.
  ///
  /// In en, this message translates to:
  /// **'More features are on their way with Zoro… he just got lost again.'**
  String get profileMoreComingSoon;

  /// No description provided for @stremioAddonsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stremio Addons'**
  String get stremioAddonsTitle;

  /// No description provided for @settingsGroupLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsGroupLanguage;

  /// No description provided for @settingsGroupLayout.
  ///
  /// In en, this message translates to:
  /// **'Layout'**
  String get settingsGroupLayout;

  /// No description provided for @settingsGroupLook.
  ///
  /// In en, this message translates to:
  /// **'Look'**
  String get settingsGroupLook;

  /// No description provided for @settingsSearchStyleSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Classic or New for search'**
  String get settingsSearchStyleSubtitle;

  /// No description provided for @settingsThemeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Accent colour, dark mode and font'**
  String get settingsThemeSubtitle;

  /// No description provided for @settingsBrandingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How the app looks before you open it'**
  String get settingsBrandingSubtitle;

  /// No description provided for @settingsPosterCardsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shape and labels for title cards'**
  String get settingsPosterCardsSubtitle;

  /// No description provided for @settingsHomeRowsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Which rows show on Home, and their order'**
  String get settingsHomeRowsSubtitle;

  /// No description provided for @settingsSearchLayoutSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How results from different sources line up'**
  String get settingsSearchLayoutSubtitle;

  /// No description provided for @settingsBatchDownloadSubtitle.
  ///
  /// In en, this message translates to:
  /// **'How the sheet looks when you grab a batch of episodes'**
  String get settingsBatchDownloadSubtitle;

  /// No description provided for @settingsCollectionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your own rows on Home'**
  String get settingsCollectionsSubtitle;

  /// No description provided for @settingsProfilesAccount.
  ///
  /// In en, this message translates to:
  /// **'Profiles & account'**
  String get settingsProfilesAccount;

  /// No description provided for @settingsSubscriptionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Manage your plan, apply a promo code'**
  String get settingsSubscriptionSubtitle;

  /// No description provided for @settingsAdminSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Devices, promo codes and subscriptions'**
  String get settingsAdminSubtitle;

  /// No description provided for @settingsDebridSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Real-Debrid & TorBox for torrents'**
  String get settingsDebridSubtitle;

  /// No description provided for @appearanceAdaptiveColour.
  ///
  /// In en, this message translates to:
  /// **'Adaptive colour'**
  String get appearanceAdaptiveColour;

  /// No description provided for @appearanceTintSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tints the background of Home and Detail from the poster colour'**
  String get appearanceTintSubtitle;

  /// No description provided for @appearanceTitleArtwork.
  ///
  /// In en, this message translates to:
  /// **'Title artwork'**
  String get appearanceTitleArtwork;

  /// No description provided for @appearanceTitleArtworkSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Show the official title logo instead of plain text on Detail'**
  String get appearanceTitleArtworkSubtitle;

  /// No description provided for @appearanceEpisodeOrderSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Every detail screen opens newest-first; the list button still flips it for that visit'**
  String get appearanceEpisodeOrderSubtitle;

  /// No description provided for @appearanceEverythingDrawn.
  ///
  /// In en, this message translates to:
  /// **'Everything in the app is drawn in this'**
  String get appearanceEverythingDrawn;

  /// No description provided for @navBlurBackground.
  ///
  /// In en, this message translates to:
  /// **'Blur background'**
  String get navBlurBackground;

  /// No description provided for @navBlurSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Softens artwork behind the liquid navbar'**
  String get navBlurSubtitle;

  /// No description provided for @navChangeContentMode.
  ///
  /// In en, this message translates to:
  /// **'Change content mode'**
  String get navChangeContentMode;

  /// No description provided for @searchStyle.
  ///
  /// In en, this message translates to:
  /// **'Search style'**
  String get searchStyle;

  /// No description provided for @settingsSubscription.
  ///
  /// In en, this message translates to:
  /// **'Subscription'**
  String get settingsSubscription;

  /// No description provided for @adminConsole.
  ///
  /// In en, this message translates to:
  /// **'Admin console'**
  String get adminConsole;

  /// No description provided for @sourcePriority.
  ///
  /// In en, this message translates to:
  /// **'Source Priority'**
  String get sourcePriority;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Theme & colour'**
  String get settingsTheme;

  /// No description provided for @settingsBranding.
  ///
  /// In en, this message translates to:
  /// **'Icon, splash & banner'**
  String get settingsBranding;

  /// No description provided for @settingsPosterCards.
  ///
  /// In en, this message translates to:
  /// **'Poster cards'**
  String get settingsPosterCards;

  /// No description provided for @collections.
  ///
  /// In en, this message translates to:
  /// **'Collections'**
  String get collections;

  /// No description provided for @settingsDebrid.
  ///
  /// In en, this message translates to:
  /// **'Debrid'**
  String get settingsDebrid;

  /// No description provided for @settingsSourcePrioritySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Order Auto Resolve tries sources in'**
  String get settingsSourcePrioritySubtitle;

  /// No description provided for @appearanceReverseEpisodeOrder.
  ///
  /// In en, this message translates to:
  /// **'Reverse episode list always on'**
  String get appearanceReverseEpisodeOrder;

  /// No description provided for @voiceLangEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get voiceLangEnglish;

  /// No description provided for @voiceLangSpanish.
  ///
  /// In en, this message translates to:
  /// **'Spanish'**
  String get voiceLangSpanish;

  /// No description provided for @voiceLangFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get voiceLangFrench;

  /// No description provided for @voiceLangGerman.
  ///
  /// In en, this message translates to:
  /// **'German'**
  String get voiceLangGerman;

  /// No description provided for @voiceLangItalian.
  ///
  /// In en, this message translates to:
  /// **'Italian'**
  String get voiceLangItalian;

  /// No description provided for @voiceLangPortuguese.
  ///
  /// In en, this message translates to:
  /// **'Portuguese'**
  String get voiceLangPortuguese;

  /// No description provided for @voiceLangRussian.
  ///
  /// In en, this message translates to:
  /// **'Russian'**
  String get voiceLangRussian;

  /// No description provided for @voiceLangTurkish.
  ///
  /// In en, this message translates to:
  /// **'Turkish'**
  String get voiceLangTurkish;

  /// No description provided for @voiceLangIndonesian.
  ///
  /// In en, this message translates to:
  /// **'Indonesian'**
  String get voiceLangIndonesian;

  /// No description provided for @voiceLangHindi.
  ///
  /// In en, this message translates to:
  /// **'Hindi'**
  String get voiceLangHindi;

  /// No description provided for @voiceLangArabic.
  ///
  /// In en, this message translates to:
  /// **'Arabic'**
  String get voiceLangArabic;

  /// No description provided for @voiceLangJapanese.
  ///
  /// In en, this message translates to:
  /// **'Japanese'**
  String get voiceLangJapanese;

  /// No description provided for @voiceLangKorean.
  ///
  /// In en, this message translates to:
  /// **'Korean'**
  String get voiceLangKorean;

  /// No description provided for @voiceLangChineseMandarin.
  ///
  /// In en, this message translates to:
  /// **'Chinese (Mandarin)'**
  String get voiceLangChineseMandarin;

  /// No description provided for @adminCreatePasscode.
  ///
  /// In en, this message translates to:
  /// **'Create admin passcode'**
  String get adminCreatePasscode;

  /// No description provided for @adminEnterPasscode.
  ///
  /// In en, this message translates to:
  /// **'Enter admin passcode'**
  String get adminEnterPasscode;

  /// No description provided for @adminPasscode.
  ///
  /// In en, this message translates to:
  /// **'Passcode'**
  String get adminPasscode;

  /// No description provided for @adminDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get adminDevices;

  /// No description provided for @adminActiveNow.
  ///
  /// In en, this message translates to:
  /// **'Active now'**
  String get adminActiveNow;

  /// No description provided for @adminActiveSubs.
  ///
  /// In en, this message translates to:
  /// **'Active subs'**
  String get adminActiveSubs;

  /// No description provided for @adminMrr.
  ///
  /// In en, this message translates to:
  /// **'MRR'**
  String get adminMrr;

  /// No description provided for @freeAccess.
  ///
  /// In en, this message translates to:
  /// **'Free access'**
  String get freeAccess;

  /// No description provided for @readerCustomColorFilter.
  ///
  /// In en, this message translates to:
  /// **'Custom color filter'**
  String get readerCustomColorFilter;

  /// No description provided for @readerBlendMode.
  ///
  /// In en, this message translates to:
  /// **'Color filter blend mode'**
  String get readerBlendMode;

  /// No description provided for @readerBlendMultiply.
  ///
  /// In en, this message translates to:
  /// **'Multiply'**
  String get readerBlendMultiply;

  /// No description provided for @readerBlendScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get readerBlendScreen;

  /// No description provided for @readerBlendOverlay.
  ///
  /// In en, this message translates to:
  /// **'Overlay'**
  String get readerBlendOverlay;

  /// No description provided for @readerBlendDodge.
  ///
  /// In en, this message translates to:
  /// **'Dodge'**
  String get readerBlendDodge;

  /// No description provided for @readerBlendLighten.
  ///
  /// In en, this message translates to:
  /// **'Lighten'**
  String get readerBlendLighten;

  /// No description provided for @stremioPasteAddonUrl.
  ///
  /// In en, this message translates to:
  /// **'Paste the URL from the addon settings page'**
  String get stremioPasteAddonUrl;

  /// No description provided for @stremioAddonUrl.
  ///
  /// In en, this message translates to:
  /// **'Addon URL'**
  String get stremioAddonUrl;

  /// No description provided for @moveUp.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get moveUp;

  /// No description provided for @moveDown.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get moveDown;

  /// No description provided for @stremioConfigureAddon.
  ///
  /// In en, this message translates to:
  /// **'Configure addon'**
  String get stremioConfigureAddon;

  /// No description provided for @stremioUpdateUrl.
  ///
  /// In en, this message translates to:
  /// **'Update URL'**
  String get stremioUpdateUrl;

  /// No description provided for @pairSendTitle.
  ///
  /// In en, this message translates to:
  /// **'Send from this device'**
  String get pairSendTitle;

  /// No description provided for @pairSendSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Shows a code the other device types in'**
  String get pairSendSubtitle;

  /// No description provided for @pairReceiveTitle.
  ///
  /// In en, this message translates to:
  /// **'Receive on this device'**
  String get pairReceiveTitle;

  /// No description provided for @pairReceiveSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Finds senders on your Wi-Fi'**
  String get pairReceiveSubtitle;

  /// No description provided for @pairCodeExample.
  ///
  /// In en, this message translates to:
  /// **'123456'**
  String get pairCodeExample;

  /// No description provided for @collectionsRename.
  ///
  /// In en, this message translates to:
  /// **'Rename collection'**
  String get collectionsRename;

  /// No description provided for @collectionsNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get collectionsNewFolder;

  /// No description provided for @collectionsNewLiveFolder.
  ///
  /// In en, this message translates to:
  /// **'New live folder'**
  String get collectionsNewLiveFolder;

  /// No description provided for @collectionsSearchText.
  ///
  /// In en, this message translates to:
  /// **'Search text'**
  String get collectionsSearchText;

  /// No description provided for @collectionsDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String collectionsDeleteTitle(String name);

  /// No description provided for @liveParentalConfirmOldPin.
  ///
  /// In en, this message translates to:
  /// **'Confirm the old PIN'**
  String get liveParentalConfirmOldPin;

  /// No description provided for @liveParentalCurrentPin.
  ///
  /// In en, this message translates to:
  /// **'Current PIN'**
  String get liveParentalCurrentPin;

  /// No description provided for @liveParentalRemovePin.
  ///
  /// In en, this message translates to:
  /// **'Remove PIN'**
  String get liveParentalRemovePin;

  /// No description provided for @liveParentalRemovePinBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the current PIN to remove the lock'**
  String get liveParentalRemovePinBody;

  /// No description provided for @liveParentalUnlockBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN to reveal restricted channels'**
  String get liveParentalUnlockBody;

  /// No description provided for @paywallPromoHint.
  ///
  /// In en, this message translates to:
  /// **'Have a promo code?'**
  String get paywallPromoHint;

  /// No description provided for @paywallPlan.
  ///
  /// In en, this message translates to:
  /// **'Plan'**
  String get paywallPlan;

  /// No description provided for @paywallPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get paywallPrice;

  /// No description provided for @paywallTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get paywallTotal;

  /// No description provided for @paywallYouSave.
  ///
  /// In en, this message translates to:
  /// **'You save'**
  String get paywallYouSave;

  /// No description provided for @tvErrorCouldNotLoadEpisode.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this episode'**
  String get tvErrorCouldNotLoadEpisode;

  /// No description provided for @tvErrorCouldNotCheckSources.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t check every source'**
  String get tvErrorCouldNotCheckSources;

  /// No description provided for @tvErrorGenericBody.
  ///
  /// In en, this message translates to:
  /// **'There was an issue loading this content. If this continues, try changing sources.'**
  String get tvErrorGenericBody;

  /// No description provided for @tvErrorCouldNotPlaySource.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t play this source'**
  String get tvErrorCouldNotPlaySource;

  /// No description provided for @tvErrorPlaySourceBody.
  ///
  /// In en, this message translates to:
  /// **'{showTitle} failed to play. The stream was found but the player couldn\'t decode it{code}. Try another source, or pick one manually.'**
  String tvErrorPlaySourceBody(String showTitle, String code);

  /// No description provided for @tvErrorTryNextSource.
  ///
  /// In en, this message translates to:
  /// **'Try Next Source'**
  String get tvErrorTryNextSource;

  /// No description provided for @episodeWhereToWatch.
  ///
  /// In en, this message translates to:
  /// **'Where to watch'**
  String get episodeWhereToWatch;

  /// No description provided for @episodeWhereToWatchSubtitle.
  ///
  /// In en, this message translates to:
  /// **'See which of your sources has this episode'**
  String get episodeWhereToWatchSubtitle;

  /// No description provided for @episodeReadOnSourceSite.
  ///
  /// In en, this message translates to:
  /// **'Read it on the source\'s own site'**
  String get episodeReadOnSourceSite;

  /// No description provided for @sourcesNoneAvailable.
  ///
  /// In en, this message translates to:
  /// **'No sources available'**
  String get sourcesNoneAvailable;

  /// No description provided for @sourcesCouldNotLoadCatalogue.
  ///
  /// In en, this message translates to:
  /// **'Could not load this catalogue'**
  String get sourcesCouldNotLoadCatalogue;

  /// No description provided for @sourcesNoTitlesToShow.
  ///
  /// In en, this message translates to:
  /// **'No titles to show'**
  String get sourcesNoTitlesToShow;

  /// No description provided for @liveRefreshGuide.
  ///
  /// In en, this message translates to:
  /// **'Refresh guide'**
  String get liveRefreshGuide;

  /// No description provided for @liveSetReminder.
  ///
  /// In en, this message translates to:
  /// **'Set reminder'**
  String get liveSetReminder;

  /// No description provided for @liveRecord.
  ///
  /// In en, this message translates to:
  /// **'Record'**
  String get liveRecord;

  /// No description provided for @profileRemoveLock.
  ///
  /// In en, this message translates to:
  /// **'Remove profile lock'**
  String get profileRemoveLock;

  /// No description provided for @profileEnableFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Enable fingerprint'**
  String get profileEnableFingerprint;

  /// No description provided for @profileRecoverPin.
  ///
  /// In en, this message translates to:
  /// **'Recover profile PIN'**
  String get profileRecoverPin;

  /// No description provided for @profileRemoveAvatar.
  ///
  /// In en, this message translates to:
  /// **'Remove avatar'**
  String get profileRemoveAvatar;

  /// No description provided for @profileBio.
  ///
  /// In en, this message translates to:
  /// **'Bio'**
  String get profileBio;

  /// No description provided for @profileHideAdultTitles.
  ///
  /// In en, this message translates to:
  /// **'Hide adult-rated catalogue titles'**
  String get profileHideAdultTitles;

  /// No description provided for @profileEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit profile'**
  String get profileEditProfile;

  /// No description provided for @profileMenu.
  ///
  /// In en, this message translates to:
  /// **'Profile menu'**
  String get profileMenu;

  /// No description provided for @debridTokenSaved.
  ///
  /// In en, this message translates to:
  /// **'API token saved on this device'**
  String get debridTokenSaved;

  /// No description provided for @debridApiToken.
  ///
  /// In en, this message translates to:
  /// **'API token'**
  String get debridApiToken;

  /// No description provided for @debridGetApiToken.
  ///
  /// In en, this message translates to:
  /// **'Get an API token'**
  String get debridGetApiToken;

  /// No description provided for @checkOtherSources.
  ///
  /// In en, this message translates to:
  /// **'Check other sources'**
  String get checkOtherSources;

  /// No description provided for @goBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get goBack;

  /// No description provided for @backupPairSyncTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair & sync over Wi-Fi'**
  String get backupPairSyncTitle;

  /// No description provided for @backupPairSyncSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Move a backup between two devices, no cloud'**
  String get backupPairSyncSubtitle;

  /// No description provided for @liveXtreamAccounts.
  ///
  /// In en, this message translates to:
  /// **'Xtream accounts'**
  String get liveXtreamAccounts;

  /// No description provided for @tvGuide.
  ///
  /// In en, this message translates to:
  /// **'TV guide'**
  String get tvGuide;

  /// No description provided for @repositoryActions.
  ///
  /// In en, this message translates to:
  /// **'Repository actions'**
  String get repositoryActions;

  /// No description provided for @sourceHealthDeepTest.
  ///
  /// In en, this message translates to:
  /// **'Deep test (opens a title from each source)'**
  String get sourceHealthDeepTest;

  /// No description provided for @gifSearchKlipy.
  ///
  /// In en, this message translates to:
  /// **'Search KLIPY'**
  String get gifSearchKlipy;

  /// No description provided for @profilesAskOnLaunch.
  ///
  /// In en, this message translates to:
  /// **'Ask who is watching on launch'**
  String get profilesAskOnLaunch;

  /// No description provided for @dubAsWritten.
  ///
  /// In en, this message translates to:
  /// **'As written'**
  String get dubAsWritten;

  /// No description provided for @dubReadAloudSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read the subtitle line aloud'**
  String get dubReadAloudSubtitle;

  /// No description provided for @playerProvider.
  ///
  /// In en, this message translates to:
  /// **'Provider'**
  String get playerProvider;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @voiceScanAction.
  ///
  /// In en, this message translates to:
  /// **'Scan voices'**
  String get voiceScanAction;

  /// No description provided for @voiceScanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Find who is talking so each character can use its own voice.'**
  String get voiceScanSubtitle;

  /// No description provided for @voiceCharactersTitle.
  ///
  /// In en, this message translates to:
  /// **'Character voices'**
  String get voiceCharactersTitle;

  /// No description provided for @voiceCharactersSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Each detected character can use a different installed voice. Neural voices follow the spoken language instead.'**
  String get voiceCharactersSubtitle;

  /// voiceCharacterLabel
  ///
  /// In en, this message translates to:
  /// **'Character {n}'**
  String voiceCharacterLabel(int n);

  /// No description provided for @telegramSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Browse public Telegram channels. No login needed.'**
  String get telegramSubtitle;

  /// No description provided for @telegramChannelHint.
  ///
  /// In en, this message translates to:
  /// **'@channel or t.me/channel'**
  String get telegramChannelHint;

  /// No description provided for @telegramAddChannel.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get telegramAddChannel;

  /// No description provided for @telegramNoStreams.
  ///
  /// In en, this message translates to:
  /// **'No videos on this page'**
  String get telegramNoStreams;

  /// No description provided for @telegramInvalidChannel.
  ///
  /// In en, this message translates to:
  /// **'That is not a Telegram channel'**
  String get telegramInvalidChannel;

  /// No description provided for @telegramFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this channel'**
  String get telegramFailed;

  /// No description provided for @telegramPrivateHint.
  ///
  /// In en, this message translates to:
  /// **'Private channels need the native Telegram build.'**
  String get telegramPrivateHint;

  /// No description provided for @telegramVideoFallback.
  ///
  /// In en, this message translates to:
  /// **'Telegram video'**
  String get telegramVideoFallback;

  /// No description provided for @websites.
  ///
  /// In en, this message translates to:
  /// **'Websites'**
  String get websites;

  /// No description provided for @websitesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Saved sites open in the in-app browser'**
  String get websitesSubtitle;

  /// No description provided for @websitesAdd.
  ///
  /// In en, this message translates to:
  /// **'Add website'**
  String get websitesAdd;

  /// No description provided for @websitesNameHint.
  ///
  /// In en, this message translates to:
  /// **'Name (optional)'**
  String get websitesNameHint;

  /// No description provided for @websitesUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://example.com'**
  String get websitesUrlHint;

  /// No description provided for @websitesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No websites saved yet'**
  String get websitesEmpty;

  /// No description provided for @websitesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Add a site to open it here, without leaving the app.'**
  String get websitesEmptyBody;

  /// No description provided for @websitesInvalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid URL'**
  String get websitesInvalidUrl;

  /// No description provided for @websitesRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove website?'**
  String get websitesRemoveTitle;

  /// Confirmation body; {name} is the saved site's name.
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from your saved sites?'**
  String websitesRemoveBody(String name);

  /// No description provided for @websitesOpenExternal.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get websitesOpenExternal;

  /// No description provided for @websitesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'This page could not be loaded'**
  String get websitesLoadFailed;

  /// No description provided for @livePlaylists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get livePlaylists;

  /// No description provided for @addPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Add playlist'**
  String get addPlaylist;

  /// No description provided for @playlistName.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get playlistName;

  /// No description provided for @playlistUrl.
  ///
  /// In en, this message translates to:
  /// **'M3U / JSON URL'**
  String get playlistUrl;

  /// No description provided for @playlistPaste.
  ///
  /// In en, this message translates to:
  /// **'Or paste the playlist text'**
  String get playlistPaste;

  /// No description provided for @playlistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No playlists yet.\nAdd an M3U or JSON playlist to see its channels here.'**
  String get playlistEmpty;

  /// No description provided for @playlistRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove playlist?'**
  String get playlistRemoveTitle;

  /// No description provided for @playlistRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'The channels will disappear from Live TV.'**
  String get playlistRemoveBody;

  /// No description provided for @playlistAdded.
  ///
  /// In en, this message translates to:
  /// **'Playlist added'**
  String get playlistAdded;

  /// No description provided for @playlistFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the playlist'**
  String get playlistFailed;

  /// Number of channels imported from a playlist.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String playlistChannels(int count);

  /// No description provided for @playlistSourceUrl.
  ///
  /// In en, this message translates to:
  /// **'URL'**
  String get playlistSourceUrl;

  /// No description provided for @playlistSourcePaste.
  ///
  /// In en, this message translates to:
  /// **'Pasted text'**
  String get playlistSourcePaste;

  /// No description provided for @playlistRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get playlistRemove;

  /// Number of saved playlists.
  ///
  /// In en, this message translates to:
  /// **'{count} playlists'**
  String playlistCount(int count);

  /// No description provided for @webProtections.
  ///
  /// In en, this message translates to:
  /// **'Web protections'**
  String get webProtections;

  /// No description provided for @blockAds.
  ///
  /// In en, this message translates to:
  /// **'Block ads'**
  String get blockAds;

  /// No description provided for @blockAdsBody.
  ///
  /// In en, this message translates to:
  /// **'Hide known ad and tracker hosts in the in-app browser.'**
  String get blockAdsBody;

  /// No description provided for @updateAdList.
  ///
  /// In en, this message translates to:
  /// **'Update list'**
  String get updateAdList;

  /// Number of ad-block hosts loaded.
  ///
  /// In en, this message translates to:
  /// **'{count} hosts loaded'**
  String adListUpdated(int count);

  /// No description provided for @adListFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update the ad list'**
  String get adListFailed;

  /// No description provided for @blockPromos.
  ///
  /// In en, this message translates to:
  /// **'Block promo redirects'**
  String get blockPromos;

  /// No description provided for @blockPromosBody.
  ///
  /// In en, this message translates to:
  /// **'Stop tip-jar and membership links from opening.'**
  String get blockPromosBody;

  /// No description provided for @allowedHosts.
  ///
  /// In en, this message translates to:
  /// **'Allowed hosts'**
  String get allowedHosts;

  /// No description provided for @allowedHostsBody.
  ///
  /// In en, this message translates to:
  /// **'One host or word per line. Matching links bypass the ad blocker.'**
  String get allowedHostsBody;

  /// No description provided for @userscripts.
  ///
  /// In en, this message translates to:
  /// **'Userscripts'**
  String get userscripts;

  /// No description provided for @userscriptsBody.
  ///
  /// In en, this message translates to:
  /// **'Run your own scripts on saved websites.'**
  String get userscriptsBody;

  /// No description provided for @userscriptsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No userscripts yet.\nAdd one to change how a saved site behaves.'**
  String get userscriptsEmpty;

  /// No description provided for @addUserscript.
  ///
  /// In en, this message translates to:
  /// **'Add userscript'**
  String get addUserscript;

  /// No description provided for @userscriptName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get userscriptName;

  /// No description provided for @userscriptMatches.
  ///
  /// In en, this message translates to:
  /// **'Matches, one per line'**
  String get userscriptMatches;

  /// No description provided for @userscriptCode.
  ///
  /// In en, this message translates to:
  /// **'Userscript code'**
  String get userscriptCode;

  /// No description provided for @userscriptAdded.
  ///
  /// In en, this message translates to:
  /// **'Userscript added'**
  String get userscriptAdded;

  /// No description provided for @userscriptInvalid.
  ///
  /// In en, this message translates to:
  /// **'Paste a userscript with an @name or @match header'**
  String get userscriptInvalid;

  /// No description provided for @slowConnection.
  ///
  /// In en, this message translates to:
  /// **'Slow connection mode'**
  String get slowConnection;

  /// No description provided for @slowConnectionBody.
  ///
  /// In en, this message translates to:
  /// **'Double network timeouts when streams take long to start.'**
  String get slowConnectionBody;

  /// No description provided for @performanceMode.
  ///
  /// In en, this message translates to:
  /// **'Performance mode'**
  String get performanceMode;

  /// No description provided for @performanceModeBody.
  ///
  /// In en, this message translates to:
  /// **'Trim image caching and background work on low-memory devices.'**
  String get performanceModeBody;

  /// No description provided for @memoryReport.
  ///
  /// In en, this message translates to:
  /// **'Memory report'**
  String get memoryReport;

  /// No description provided for @telegramTdlibUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The Telegram library could not start on this build.'**
  String get telegramTdlibUnavailable;

  /// No description provided for @telegramSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Telegram'**
  String get telegramSignInTitle;

  /// No description provided for @telegramSignInBody.
  ///
  /// In en, this message translates to:
  /// **'Needed for private channels and full history. Both values come from my.telegram.org → API development tools.'**
  String get telegramSignInBody;

  /// No description provided for @telegramPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get telegramPhone;

  /// No description provided for @telegramCode.
  ///
  /// In en, this message translates to:
  /// **'Login code'**
  String get telegramCode;

  /// No description provided for @telegramPassword.
  ///
  /// In en, this message translates to:
  /// **'Two-step password'**
  String get telegramPassword;

  /// No description provided for @telegramSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get telegramSignedIn;

  /// No description provided for @telegramSignOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get telegramSignOut;

  /// No description provided for @interfaceScale.
  ///
  /// In en, this message translates to:
  /// **'Interface scale'**
  String get interfaceScale;

  /// No description provided for @interfaceScaleBody.
  ///
  /// In en, this message translates to:
  /// **'Grows or shrinks the whole interface — text, posters and spacing together. 100% is unchanged.'**
  String get interfaceScaleBody;

  /// No description provided for @detailHeaderHeight.
  ///
  /// In en, this message translates to:
  /// **'Detail header height'**
  String get detailHeaderHeight;

  /// No description provided for @dnsMode.
  ///
  /// In en, this message translates to:
  /// **'DNS mode'**
  String get dnsMode;

  /// No description provided for @dnsTest.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get dnsTest;

  /// No description provided for @dnsCustomAddress.
  ///
  /// In en, this message translates to:
  /// **'DNS-over-HTTPS address'**
  String get dnsCustomAddress;

  /// No description provided for @slideToExplore.
  ///
  /// In en, this message translates to:
  /// **'Slide to explore'**
  String get slideToExplore;

  /// No description provided for @tmdbBrowse.
  ///
  /// In en, this message translates to:
  /// **'Browse TMDB'**
  String get tmdbBrowse;

  /// No description provided for @tmdbTrending.
  ///
  /// In en, this message translates to:
  /// **'Trending this week'**
  String get tmdbTrending;

  /// No description provided for @tmdbPopularMovies.
  ///
  /// In en, this message translates to:
  /// **'Popular movies'**
  String get tmdbPopularMovies;

  /// No description provided for @tmdbTopRatedMovies.
  ///
  /// In en, this message translates to:
  /// **'Top rated movies'**
  String get tmdbTopRatedMovies;

  /// No description provided for @tmdbPopularSeries.
  ///
  /// In en, this message translates to:
  /// **'Popular series'**
  String get tmdbPopularSeries;

  /// No description provided for @tmdbTopRatedSeries.
  ///
  /// In en, this message translates to:
  /// **'Top rated series'**
  String get tmdbTopRatedSeries;

  /// No description provided for @tmdbOnTv.
  ///
  /// In en, this message translates to:
  /// **'On TV now'**
  String get tmdbOnTv;

  /// No description provided for @tmdbPopularAnime.
  ///
  /// In en, this message translates to:
  /// **'Popular anime'**
  String get tmdbPopularAnime;

  /// No description provided for @tmdbTopRatedAnime.
  ///
  /// In en, this message translates to:
  /// **'Top rated anime'**
  String get tmdbTopRatedAnime;

  /// No description provided for @tmdbNewAnime.
  ///
  /// In en, this message translates to:
  /// **'New anime'**
  String get tmdbNewAnime;

  /// No description provided for @tmdbAnimeMovies.
  ///
  /// In en, this message translates to:
  /// **'Anime movies'**
  String get tmdbAnimeMovies;

  /// No description provided for @tmdbPopularKoreanDramas.
  ///
  /// In en, this message translates to:
  /// **'Popular Korean dramas'**
  String get tmdbPopularKoreanDramas;

  /// No description provided for @tmdbPopularHindiMovies.
  ///
  /// In en, this message translates to:
  /// **'Popular Hindi movies'**
  String get tmdbPopularHindiMovies;

  /// No description provided for @tmdbPopularFrenchMovies.
  ///
  /// In en, this message translates to:
  /// **'Popular French movies'**
  String get tmdbPopularFrenchMovies;

  /// No description provided for @tmdbPopularPersianMovies.
  ///
  /// In en, this message translates to:
  /// **'Popular Persian movies'**
  String get tmdbPopularPersianMovies;

  /// No description provided for @addToSeries.
  ///
  /// In en, this message translates to:
  /// **'Add to series'**
  String get addToSeries;

  /// No description provided for @noSeries.
  ///
  /// In en, this message translates to:
  /// **'No series'**
  String get noSeries;

  /// No description provided for @newSeries.
  ///
  /// In en, this message translates to:
  /// **'New series'**
  String get newSeries;

  /// No description provided for @deleteSeries.
  ///
  /// In en, this message translates to:
  /// **'Delete series'**
  String get deleteSeries;

  /// No description provided for @deleteSeriesConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete this series? Your titles stay on My List.'**
  String get deleteSeriesConfirm;

  /// No description provided for @trailer.
  ///
  /// In en, this message translates to:
  /// **'Trailer'**
  String get trailer;

  /// No description provided for @playTrailer.
  ///
  /// In en, this message translates to:
  /// **'Watch trailer'**
  String get playTrailer;

  /// No description provided for @downloadTrailer.
  ///
  /// In en, this message translates to:
  /// **'Download trailer'**
  String get downloadTrailer;

  /// No description provided for @shareTrailer.
  ///
  /// In en, this message translates to:
  /// **'Share trailer'**
  String get shareTrailer;

  /// No description provided for @trailerShareLinkOnly.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the trailer, so the link was shared instead'**
  String get trailerShareLinkOnly;

  /// No description provided for @usenet.
  ///
  /// In en, this message translates to:
  /// **'Usenet'**
  String get usenet;

  /// No description provided for @usenetBlurb.
  ///
  /// In en, this message translates to:
  /// **'Newznab indexers are searched from this device and what they find plays from your own NNTP providers.'**
  String get usenetBlurb;

  /// No description provided for @usenetSearchReleases.
  ///
  /// In en, this message translates to:
  /// **'Search releases'**
  String get usenetSearchReleases;

  /// No description provided for @usenetSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Film or series name'**
  String get usenetSearchHint;

  /// No description provided for @usenetMovie.
  ///
  /// In en, this message translates to:
  /// **'Movie'**
  String get usenetMovie;

  /// No description provided for @usenetSeries.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get usenetSeries;

  /// No description provided for @usenetSeason.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get usenetSeason;

  /// No description provided for @usenetEpisode.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get usenetEpisode;

  /// No description provided for @usenetYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get usenetYear;

  /// No description provided for @usenetProviders.
  ///
  /// In en, this message translates to:
  /// **'Providers'**
  String get usenetProviders;

  /// No description provided for @usenetIndexers.
  ///
  /// In en, this message translates to:
  /// **'Indexers'**
  String get usenetIndexers;

  /// No description provided for @usenetRanking.
  ///
  /// In en, this message translates to:
  /// **'Ranking and filters'**
  String get usenetRanking;

  /// No description provided for @usenetEngine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get usenetEngine;

  /// No description provided for @usenetAddProvider.
  ///
  /// In en, this message translates to:
  /// **'Add provider'**
  String get usenetAddProvider;

  /// No description provided for @usenetAddIndexer.
  ///
  /// In en, this message translates to:
  /// **'Add indexer'**
  String get usenetAddIndexer;

  /// No description provided for @usenetHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get usenetHost;

  /// No description provided for @usenetPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get usenetPort;

  /// No description provided for @usenetTls.
  ///
  /// In en, this message translates to:
  /// **'TLS'**
  String get usenetTls;

  /// No description provided for @usenetUsername.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usenetUsername;

  /// No description provided for @usenetPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get usenetPriority;

  /// No description provided for @usenetApiUrl.
  ///
  /// In en, this message translates to:
  /// **'API URL'**
  String get usenetApiUrl;

  /// No description provided for @usenetApiPath.
  ///
  /// In en, this message translates to:
  /// **'API path'**
  String get usenetApiPath;

  /// No description provided for @usenetApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get usenetApiKey;

  /// No description provided for @usenetSort.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get usenetSort;

  /// No description provided for @usenetPreset.
  ///
  /// In en, this message translates to:
  /// **'Sorting profile'**
  String get usenetPreset;

  /// No description provided for @usenetMinResolution.
  ///
  /// In en, this message translates to:
  /// **'Minimum resolution'**
  String get usenetMinResolution;

  /// No description provided for @usenetMaxSize.
  ///
  /// In en, this message translates to:
  /// **'Maximum size (GB)'**
  String get usenetMaxSize;

  /// No description provided for @usenetMaxAge.
  ///
  /// In en, this message translates to:
  /// **'Maximum age (days)'**
  String get usenetMaxAge;

  /// No description provided for @usenetMaxResults.
  ///
  /// In en, this message translates to:
  /// **'Results per search'**
  String get usenetMaxResults;

  /// No description provided for @usenetFetch.
  ///
  /// In en, this message translates to:
  /// **'Reads per indexer search'**
  String get usenetFetch;

  /// No description provided for @usenetTestProvider.
  ///
  /// In en, this message translates to:
  /// **'Test provider'**
  String get usenetTestProvider;

  /// No description provided for @usenetTestIndexer.
  ///
  /// In en, this message translates to:
  /// **'Test indexer'**
  String get usenetTestIndexer;

  /// No description provided for @usenetNoSources.
  ///
  /// In en, this message translates to:
  /// **'Add a provider and an indexer to search.'**
  String get usenetNoSources;

  /// No description provided for @usenetNothingFound.
  ///
  /// In en, this message translates to:
  /// **'Nothing found.'**
  String get usenetNothingFound;

  /// No description provided for @usenetProvidersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No providers} =1{1 provider} other{{count} providers}}'**
  String usenetProvidersCount(int count);

  /// No description provided for @usenetIndexersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No indexers} =1{1 indexer} other{{count} indexers}}'**
  String usenetIndexersCount(int count);

  /// No description provided for @usenetPrewarm.
  ///
  /// In en, this message translates to:
  /// **'Keep the engine warm'**
  String get usenetPrewarm;

  /// No description provided for @usenetCacheNzb.
  ///
  /// In en, this message translates to:
  /// **'Cache NZB files'**
  String get usenetCacheNzb;

  /// No description provided for @usenetPrefetch.
  ///
  /// In en, this message translates to:
  /// **'Open the first result ahead'**
  String get usenetPrefetch;

  /// No description provided for @usenetReadAhead.
  ///
  /// In en, this message translates to:
  /// **'Read ahead (MB)'**
  String get usenetReadAhead;

  /// No description provided for @usenetMaxConnections.
  ///
  /// In en, this message translates to:
  /// **'Connection limit'**
  String get usenetMaxConnections;

  /// No description provided for @usenetAllowPrivate.
  ///
  /// In en, this message translates to:
  /// **'Allow private network addresses'**
  String get usenetAllowPrivate;

  /// No description provided for @usenetFallback.
  ///
  /// In en, this message translates to:
  /// **'Retry with the next provider'**
  String get usenetFallback;

  /// No description provided for @usenetHoleFilling.
  ///
  /// In en, this message translates to:
  /// **'Fill missing articles from lower priorities'**
  String get usenetHoleFilling;

  /// No description provided for @usenetProgressive.
  ///
  /// In en, this message translates to:
  /// **'Show results as each indexer answers'**
  String get usenetProgressive;

  /// No description provided for @usenetHideDuplicates.
  ///
  /// In en, this message translates to:
  /// **'Hide repeated releases'**
  String get usenetHideDuplicates;

  /// No description provided for @usenetShowReleaseNames.
  ///
  /// In en, this message translates to:
  /// **'Show release names'**
  String get usenetShowReleaseNames;

  /// No description provided for @usenetExcludeLowQuality.
  ///
  /// In en, this message translates to:
  /// **'Exclude low quality'**
  String get usenetExcludeLowQuality;

  /// No description provided for @usenetExcludeFullDisc.
  ///
  /// In en, this message translates to:
  /// **'Exclude full disc images'**
  String get usenetExcludeFullDisc;

  /// No description provided for @usenetIndexerFallback.
  ///
  /// In en, this message translates to:
  /// **'Search lower priorities only as fallback'**
  String get usenetIndexerFallback;

  /// No description provided for @usenetAvailableFirst.
  ///
  /// In en, this message translates to:
  /// **'Available releases first'**
  String get usenetAvailableFirst;

  /// No description provided for @usenetMemoryProfile.
  ///
  /// In en, this message translates to:
  /// **'Engine memory profile'**
  String get usenetMemoryProfile;

  /// No description provided for @mediaServers.
  ///
  /// In en, this message translates to:
  /// **'Media servers'**
  String get mediaServers;

  /// No description provided for @mediaServersBlurb.
  ///
  /// In en, this message translates to:
  /// **'Your own Jellyfin or Emby server. Films and episodes stream from it, and what you watch is marked there.'**
  String get mediaServersBlurb;

  /// No description provided for @mediaServerAdd.
  ///
  /// In en, this message translates to:
  /// **'Add server'**
  String get mediaServerAdd;

  /// No description provided for @mediaServerAddress.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get mediaServerAddress;

  /// No description provided for @mediaServerSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get mediaServerSignIn;

  /// No description provided for @mediaServerConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get mediaServerConnecting;

  /// No description provided for @mediaServerConnectingHint.
  ///
  /// In en, this message translates to:
  /// **'Signing in and reading the libraries.'**
  String get mediaServerConnectingHint;

  /// No description provided for @mediaServerLibraries.
  ///
  /// In en, this message translates to:
  /// **'Libraries'**
  String get mediaServerLibraries;

  /// No description provided for @mediaServerContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue watching'**
  String get mediaServerContinue;

  /// No description provided for @mediaServerNextUp.
  ///
  /// In en, this message translates to:
  /// **'Next up'**
  String get mediaServerNextUp;

  /// No description provided for @mediaServerEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet.'**
  String get mediaServerEmpty;

  /// No description provided for @mediaServerPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get mediaServerPlay;

  /// No description provided for @mediaServerResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get mediaServerResume;

  /// No description provided for @mediaServerEpisodes.
  ///
  /// In en, this message translates to:
  /// **'Episodes'**
  String get mediaServerEpisodes;

  /// No description provided for @mediaServerSeason.
  ///
  /// In en, this message translates to:
  /// **'Season {number}'**
  String mediaServerSeason(int number);

  /// No description provided for @mediaServerPending.
  ///
  /// In en, this message translates to:
  /// **'Reading your servers…'**
  String get mediaServerPending;

  /// No description provided for @mediaServerNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'No server added yet.'**
  String get mediaServerNotSetUp;

  /// No description provided for @mediaServerLeave.
  ///
  /// In en, this message translates to:
  /// **'Remove server'**
  String get mediaServerLeave;

  /// No description provided for @mediaServerLeaveConfirm.
  ///
  /// In en, this message translates to:
  /// **'Remove this server? The app forgets its sign-in; the server itself is unchanged.'**
  String get mediaServerLeaveConfirm;

  /// No description provided for @mediaServerWatched.
  ///
  /// In en, this message translates to:
  /// **'Watched'**
  String get mediaServerWatched;

  /// No description provided for @mediaServerAddressHint.
  ///
  /// In en, this message translates to:
  /// **'https://media.example.com:8096'**
  String get mediaServerAddressHint;

  /// No description provided for @searchStations.
  ///
  /// In en, this message translates to:
  /// **'Search stations'**
  String get searchStations;

  /// No description provided for @searchYourBank.
  ///
  /// In en, this message translates to:
  /// **'Search your bank'**
  String get searchYourBank;

  /// No description provided for @liveSportsInPlayNow.
  ///
  /// In en, this message translates to:
  /// **'In play right now'**
  String get liveSportsInPlayNow;

  /// No description provided for @liveSportsRecentFinishes.
  ///
  /// In en, this message translates to:
  /// **'Recent finishes'**
  String get liveSportsRecentFinishes;

  /// No description provided for @liveSportsToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get liveSportsToday;

  /// No description provided for @liveSportsUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get liveSportsUpcoming;

  /// No description provided for @liveSportsResults.
  ///
  /// In en, this message translates to:
  /// **'Results'**
  String get liveSportsResults;

  /// No description provided for @novelBionicReading.
  ///
  /// In en, this message translates to:
  /// **'Bionic reading'**
  String get novelBionicReading;

  /// No description provided for @paywallCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get paywallCopyCode;

  /// No description provided for @paywallCopyReference.
  ///
  /// In en, this message translates to:
  /// **'Copy reference'**
  String get paywallCopyReference;

  /// No description provided for @youtubeMovies.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get youtubeMovies;

  /// No description provided for @youtubeMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get youtubeMusic;

  /// No description provided for @youtubeGaming.
  ///
  /// In en, this message translates to:
  /// **'Gaming'**
  String get youtubeGaming;

  /// No description provided for @youtubeComedy.
  ///
  /// In en, this message translates to:
  /// **'Comedy'**
  String get youtubeComedy;

  /// No description provided for @youtubeNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get youtubeNews;

  /// No description provided for @adminRevokeAccess.
  ///
  /// In en, this message translates to:
  /// **'Revoke access?'**
  String get adminRevokeAccess;

  /// No description provided for @adminRemoveSeat.
  ///
  /// In en, this message translates to:
  /// **'Remove seat?'**
  String get adminRemoveSeat;

  /// No description provided for @adminDeviceActions.
  ///
  /// In en, this message translates to:
  /// **'Device actions'**
  String get adminDeviceActions;

  /// No description provided for @adminPaywallConfig.
  ///
  /// In en, this message translates to:
  /// **'Paywall config'**
  String get adminPaywallConfig;

  /// No description provided for @adminOperatorSecurity.
  ///
  /// In en, this message translates to:
  /// **'Operator security'**
  String get adminOperatorSecurity;

  /// No description provided for @adminOperatorSecurityBody.
  ///
  /// In en, this message translates to:
  /// **'Rotate the password used by this console.'**
  String get adminOperatorSecurityBody;

  /// No description provided for @searchAudiobooks.
  ///
  /// In en, this message translates to:
  /// **'Search audiobooks'**
  String get searchAudiobooks;

  /// No description provided for @settingsPlanHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'Your plan and this device\'s payment history'**
  String get settingsPlanHistoryBody;

  /// No description provided for @settingsReferAndEarn.
  ///
  /// In en, this message translates to:
  /// **'Refer & earn'**
  String get settingsReferAndEarn;

  /// No description provided for @settingsReferAndEarnBody.
  ///
  /// In en, this message translates to:
  /// **'Share your code, earn 25% off per subscriber, or withdraw'**
  String get settingsReferAndEarnBody;

  /// No description provided for @settingsDevicesOnPlan.
  ///
  /// In en, this message translates to:
  /// **'Devices on this plan'**
  String get settingsDevicesOnPlan;

  /// No description provided for @settingsDevicesOnPlanBody.
  ///
  /// In en, this message translates to:
  /// **'Share this plan, or see what it is running on'**
  String get settingsDevicesOnPlanBody;

  /// No description provided for @parityPasteNuvioExport.
  ///
  /// In en, this message translates to:
  /// **'Paste the Nuvio JSON export'**
  String get parityPasteNuvioExport;

  /// No description provided for @parityPasteBackupJson.
  ///
  /// In en, this message translates to:
  /// **'Paste the unpacked backup JSON'**
  String get parityPasteBackupJson;

  /// No description provided for @music.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get music;

  /// No description provided for @audiobooks.
  ///
  /// In en, this message translates to:
  /// **'Audiobooks'**
  String get audiobooks;

  /// No description provided for @radio.
  ///
  /// In en, this message translates to:
  /// **'Radio'**
  String get radio;

  /// No description provided for @discover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discover;

  /// No description provided for @musicBlurb.
  ///
  /// In en, this message translates to:
  /// **'Search songs, play albums'**
  String get musicBlurb;

  /// No description provided for @searchSongs.
  ///
  /// In en, this message translates to:
  /// **'Search songs'**
  String get searchSongs;

  /// No description provided for @noSongsFound.
  ///
  /// In en, this message translates to:
  /// **'No songs found'**
  String get noSongsFound;

  /// No description provided for @albums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get albums;

  /// No description provided for @artists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get artists;

  /// No description provided for @musicDownloadsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing downloaded yet. Music you save plays offline.'**
  String get musicDownloadsEmpty;

  /// No description provided for @musicDownloadQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get musicDownloadQueued;

  /// No description provided for @musicImportPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Import a playlist'**
  String get musicImportPlaylist;

  /// No description provided for @musicPlaylistHint.
  ///
  /// In en, this message translates to:
  /// **'Paste a YouTube Music playlist link'**
  String get musicPlaylistHint;

  /// No description provided for @musicPlaylistKeep.
  ///
  /// In en, this message translates to:
  /// **'Keep as my playlist'**
  String get musicPlaylistKeep;

  /// No description provided for @musicPlaylistEmpty.
  ///
  /// In en, this message translates to:
  /// **'No songs in this playlist yet.'**
  String get musicPlaylistEmpty;

  /// No description provided for @musicPlaylistLoad.
  ///
  /// In en, this message translates to:
  /// **'Load'**
  String get musicPlaylistLoad;

  /// No description provided for @musicExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore music'**
  String get musicExplore;

  /// No description provided for @mediaServerPlexSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Plex'**
  String get mediaServerPlexSignIn;

  /// No description provided for @plexCode.
  ///
  /// In en, this message translates to:
  /// **'Enter this code at plex.tv'**
  String get plexCode;

  /// No description provided for @plexOpen.
  ///
  /// In en, this message translates to:
  /// **'Open plex.tv'**
  String get plexOpen;

  /// No description provided for @plexWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for you to approve…'**
  String get plexWaiting;

  /// No description provided for @plexPickServer.
  ///
  /// In en, this message translates to:
  /// **'Choose a server'**
  String get plexPickServer;

  /// No description provided for @plexExpired.
  ///
  /// In en, this message translates to:
  /// **'That code expired. Try again.'**
  String get plexExpired;

  /// No description provided for @plexNoServers.
  ///
  /// In en, this message translates to:
  /// **'That account has no Plex server.'**
  String get plexNoServers;

  /// No description provided for @mediaServerLiveTv.
  ///
  /// In en, this message translates to:
  /// **'Live TV'**
  String get mediaServerLiveTv;

  /// No description provided for @mediaServerLiveTvNone.
  ///
  /// In en, this message translates to:
  /// **'This server has no channels. Add a tuner in the server\'s own settings.'**
  String get mediaServerLiveTvNone;

  /// No description provided for @partyFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get partyFriends;

  /// No description provided for @partyAddFriend.
  ///
  /// In en, this message translates to:
  /// **'Add a friend by code'**
  String get partyAddFriend;

  /// No description provided for @partyFriendCode.
  ///
  /// In en, this message translates to:
  /// **'Your friend code'**
  String get partyFriendCode;

  /// No description provided for @partyBadCode.
  ///
  /// In en, this message translates to:
  /// **'That is not a friend code.'**
  String get partyBadCode;

  /// No description provided for @partyFriendsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No friends yet. Share your code so someone can add you.'**
  String get partyFriendsEmpty;

  /// No description provided for @partyDmExpiry.
  ///
  /// In en, this message translates to:
  /// **'Messages disappear after a day.'**
  String get partyDmExpiry;

  /// No description provided for @partyOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get partyOnline;

  /// No description provided for @partyDmOffline.
  ///
  /// In en, this message translates to:
  /// **'Not connected. Reopen Party when you are back online.'**
  String get partyDmOffline;

  /// No description provided for @partyLounges.
  ///
  /// In en, this message translates to:
  /// **'Lounges'**
  String get partyLounges;

  /// No description provided for @partyLoungeAdd.
  ///
  /// In en, this message translates to:
  /// **'Save a lounge'**
  String get partyLoungeAdd;

  /// No description provided for @partyLoungeEmpty.
  ///
  /// In en, this message translates to:
  /// **'No lounges saved yet.'**
  String get partyLoungeEmpty;

  /// No description provided for @syncAcrossDevices.
  ///
  /// In en, this message translates to:
  /// **'Sync across devices'**
  String get syncAcrossDevices;

  /// No description provided for @syncAcrossDevicesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Merge playback positions with your other devices'**
  String get syncAcrossDevicesSubtitle;

  /// No description provided for @syncFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not reach your account. Nothing was changed.'**
  String get syncFailed;

  /// No description provided for @syncNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Already in step.'**
  String get syncNothingNew;

  /// No description provided for @syncMerged.
  ///
  /// In en, this message translates to:
  /// **'Merged {count} playback positions.'**
  String syncMerged(int count);

  /// No description provided for @contentWarning.
  ///
  /// In en, this message translates to:
  /// **'Content warnings'**
  String get contentWarning;

  /// No description provided for @contentWarningBody.
  ///
  /// In en, this message translates to:
  /// **'Show the age rating and what a title contains when playback starts.'**
  String get contentWarningBody;

  /// No description provided for @readElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Read on another site'**
  String get readElsewhere;

  /// No description provided for @findOnOtherSites.
  ///
  /// In en, this message translates to:
  /// **'Find on other sites'**
  String get findOnOtherSites;

  /// No description provided for @findOnOtherSitesHint.
  ///
  /// In en, this message translates to:
  /// **'Look for this title on the other manga sites you have installed.'**
  String get findOnOtherSitesHint;

  /// No description provided for @noOtherSites.
  ///
  /// In en, this message translates to:
  /// **'None of your other sites has this title.'**
  String get noOtherSites;

  /// No description provided for @searchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get searchAgain;

  /// No description provided for @noChapters.
  ///
  /// In en, this message translates to:
  /// **'That site has no chapters yet.'**
  String get noChapters;

  /// No description provided for @randomEpisode.
  ///
  /// In en, this message translates to:
  /// **'Random episode'**
  String get randomEpisode;

  /// No description provided for @unreleasedTitles.
  ///
  /// In en, this message translates to:
  /// **'Unreleased titles'**
  String get unreleasedTitles;

  /// No description provided for @unreleasedTitlesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where titles that are not out yet may appear.'**
  String get unreleasedTitlesSubtitle;

  /// No description provided for @unreleasedBrowse.
  ///
  /// In en, this message translates to:
  /// **'Keep them out of browsing'**
  String get unreleasedBrowse;

  /// No description provided for @unreleasedEverywhere.
  ///
  /// In en, this message translates to:
  /// **'Keep them out everywhere'**
  String get unreleasedEverywhere;

  /// No description provided for @unreleasedShow.
  ///
  /// In en, this message translates to:
  /// **'Show them'**
  String get unreleasedShow;

  /// No description provided for @telegramSearchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No videos match that search'**
  String get telegramSearchEmpty;

  /// No description provided for @telegramSearchEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Try another word, or clear the search to scroll the chat.'**
  String get telegramSearchEmptyBody;

  /// No description provided for @telegramOptions.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get telegramOptions;

  /// No description provided for @telegramNotSignedIn.
  ///
  /// In en, this message translates to:
  /// **'Not signed in'**
  String get telegramNotSignedIn;

  /// No description provided for @telegramSignInOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in stays on this device.'**
  String get telegramSignInOnThisDevice;

  /// No description provided for @telegramSignInHint.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your phone number.'**
  String get telegramSignInHint;

  /// No description provided for @telegramAppKeyRequired.
  ///
  /// In en, this message translates to:
  /// **'Telegram needs an app key first.'**
  String get telegramAppKeyRequired;

  /// No description provided for @telegramProxyNone.
  ///
  /// In en, this message translates to:
  /// **'No proxy'**
  String get telegramProxyNone;

  /// No description provided for @telegramProxyNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Telegram blocked where you are? Reach it through an MTProxy or a SOCKS5 proxy.'**
  String get telegramProxyNoneBody;

  /// No description provided for @telegramProxyActive.
  ///
  /// In en, this message translates to:
  /// **'Telegram is reached through this proxy.'**
  String get telegramProxyActive;

  /// No description provided for @telegramProxyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add proxy'**
  String get telegramProxyAdd;

  /// No description provided for @telegramProxyHint.
  ///
  /// In en, this message translates to:
  /// **'tg://proxy?server=…&port=…&secret=…\nsocks5://host:port'**
  String get telegramProxyHint;

  /// No description provided for @telegramProxyInvalid.
  ///
  /// In en, this message translates to:
  /// **'That is not a proxy link.'**
  String get telegramProxyInvalid;

  /// No description provided for @telegramAppKey.
  ///
  /// In en, this message translates to:
  /// **'App key'**
  String get telegramAppKey;

  /// No description provided for @telegramAppKeyOwn.
  ///
  /// In en, this message translates to:
  /// **'Your own app key'**
  String get telegramAppKeyOwn;

  /// No description provided for @telegramAppKeyOwnBody.
  ///
  /// In en, this message translates to:
  /// **'The api_id and api_hash you entered are used for the client.'**
  String get telegramAppKeyOwnBody;

  /// No description provided for @telegramAppKeyBody.
  ///
  /// In en, this message translates to:
  /// **'The api_id and api_hash from my.telegram.org identify the app, not you.'**
  String get telegramAppKeyBody;

  /// No description provided for @telegramAppKeyAdd.
  ///
  /// In en, this message translates to:
  /// **'Add key'**
  String get telegramAppKeyAdd;

  /// No description provided for @telegramAppKeyInvalid.
  ///
  /// In en, this message translates to:
  /// **'An api_id is a number and an api_hash is 32 hex characters'**
  String get telegramAppKeyInvalid;

  /// No description provided for @telegramProxy.
  ///
  /// In en, this message translates to:
  /// **'Proxy'**
  String get telegramProxy;

  /// No description provided for @memberOptions.
  ///
  /// In en, this message translates to:
  /// **'Member options'**
  String get memberOptions;

  /// No description provided for @muteForYou.
  ///
  /// In en, this message translates to:
  /// **'Mute for you'**
  String get muteForYou;

  /// No description provided for @unmuteForYou.
  ///
  /// In en, this message translates to:
  /// **'Unmute for you'**
  String get unmuteForYou;

  /// No description provided for @inTheCall.
  ///
  /// In en, this message translates to:
  /// **'In the call'**
  String get inTheCall;

  /// No description provided for @notInTheCall.
  ///
  /// In en, this message translates to:
  /// **'Not in the call'**
  String get notInTheCall;

  /// No description provided for @mutedForEveryone.
  ///
  /// In en, this message translates to:
  /// **'Muted for everyone'**
  String get mutedForEveryone;

  /// No description provided for @muteForEveryone.
  ///
  /// In en, this message translates to:
  /// **'Mute for everyone'**
  String get muteForEveryone;

  /// No description provided for @letThemTalk.
  ///
  /// In en, this message translates to:
  /// **'Let them talk'**
  String get letThemTalk;

  /// No description provided for @letThemPlayPause.
  ///
  /// In en, this message translates to:
  /// **'Let them play/pause'**
  String get letThemPlayPause;

  /// No description provided for @takeBackPlayPause.
  ///
  /// In en, this message translates to:
  /// **'Take back play/pause'**
  String get takeBackPlayPause;

  /// No description provided for @makeHost.
  ///
  /// In en, this message translates to:
  /// **'Make host'**
  String get makeHost;

  /// No description provided for @removeFromRoom.
  ///
  /// In en, this message translates to:
  /// **'Remove from room'**
  String get removeFromRoom;

  /// No description provided for @removeMemberBody.
  ///
  /// In en, this message translates to:
  /// **'They leave the room now.'**
  String get removeMemberBody;

  /// No description provided for @reportMember.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get reportMember;

  /// No description provided for @reportMemberBody.
  ///
  /// In en, this message translates to:
  /// **'Tell the room’s host about this person.'**
  String get reportMemberBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'id',
    'it',
    'ja',
    'pt',
    'tr',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'zh':
      {
        switch (locale.countryCode) {
          case 'TW':
            return AppLocalizationsZhTw();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'id':
      return AppLocalizationsId();
    case 'it':
      return AppLocalizationsIt();
    case 'ja':
      return AppLocalizationsJa();
    case 'pt':
      return AppLocalizationsPt();
    case 'tr':
      return AppLocalizationsTr();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}

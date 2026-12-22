import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    ...GlobalMaterialLocalizations.delegates,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'SCREW'**
  String get appTitle;

  /// No description provided for @guest.
  ///
  /// In en, this message translates to:
  /// **'Continue as Guest'**
  String get guest;

  /// No description provided for @google.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get google;

  /// No description provided for @facebook.
  ///
  /// In en, this message translates to:
  /// **'Continue with Facebook'**
  String get facebook;

  /// No description provided for @apple.
  ///
  /// In en, this message translates to:
  /// **'Continue with Apple'**
  String get apple;

  /// No description provided for @terms.
  ///
  /// In en, this message translates to:
  /// **'Terms of Use'**
  String get terms;

  /// No description provided for @privacy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacy;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @guestNote.
  ///
  /// In en, this message translates to:
  /// **'Play with friends around the table'**
  String get guestNote;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Welcome to the table'**
  String get login;

  /// No description provided for @tableReady.
  ///
  /// In en, this message translates to:
  /// **'Table Ready'**
  String get tableReady;

  /// No description provided for @playBots.
  ///
  /// In en, this message translates to:
  /// **'Play vs Bots'**
  String get playBots;

  /// No description provided for @passPlay.
  ///
  /// In en, this message translates to:
  /// **'Pass & Play'**
  String get passPlay;

  /// No description provided for @createRoom.
  ///
  /// In en, this message translates to:
  /// **'Create Room'**
  String get createRoom;

  /// No description provided for @joinRoom.
  ///
  /// In en, this message translates to:
  /// **'Join Room'**
  String get joinRoom;

  /// No description provided for @settingsRules.
  ///
  /// In en, this message translates to:
  /// **'Settings & Rules'**
  String get settingsRules;

  /// No description provided for @guestName.
  ///
  /// In en, this message translates to:
  /// **'Guest Player'**
  String get guestName;

  /// No description provided for @roundTurn.
  ///
  /// In en, this message translates to:
  /// **'Round {round} • Turn {turn}'**
  ///
  /// **Parameters:**
  /// * `round`: The round number shown in the table header
  /// * `turn`: The turn number shown in the table header
  String roundTurn(int round, int turn);

  /// No description provided for @powerGuide.
  ///
  /// In en, this message translates to:
  /// **'Power Guide'**
  String get powerGuide;

  /// No description provided for @deckCount.
  ///
  /// In en, this message translates to:
  /// **'Deck ({count})'**
  ///
  /// **Parameters:**
  /// * `count`: Number of cards remaining in the draw deck
  String deckCount(int count);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @yourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your Turn'**
  String get yourTurn;

  /// No description provided for @swap.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get swap;

  /// No description provided for @callScrew.
  ///
  /// In en, this message translates to:
  /// **'Call Screw'**
  String get callScrew;

  /// No description provided for @peek.
  ///
  /// In en, this message translates to:
  /// **'PEEK'**
  String get peek;

  /// No description provided for @spy.
  ///
  /// In en, this message translates to:
  /// **'SPY'**
  String get spy;

  /// No description provided for @blindSwap.
  ///
  /// In en, this message translates to:
  /// **'BLIND SWAP'**
  String get blindSwap;

  /// No description provided for @lookSwap.
  ///
  /// In en, this message translates to:
  /// **'LOOK & SWAP'**
  String get lookSwap;

  /// No description provided for @skipPower.
  ///
  /// In en, this message translates to:
  /// **'Skip Power'**
  String get skipPower;

  /// No description provided for @confirmSwap.
  ///
  /// In en, this message translates to:
  /// **'Confirm Swap'**
  String get confirmSwap;

  /// No description provided for @chooseCards.
  ///
  /// In en, this message translates to:
  /// **'Choose two cards'**
  String get chooseCards;

  /// No description provided for @rulesTitle.
  ///
  /// In en, this message translates to:
  /// **'Rules & Card Guide'**
  String get rulesTitle;

  /// No description provided for @howToPlay.
  ///
  /// In en, this message translates to:
  /// **'How to Play'**
  String get howToPlay;

  /// No description provided for @dealPeekTitle.
  ///
  /// In en, this message translates to:
  /// **'Deal & Initial Peek'**
  String get dealPeekTitle;

  /// No description provided for @dealPeekBody.
  ///
  /// In en, this message translates to:
  /// **'Each player gets four face-down cards and may privately peek at two for three seconds. One card starts the discard pile.'**
  String get dealPeekBody;

  /// No description provided for @drawSwapTitle.
  ///
  /// In en, this message translates to:
  /// **'Draw, Swap, or Trigger Power'**
  String get drawSwapTitle;

  /// No description provided for @drawSwapBody.
  ///
  /// In en, this message translates to:
  /// **'Draw from the draw pile or take the top discard. A discard-pile card must be swapped into your hand. Only discarding a card drawn from the draw pile activates its power.'**
  String get drawSwapBody;

  /// No description provided for @screwTitle.
  ///
  /// In en, this message translates to:
  /// **'Call Screw'**
  String get screwTitle;

  /// No description provided for @screwBody.
  ///
  /// In en, this message translates to:
  /// **'Call Screw before drawing when you think you hold the lowest total. Every other player gets exactly one final turn, then all hands are revealed.'**
  String get screwBody;

  /// No description provided for @cardReference.
  ///
  /// In en, this message translates to:
  /// **'All Cards & Powers'**
  String get cardReference;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @tableLanguage.
  ///
  /// In en, this message translates to:
  /// **'Table Language'**
  String get tableLanguage;

  /// No description provided for @audioHaptics.
  ///
  /// In en, this message translates to:
  /// **'Audio & Haptics'**
  String get audioHaptics;

  /// No description provided for @soundEffects.
  ///
  /// In en, this message translates to:
  /// **'Sound Effects'**
  String get soundEffects;

  /// No description provided for @ambientMusic.
  ///
  /// In en, this message translates to:
  /// **'Ambient Lounge'**
  String get ambientMusic;

  /// No description provided for @cardHaptics.
  ///
  /// In en, this message translates to:
  /// **'Card Haptics'**
  String get cardHaptics;

  /// No description provided for @tableFelt.
  ///
  /// In en, this message translates to:
  /// **'Table Felt'**
  String get tableFelt;

  /// No description provided for @emeraldClassic.
  ///
  /// In en, this message translates to:
  /// **'Emerald Classic'**
  String get emeraldClassic;

  /// No description provided for @aboutScrew.
  ///
  /// In en, this message translates to:
  /// **'About SCREW'**
  String get aboutScrew;

  /// No description provided for @authNotice.
  ///
  /// In en, this message translates to:
  /// **'Google sign-in is disabled until OAuth credentials and server-side account linking are configured. Guest accounts work now.'**
  String get authNotice;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @modeSetup.
  ///
  /// In en, this message translates to:
  /// **'Mode Setup'**
  String get modeSetup;

  /// No description provided for @onlineRooms.
  ///
  /// In en, this message translates to:
  /// **'Online Rooms'**
  String get onlineRooms;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave Game'**
  String get leave;

  /// No description provided for @results.
  ///
  /// In en, this message translates to:
  /// **'Round Results'**
  String get results;

  /// No description provided for @matchResults.
  ///
  /// In en, this message translates to:
  /// **'Match Results'**
  String get matchResults;

  /// No description provided for @reconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get reconnecting;

  /// No description provided for @errorTitle.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get errorTitle;

  /// No description provided for @empty.
  ///
  /// In en, this message translates to:
  /// **'Nothing here yet'**
  String get empty;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @splash.
  ///
  /// In en, this message translates to:
  /// **'Shuffling the deck…'**
  String get splash;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rules;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @soundOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get soundOn;

  /// No description provided for @soundOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get soundOff;

  /// No description provided for @roundScore.
  ///
  /// In en, this message translates to:
  /// **'Round score'**
  String get roundScore;

  /// No description provided for @yourCards.
  ///
  /// In en, this message translates to:
  /// **'Your cards'**
  String get yourCards;

  /// No description provided for @players.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get players;

  /// No description provided for @drawPile.
  ///
  /// In en, this message translates to:
  /// **'Draw pile'**
  String get drawPile;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @designRefMissing.
  ///
  /// In en, this message translates to:
  /// **'The Stitch screen reference for this page has not been provided yet.'**
  String get designRefMissing;

  /// No description provided for @playerLayla.
  ///
  /// In en, this message translates to:
  /// **'Layla'**
  String get playerLayla;

  /// No description provided for @playerOmar.
  ///
  /// In en, this message translates to:
  /// **'Omar'**
  String get playerOmar;

  /// No description provided for @playerNora.
  ///
  /// In en, this message translates to:
  /// **'Nora'**
  String get playerNora;

  /// No description provided for @playerKarim.
  ///
  /// In en, this message translates to:
  /// **'Karim'**
  String get playerKarim;

  /// No description provided for @wildCard.
  ///
  /// In en, this message translates to:
  /// **'WILD'**
  String get wildCard;

  /// No description provided for @penaltyCard.
  ///
  /// In en, this message translates to:
  /// **'PENALTY'**
  String get penaltyCard;

  /// No description provided for @wildPoints.
  ///
  /// In en, this message translates to:
  /// **'0 pts'**
  String get wildPoints;

  /// No description provided for @penaltyPoints.
  ///
  /// In en, this message translates to:
  /// **'+15 pts'**
  String get penaltyPoints;

  /// No description provided for @tablePreviewNotice.
  ///
  /// In en, this message translates to:
  /// **'Table controls are a visual preview; gameplay wiring is Step 3.'**
  String get tablePreviewNotice;

  /// No description provided for @languageShortArabic.
  ///
  /// In en, this message translates to:
  /// **'عربي'**
  String get languageShortArabic;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0'**
  String get versionLabel;

  /// No description provided for @scoringTitle.
  ///
  /// In en, this message translates to:
  /// **'Scoring'**
  String get scoringTitle;

  /// No description provided for @scoringBody.
  ///
  /// In en, this message translates to:
  /// **'At reveal, each player tied for the lowest hand total scores zero and every other player scores their hand total. If some other player is strictly lower than the Screw caller, the caller's total is doubled; a tie for lowest does not apply this penalty. The match winner has the lowest cumulative score.'**
  String get scoringBody;

  /// No description provided for @playersLabel.
  ///
  /// In en, this message translates to:
  /// **'Players'**
  String get playersLabel;

  /// No description provided for @difficultyLabel.
  ///
  /// In en, this message translates to:
  /// **'Bot difficulty'**
  String get difficultyLabel;

  /// No description provided for @roundsLabel.
  ///
  /// In en, this message translates to:
  /// **'Rounds'**
  String get roundsLabel;

  /// No description provided for @turnTimerLabel.
  ///
  /// In en, this message translates to:
  /// **'Turn timer'**
  String get turnTimerLabel;

  /// No description provided for @timerOffLabel.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get timerOffLabel;

  /// No description provided for @seconds30Label.
  ///
  /// In en, this message translates to:
  /// **'30 seconds'**
  String get seconds30Label;

  /// No description provided for @seconds60Label.
  ///
  /// In en, this message translates to:
  /// **'60 seconds'**
  String get seconds60Label;

  /// No description provided for @easyLabel.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get easyLabel;

  /// No description provided for @mediumLabel.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get mediumLabel;

  /// No description provided for @hardLabel.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get hardLabel;

  /// No description provided for @startGame.
  ///
  /// In en, this message translates to:
  /// **'Start Game'**
  String get startGame;

  /// No description provided for @initialPeekPrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose two cards to peek at for three seconds. Remember them when they turn back.'**
  String get initialPeekPrompt;

  /// No description provided for @confirmPeek.
  ///
  /// In en, this message translates to:
  /// **'Peek at selected cards'**
  String get confirmPeek;

  /// No description provided for @selectTwoCards.
  ///
  /// In en, this message translates to:
  /// **'Select exactly two cards'**
  String get selectTwoCards;

  /// No description provided for @drawFromPile.
  ///
  /// In en, this message translates to:
  /// **'Draw'**
  String get drawFromPile;

  /// No description provided for @takeDiscard.
  ///
  /// In en, this message translates to:
  /// **'Take discard'**
  String get takeDiscard;

  /// No description provided for @discardDrawn.
  ///
  /// In en, this message translates to:
  /// **'Discard drawn card'**
  String get discardDrawn;

  /// No description provided for @tapToSwap.
  ///
  /// In en, this message translates to:
  /// **'Tap one of your four cards to swap'**
  String get tapToSwap;

  /// No description provided for @botThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get botThinking;

  /// No description provided for @roundFinished.
  ///
  /// In en, this message translates to:
  /// **'Round complete'**
  String get roundFinished;

  /// No description provided for @matchFinished.
  ///
  /// In en, this message translates to:
  /// **'Match complete'**
  String get matchFinished;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play Again'**
  String get playAgain;

  /// No description provided for @scoreLabel.
  ///
  /// In en, this message translates to:
  /// **'Score'**
  String get scoreLabel;

  /// No description provided for @awardedPoints.
  ///
  /// In en, this message translates to:
  /// **'Round points'**
  String get awardedPoints;

  /// No description provided for @rawScore.
  ///
  /// In en, this message translates to:
  /// **'Hand total'**
  String get rawScore;

  /// No description provided for @eventDraw.
  ///
  /// In en, this message translates to:
  /// **'drew a card'**
  String get eventDraw;

  /// No description provided for @eventTakeDiscard.
  ///
  /// In en, this message translates to:
  /// **'took the discard'**
  String get eventTakeDiscard;

  /// No description provided for @eventSwap.
  ///
  /// In en, this message translates to:
  /// **'swapped a card'**
  String get eventSwap;

  /// No description provided for @eventDiscard.
  ///
  /// In en, this message translates to:
  /// **'discarded a card'**
  String get eventDiscard;

  /// No description provided for @eventScrew.
  ///
  /// In en, this message translates to:
  /// **'called Screw'**
  String get eventScrew;

  /// No description provided for @eventPower.
  ///
  /// In en, this message translates to:
  /// **'used a power'**
  String get eventPower;

  /// No description provided for @eventRound.
  ///
  /// In en, this message translates to:
  /// **'round finished'**
  String get eventRound;

  /// No description provided for @discardMustSwap.
  ///
  /// In en, this message translates to:
  /// **'A discard-pile card must be swapped into your hand.'**
  String get discardMustSwap;

  /// No description provided for @passDevice.
  ///
  /// In en, this message translates to:
  /// **'Pass the device to the next player'**
  String get passDevice;

  /// No description provided for @readyLabel.
  ///
  /// In en, this message translates to:
  /// **'I’m ready'**
  String get readyLabel;

  /// No description provided for @playBotsTitle.
  ///
  /// In en, this message translates to:
  /// **'Play vs Bots'**
  String get playBotsTitle;

  /// No description provided for @gameOver.
  ///
  /// In en, this message translates to:
  /// **'The match is over'**
  String get gameOver;

  /// No description provided for @backToHome.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get backToHome;

  /// No description provided for @botOne.
  ///
  /// In en, this message translates to:
  /// **'Dealer Bot'**
  String get botOne;

  /// No description provided for @botTwo.
  ///
  /// In en, this message translates to:
  /// **'Card Shark'**
  String get botTwo;

  /// No description provided for @botThree.
  ///
  /// In en, this message translates to:
  /// **'The Strategist'**
  String get botThree;

  /// No description provided for @youLabel.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get youLabel;

  /// No description provided for @eventRoundStart.
  ///
  /// In en, this message translates to:
  /// **'started the round'**
  String get eventRoundStart;

  /// No description provided for @playerOneSeat.
  ///
  /// In en, this message translates to:
  /// **'Player One'**
  String get playerOneSeat;

  /// No description provided for @playerTwoSeat.
  ///
  /// In en, this message translates to:
  /// **'Player Two'**
  String get playerTwoSeat;

  /// No description provided for @playerThreeSeat.
  ///
  /// In en, this message translates to:
  /// **'Player Three'**
  String get playerThreeSeat;

  /// No description provided for @playerFourSeat.
  ///
  /// In en, this message translates to:
  /// **'Player Four'**
  String get playerFourSeat;

  /// No description provided for @onlineNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Online rooms are not connected to a backend yet. Play locally against bots or choose Pass & Play.'**
  String get onlineNotAvailable;

  /// No description provided for @muteEffects.
  ///
  /// In en, this message translates to:
  /// **'Mute effects'**
  String get muteEffects;

  /// No description provided for @kaabModeEveryPlayer.
  ///
  /// In en, this message translates to:
  /// **'MODE A · EVERY PLAYER'**
  String get kaabModeEveryPlayer;

  /// No description provided for @kaabModeOwnTwo.
  ///
  /// In en, this message translates to:
  /// **'MODE B · YOUR TWO'**
  String get kaabModeOwnTwo;

  /// No description provided for @powerHintTakeGive.
  ///
  /// In en, this message translates to:
  /// **'TAKE & GIVE · choose your card, then an opponent card'**
  String get powerHintTakeGive;

  /// No description provided for @powerHintKaabMode.
  ///
  /// In en, this message translates to:
  /// **'Choose exactly one KAAB DAYR mode'**
  String get powerHintKaabMode;

  /// No description provided for @powerHintKaabDayr.
  ///
  /// In en, this message translates to:
  /// **'KAAB DAYR · inspect the selected cards'**
  String get powerHintKaabDayr;

  /// No description provided for @powerHintKhud.
  ///
  /// In en, this message translates to:
  /// **'خُد · choose your card, then choose another player'**
  String get powerHintKhud;

  /// No description provided for @powerHintBasra.
  ///
  /// In en, this message translates to:
  /// **'Basra · choose one card to remove from your hand'**
  String get powerHintBasra;

  /// No description provided for @basraPower.
  ///
  /// In en, this message translates to:
  /// **'BASRA'**
  String get basraPower;

  /// No description provided for @roomInvitation.
  ///
  /// In en, this message translates to:
  /// **'Room invitation'**
  String get roomInvitation;

  /// No description provided for @joinRoomPrompt.
  ///
  /// In en, this message translates to:
  /// **'Join room {code}?'**
  ///
  /// **Parameters:**
  /// * `code`: The room code the player was invited to
  String joinRoomPrompt(String code);

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @newFriendRequest.
  ///
  /// In en, this message translates to:
  /// **'New friend request received'**
  String get newFriendRequest;

  /// No description provided for @friendListUpdated.
  ///
  /// In en, this message translates to:
  /// **'Friend list updated'**
  String get friendListUpdated;

  /// No description provided for @noMatchingPlayer.
  ///
  /// In en, this message translates to:
  /// **'No matching username or friend code.'**
  String get noMatchingPlayer;

  /// No description provided for @notYourTurnMsg.
  ///
  /// In en, this message translates to:
  /// **'It is not your turn.'**
  String get notYourTurnMsg;

  /// No description provided for @roomNotFoundMsg.
  ///
  /// In en, this message translates to:
  /// **'Room code not found.'**
  String get roomNotFoundMsg;

  /// No description provided for @roomFullOrStartedMsg.
  ///
  /// In en, this message translates to:
  /// **'This room is full or already started.'**
  String get roomFullOrStartedMsg;

  /// No description provided for @playersNotReadyMsg.
  ///
  /// In en, this message translates to:
  /// **'Every seated player must be ready.'**
  String get playersNotReadyMsg;

  /// No description provided for @hostOnlyMsg.
  ///
  /// In en, this message translates to:
  /// **'Only the host can do that.'**
  String get hostOnlyMsg;

  /// No description provided for @chooseValidDistinctMsg.
  ///
  /// In en, this message translates to:
  /// **'Choose valid, distinct cards.'**
  String get chooseValidDistinctMsg;

  /// No description provided for @cannotConnectNotice.
  ///
  /// In en, this message translates to:
  /// **'Cannot connect to the SCREW server. Set SCREW_SERVER_URL to its HTTPS/WSS address.'**
  String get cannotConnectNotice;

  /// No description provided for @connectingToGameServer.
  ///
  /// In en, this message translates to:
  /// **'Connecting to game server…'**
  String get connectingToGameServer;

  /// No description provided for @tabRooms.
  ///
  /// In en, this message translates to:
  /// **'Rooms'**
  String get tabRooms;

  /// No description provided for @tabFriends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get tabFriends;

  /// No description provided for @onlinePlayNotice.
  ///
  /// In en, this message translates to:
  /// **'Online play uses the configured server. Share the six-character room code with friends.'**
  String get onlinePlayNotice;

  /// No description provided for @roomCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Room code'**
  String get roomCodeLabel;

  /// No description provided for @connectingToServer.
  ///
  /// In en, this message translates to:
  /// **'Connecting to the configured SCREW server…'**
  String get connectingToServer;

  /// No description provided for @seatsCount.
  ///
  /// In en, this message translates to:
  /// **'{count}/{capacity} seats'**
  ///
  /// **Parameters:**
  /// * `count`: Number of seated players
  /// * `capacity`: Room capacity
  String seatsCount(int count, int capacity);

  /// No description provided for @startMatch.
  ///
  /// In en, this message translates to:
  /// **'Start match'**
  String get startMatch;

  /// No description provided for @invitePlayer.
  ///
  /// In en, this message translates to:
  /// **'Invite {name}'**
  ///
  /// **Parameters:**
  /// * `name`: Display name of the friend to invite
  String invitePlayer(String name);

  /// No description provided for @leaveRoom.
  ///
  /// In en, this message translates to:
  /// **'Leave room'**
  String get leaveRoom;

  /// No description provided for @searchPlayersHint.
  ///
  /// In en, this message translates to:
  /// **'Search @username or friend code'**
  String get searchPlayersHint;

  /// No description provided for @searchPlayers.
  ///
  /// In en, this message translates to:
  /// **'Search players'**
  String get searchPlayers;

  /// No description provided for @addFriend.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get addFriend;

  /// No description provided for @friendRequestSent.
  ///
  /// In en, this message translates to:
  /// **'Friend request sent.'**
  String get friendRequestSent;

  /// No description provided for @playerOnline.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get playerOnline;

  /// No description provided for @playerOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get playerOffline;

  /// No description provided for @friendRequestsTitle.
  ///
  /// In en, this message translates to:
  /// **'Friend requests'**
  String get friendRequestsTitle;

  /// No description provided for @guestIdentityNotice.
  ///
  /// In en, this message translates to:
  /// **'Guest identity and friend code are stored by the configured server. Keep your friend code private to people you want to add.'**
  String get guestIdentityNotice;

  /// No description provided for @displayNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayNameLabel;

  /// No description provided for @saveLabel.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveLabel;

  /// No description provided for @roomBadge.
  ///
  /// In en, this message translates to:
  /// **'ROOM {code}'**
  ///
  /// **Parameters:**
  /// * `code`: The room code
  String roomBadge(String code);

  /// No description provided for @roundBadge.
  ///
  /// In en, this message translates to:
  /// **'R{round}/{rounds}'**
  ///
  /// **Parameters:**
  /// * `round`: Current round number
  /// * `rounds`: Total rounds in the match
  String roundBadge(int round, int rounds);

  /// No description provided for @secondsBadge.
  ///
  /// In en, this message translates to:
  /// **'{seconds}s'**
  ///
  /// **Parameters:**
  /// * `seconds`: Seconds remaining on the turn timer
  String secondsBadge(int seconds);

  /// No description provided for @playerCardSemantics.
  ///
  /// In en, this message translates to:
  /// **'Player card {index}'**
  ///
  /// **Parameters:**
  /// * `index`: 1-based index of the opponent card
  String playerCardSemantics(int index);

  /// No description provided for @friendCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Friend code {code}'**
  ///
  /// **Parameters:**
  /// * `code`: The player's friend code
  String friendCodeLabel(String code);

  /// No description provided for @kaabProgress.
  ///
  /// In en, this message translates to:
  /// **'Inspected {done} of {required}'**
  ///
  /// **Parameters:**
  /// * `done`: Cards inspected so far in KAAB DAYR
  /// * `required`: Total inspections KAAB DAYR requires
  String kaabProgress(int done, int required);

  /// No description provided for @activityTitle.
  ///
  /// In en, this message translates to:
  /// **'Game activity'**
  String get activityTitle;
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
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}

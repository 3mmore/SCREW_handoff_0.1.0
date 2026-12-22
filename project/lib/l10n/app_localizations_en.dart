// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SCREW';

  @override
  String get guest => 'Continue as Guest';

  @override
  String get google => 'Continue with Google';

  @override
  String get facebook => 'Continue with Facebook';

  @override
  String get apple => 'Continue with Apple';

  @override
  String get terms => 'Terms of Use';

  @override
  String get privacy => 'Privacy Policy';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get arabic => 'العربية';

  @override
  String get guestNote => 'Play with friends around the table';

  @override
  String get login => 'Welcome to the table';

  @override
  String get tableReady => 'Table Ready';

  @override
  String get playBots => 'Play vs Bots';

  @override
  String get passPlay => 'Pass & Play';

  @override
  String get createRoom => 'Create Room';

  @override
  String get joinRoom => 'Join Room';

  @override
  String get settingsRules => 'Settings & Rules';

  @override
  String get guestName => 'Guest Player';

  @override
  String roundTurn(int round, int turn) => 'Round $round • Turn $turn';

  @override
  String get powerGuide => 'Power Guide';

  @override
  String deckCount(int count) => 'Deck ($count)';

  @override
  String get discard => 'Discard';

  @override
  String get yourTurn => 'Your Turn';

  @override
  String get swap => 'Swap';

  @override
  String get callScrew => 'Call Screw';

  @override
  String get peek => 'PEEK';

  @override
  String get spy => 'SPY';

  @override
  String get blindSwap => 'BLIND SWAP';

  @override
  String get lookSwap => 'LOOK & SWAP';

  @override
  String get skipPower => 'Skip Power';

  @override
  String get confirmSwap => 'Confirm Swap';

  @override
  String get chooseCards => 'Choose two cards';

  @override
  String get rulesTitle => 'Rules & Card Guide';

  @override
  String get howToPlay => 'How to Play';

  @override
  String get dealPeekTitle => 'Deal & Initial Peek';

  @override
  String get dealPeekBody =>
      'Each player gets four face-down cards and may privately peek at two for three seconds. One card starts the discard pile.';

  @override
  String get drawSwapTitle => 'Draw, Swap, or Trigger Power';

  @override
  String get drawSwapBody =>
      'Draw from the draw pile or take the top discard. A discard-pile card must be swapped into your hand. Only discarding a card drawn from the draw pile activates its power.';

  @override
  String get screwTitle => 'Call Screw';

  @override
  String get screwBody =>
      'Call Screw before drawing when you think you hold the lowest total. Every other player gets exactly one final turn, then all hands are revealed.';

  @override
  String get cardReference => 'All Cards & Powers';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get tableLanguage => 'Table Language';

  @override
  String get audioHaptics => 'Audio & Haptics';

  @override
  String get soundEffects => 'Sound Effects';

  @override
  String get ambientMusic => 'Ambient Lounge';

  @override
  String get cardHaptics => 'Card Haptics';

  @override
  String get tableFelt => 'Table Felt';

  @override
  String get emeraldClassic => 'Emerald Classic';

  @override
  String get aboutScrew => 'About SCREW';

  @override
  String get authNotice =>
      'Google sign-in is disabled until OAuth credentials and server-side account linking are configured. Guest accounts work now.';

  @override
  String get home => 'Home';

  @override
  String get modeSetup => 'Mode Setup';

  @override
  String get onlineRooms => 'Online Rooms';

  @override
  String get paused => 'Paused';

  @override
  String get cancel => 'Cancel';

  @override
  String get resume => 'Resume';

  @override
  String get leave => 'Leave Game';

  @override
  String get results => 'Round Results';

  @override
  String get matchResults => 'Match Results';

  @override
  String get reconnecting => 'Reconnecting…';

  @override
  String get errorTitle => 'Something went wrong';

  @override
  String get empty => 'Nothing here yet';

  @override
  String get profile => 'Profile';

  @override
  String get splash => 'Shuffling the deck…';

  @override
  String get rules => 'Rules';

  @override
  String get settings => 'Settings';

  @override
  String get soundOn => 'On';

  @override
  String get soundOff => 'Off';

  @override
  String get roundScore => 'Round score';

  @override
  String get yourCards => 'Your cards';

  @override
  String get players => 'Players';

  @override
  String get drawPile => 'Draw pile';

  @override
  String get back => 'Back';

  @override
  String get close => 'Close';

  @override
  String get designRefMissing =>
      'The Stitch screen reference for this page has not been provided yet.';

  @override
  String get playerLayla => 'Layla';

  @override
  String get playerOmar => 'Omar';

  @override
  String get playerNora => 'Nora';

  @override
  String get playerKarim => 'Karim';

  @override
  String get wildCard => 'WILD';

  @override
  String get penaltyCard => 'PENALTY';

  @override
  String get wildPoints => '0 pts';

  @override
  String get penaltyPoints => '+15 pts';

  @override
  String get tablePreviewNotice =>
      'Table controls are a visual preview; gameplay wiring is Step 3.';

  @override
  String get languageShortArabic => 'عربي';

  @override
  String get versionLabel => 'Version 1.0';

  @override
  String get scoringTitle => 'Scoring';

  @override
  String get scoringBody =>
      'At reveal, each player tied for the lowest hand total scores zero and every other player scores their hand total. If some other player is strictly lower than the Screw caller, the caller\'s total is doubled; a tie for lowest does not apply this penalty. The match winner has the lowest cumulative score.';

  @override
  String get playersLabel => 'Players';

  @override
  String get difficultyLabel => 'Bot difficulty';

  @override
  String get roundsLabel => 'Rounds';

  @override
  String get turnTimerLabel => 'Turn timer';

  @override
  String get timerOffLabel => 'Off';

  @override
  String get seconds30Label => '30 seconds';

  @override
  String get seconds60Label => '60 seconds';

  @override
  String get easyLabel => 'Easy';

  @override
  String get mediumLabel => 'Medium';

  @override
  String get hardLabel => 'Hard';

  @override
  String get startGame => 'Start Game';

  @override
  String get initialPeekPrompt =>
      'Choose two cards to peek at for three seconds. Remember them when they turn back.';

  @override
  String get confirmPeek => 'Peek at selected cards';

  @override
  String get selectTwoCards => 'Select exactly two cards';

  @override
  String get drawFromPile => 'Draw';

  @override
  String get takeDiscard => 'Take discard';

  @override
  String get discardDrawn => 'Discard drawn card';

  @override
  String get tapToSwap => 'Tap one of your four cards to swap';

  @override
  String get botThinking => 'Thinking…';

  @override
  String get roundFinished => 'Round complete';

  @override
  String get matchFinished => 'Match complete';

  @override
  String get continueLabel => 'Continue';

  @override
  String get playAgain => 'Play Again';

  @override
  String get scoreLabel => 'Score';

  @override
  String get awardedPoints => 'Round points';

  @override
  String get rawScore => 'Hand total';

  @override
  String get eventDraw => 'drew a card';

  @override
  String get eventTakeDiscard => 'took the discard';

  @override
  String get eventSwap => 'swapped a card';

  @override
  String get eventDiscard => 'discarded a card';

  @override
  String get eventScrew => 'called Screw';

  @override
  String get eventPower => 'used a power';

  @override
  String get eventRound => 'round finished';

  @override
  String get discardMustSwap =>
      'A discard-pile card must be swapped into your hand.';

  @override
  String get passDevice => 'Pass the device to the next player';

  @override
  String get readyLabel => 'I’m ready';

  @override
  String get playBotsTitle => 'Play vs Bots';

  @override
  String get gameOver => 'The match is over';

  @override
  String get backToHome => 'Back to Home';

  @override
  String get botOne => 'Dealer Bot';

  @override
  String get botTwo => 'Card Shark';

  @override
  String get botThree => 'The Strategist';

  @override
  String get youLabel => 'You';

  @override
  String get eventRoundStart => 'started the round';

  @override
  String get playerOneSeat => 'Player One';

  @override
  String get playerTwoSeat => 'Player Two';

  @override
  String get playerThreeSeat => 'Player Three';

  @override
  String get playerFourSeat => 'Player Four';

  @override
  String get onlineNotAvailable =>
      'Online rooms are not connected to a backend yet. Play locally against bots or choose Pass & Play.';
  @override
  String get muteEffects => 'Mute effects';

  @override
  String get kaabModeEveryPlayer => 'MODE A · EVERY PLAYER';

  @override
  String get kaabModeOwnTwo => 'MODE B · YOUR TWO';

  @override
  String get powerHintTakeGive => 'TAKE & GIVE · choose your card, then an opponent card';

  @override
  String get powerHintKaabMode => 'Choose exactly one KAAB DAYR mode';

  @override
  String get powerHintKaabDayr => 'KAAB DAYR · inspect the selected cards';

  @override
  String get powerHintKhud => 'خُد · choose your card, then choose another player';

  @override
  String get powerHintBasra => 'Basra · choose one card to remove from your hand';

  @override
  String get basraPower => 'BASRA';

  @override
  String get roomInvitation => 'Room invitation';

  @override
  String joinRoomPrompt(String code) => 'Join room ${code}?';

  @override
  String get later => 'Later';

  @override
  String get newFriendRequest => 'New friend request received';

  @override
  String get friendListUpdated => 'Friend list updated';

  @override
  String get noMatchingPlayer => 'No matching username or friend code.';

  @override
  String get notYourTurnMsg => 'It is not your turn.';

  @override
  String get roomNotFoundMsg => 'Room code not found.';

  @override
  String get roomFullOrStartedMsg => 'This room is full or already started.';

  @override
  String get playersNotReadyMsg => 'Every seated player must be ready.';

  @override
  String get hostOnlyMsg => 'Only the host can do that.';

  @override
  String get chooseValidDistinctMsg => 'Choose valid, distinct cards.';

  @override
  String get cannotConnectNotice => 'Cannot connect to the SCREW server. Set SCREW_SERVER_URL to its HTTPS/WSS address.';

  @override
  String get connectingToGameServer => 'Connecting to game server…';

  @override
  String get tabRooms => 'Rooms';

  @override
  String get tabFriends => 'Friends';

  @override
  String get onlinePlayNotice => 'Online play uses the configured server. Share the six-character room code with friends.';

  @override
  String get roomCodeLabel => 'Room code';

  @override
  String get connectingToServer => 'Connecting to the configured SCREW server…';

  @override
  String seatsCount(int count, int capacity) => '${count}/${capacity} seats';

  @override
  String get startMatch => 'Start match';

  @override
  String invitePlayer(String name) => 'Invite ${name}';

  @override
  String get leaveRoom => 'Leave room';

  @override
  String get searchPlayersHint => 'Search @username or friend code';

  @override
  String get searchPlayers => 'Search players';

  @override
  String get addFriend => 'Add';

  @override
  String get friendRequestSent => 'Friend request sent.';

  @override
  String get playerOnline => 'Online';

  @override
  String get playerOffline => 'Offline';

  @override
  String get friendRequestsTitle => 'Friend requests';

  @override
  String get guestIdentityNotice => 'Guest identity and friend code are stored by the configured server. Keep your friend code private to people you want to add.';

  @override
  String get displayNameLabel => 'Display name';

  @override
  String get saveLabel => 'Save';

  @override
  String roomBadge(String code) => 'ROOM ${code}';

  @override
  String roundBadge(int round, int rounds) => 'R${round}/${rounds}';

  @override
  String secondsBadge(int seconds) => '${seconds}s';

  @override
  String playerCardSemantics(int index) => 'Player card ${index}';

  @override
  String friendCodeLabel(String code) => 'Friend code ${code}';

  @override
  String kaabProgress(int done, int required) => 'Inspected ${done} of ${required}';

  @override
  String get activityTitle => 'Game activity';

}

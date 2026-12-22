import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import '../../config/deck.dart';
import '../../config/powers.dart';
import '../../config/rules.dart';
import '../../engine/game_engine.dart';
import '../../engine/match_engine.dart';
import '../../engine/player_view.dart';

/// Presentation/session state layered over the single authoritative pure-Dart engine.
enum SessionMode { bots, passAndPlay }

enum BotLevel { easy, medium, hard }

enum SessionPhase {
  initialPeek,
  initialPeekReveal,
  playing,
  drawnCard,
  powerPeek,
  powerPeekReveal,
  powerSpyTarget,
  powerSpyReveal,
  powerTakeAndGive,
  powerLookTarget,
  powerLookDecision,
  powerKaabMode,
  powerKaabDayr,
  powerKhud,
  powerBasra,
  botThinking,
  passCover,
  roundResults,
  matchResults,
}

enum GameEventType {
  roundStart,
  draw,
  takeDiscard,
  swap,
  discard,
  screw,
  power,
  roundComplete
}

class GameEvent {
  const GameEvent(this.playerIndex, this.type);
  final int playerIndex;
  final GameEventType type;
}

class GameSessionController extends ChangeNotifier {
  GameSessionController({
    required this.mode,
    required this.totalPlayers,
    required this.rounds,
    required this.seed,
    this.botLevel = BotLevel.medium,
    this.turnTimer = TurnTimer.off,
    this.thinkDelayMin = botThinkMin,
    this.thinkDelayMax = botThinkMax,
    this.peekDurationOverride,
    this.turnDurationOverride,
  })  : _random = Random(seed),
        humanPlayerCount = mode == SessionMode.bots ? 1 : totalPlayers {
    if (totalPlayers < 2 || totalPlayers > 4)
      throw ArgumentError('SCREW requires 2–4 players');
    if (mode == SessionMode.bots && totalPlayers < 2)
      throw ArgumentError('At least one bot is required');
    final ids = List<String>.generate(totalPlayers, (i) => 'seat-$i');
    match = MatchEngine(seed: seed, playerIds: ids, rounds: rounds);
    _known = List.generate(
        totalPlayers,
        (player) =>
            List<GameCard?>.filled(match.game.hands[player].length, null));
    _botObservations = _newObservationMatrix();
    _prepareRoundKnowledge();
  }

  final SessionMode mode;
  final int totalPlayers;
  final int humanPlayerCount;
  final int rounds;
  final int seed;
  final BotLevel botLevel;
  final TurnTimer turnTimer;
  final Duration thinkDelayMin;
  final Duration thinkDelayMax;
  final Duration? peekDurationOverride;
  final Duration? turnDurationOverride;
  final Random _random;
  late MatchEngine match;
  late List<List<GameCard?>> _known;
  late List<List<List<GameCard?>>> _botObservations;
  final Set<String> _seenDiscards = {};
  int _lastDrawCount = 0;
  final List<GameEvent> _events = [];
  final Set<int> selectedPeekSlots = {};
  int? selectedBasraSlot;
  final Set<int> visibleOwnSlots = {};
  final Set<int> selectedSpySlots = {};
  (int player, int slot)? firstBlindTarget;
  int? selectedOpponent;
  int? selectedOpponentSlot;
  GameCard? privateRevealCard;
  GameCard? pendingLookCard;
  int? pendingLookOpponent;
  int? pendingLookOpponentSlot;
  int? pendingLookOwnSlot;
  List<int>? lastRoundRawScores;
  List<int>? lastRoundAwards;
  List<List<GameCard>>? lastRoundHands;
  List<GameCard>? lastRoundDrawPile;
  List<GameCard>? lastRoundDiscardPile;
  List<GameCard>? lastRoundRemovedCards;
  SessionPhase phase = SessionPhase.initialPeek;
  bool _botLoopRunning = false;
  bool _disposed = false;
  Timer? _peekTimer;
  Timer? _turnTimer;
  DateTime? _turnDeadline;
  int? remainingSeconds;
  bool timerExpired = false;

  GameEngine get game => match.game;
  bool get matchComplete => match.complete;
  List<int> get cumulativeScores => List.unmodifiable(match.scores);
  List<GameEvent> get events => List.unmodifiable(_events);
  bool get hasPendingCard => game.pendingCard != null;
  GameCard? get pendingCard => game.pendingCard;
  bool get canDiscardPending => game.pendingCard != null && !game.mustSwap;
  int _initialPeekPlayer = 0;
  int? coverTargetPlayer;
  bool _coverIsForPeek = false;
  int get currentPlayer => phase == SessionPhase.initialPeek ||
          phase == SessionPhase.initialPeekReveal
      ? _initialPeekPlayer
      : game.currentPlayer;
  int get handOwner => mode == SessionMode.passAndPlay ? currentPlayer : 0;
  bool get isHumanTurn => mode == SessionMode.passAndPlay || currentPlayer == 0;
  bool get isActive =>
      phase != SessionPhase.roundResults && phase != SessionPhase.matchResults;

  List<String> get playerIds => game.playerIds;
  bool isHumanPlayer(int player) =>
      mode == SessionMode.passAndPlay || player == 0;
  bool isCardVisibleForCurrentHuman(int player, int slot) {
    if (phase == SessionPhase.initialPeekReveal)
      return player == _initialPeekPlayer && visibleOwnSlots.contains(slot);
    return player == currentPlayer && visibleOwnSlots.contains(slot);
  }

  void _prepareRoundKnowledge() {
    _seenDiscards
      ..clear()
      ..add(game.topDiscard!.id);
    _lastDrawCount = game.drawPile.length;
    _initialPeekPlayer = 0;
    _botObservations = _newObservationMatrix();
    coverTargetPlayer = null;
    _coverIsForPeek = false;
    selectedPeekSlots.clear();
    visibleOwnSlots.clear();
    for (var player = 0; player < totalPlayers; player++) {
      _known[player] = List<GameCard?>.filled(game.hands[player].length, null);
      if (mode == SessionMode.bots && player > 0) {
        final positions =
            List<int>.generate(game.hands[player].length, (i) => i)
              ..shuffle(_random);
        final hand = game.hands[player];
        for (final slot in positions.take(2)) {
          _known[player][slot] = hand[slot];
        }
      }
    }
    phase = SessionPhase.initialPeek;
    _addEvent(0, GameEventType.roundStart);
  }

  void selectInitialPeek(int slot) {
    _ensurePhase(SessionPhase.initialPeek);
    _checkSlot(slot);
    if (selectedPeekSlots.contains(slot)) {
      selectedPeekSlots.remove(slot);
    } else if (selectedPeekSlots.length < 2) {
      selectedPeekSlots.add(slot);
    }
    notifyListeners();
  }

  Future<void> revealInitialPeek() async {
    _ensurePhase(SessionPhase.initialPeek);
    if (selectedPeekSlots.length != 2)
      throw StateError('Select exactly two cards to peek');
    final player = currentPlayer;
    final hand = game.hands[player];
    for (final slot in selectedPeekSlots) {
      _known[player][slot] = hand[slot];
      visibleOwnSlots.add(slot);
    }
    phase = SessionPhase.initialPeekReveal;
    notifyListeners();
    await Future<void>.delayed(peekDurationOverride ?? peekDuration);
    if (_disposed || phase != SessionPhase.initialPeekReveal) return;
    visibleOwnSlots.clear();
    selectedPeekSlots.clear();
    if (mode == SessionMode.passAndPlay &&
        _initialPeekPlayer < totalPlayers - 1) {
      coverTargetPlayer = _initialPeekPlayer + 1;
      _coverIsForPeek = true;
      phase = SessionPhase.passCover;
      notifyListeners();
      return;
    }
    phase = SessionPhase.playing;
    notifyListeners();
    _dispatchNextTurn();
  }

  PlayerView viewFor(int playerIndex) => game.playerView(
        playerIndex,
        ownKnownCards: _known[playerIndex],
        cumulativeScores: match.scores,
      );

  void drawFromPile() {
    _ensureHumanPlaying();
    final actor = currentPlayer;
    final card = game.drawFromPile();
    // Publish the revealed pending card before notifying listeners; otherwise the
    // table rebuilds with stale/null presentation and appears not to respond.
    _pendingDrawRevealed = card;
    phase = SessionPhase.drawnCard;
    _addEvent(actor, GameEventType.draw);
    notifyListeners();
  }

  void takeDiscard() {
    _ensureHumanPlaying();
    final card = game.takeDiscard();
    _pendingDrawRevealed = card;
    phase = SessionPhase.drawnCard;
    _addEvent(currentPlayer, GameEventType.takeDiscard);
    notifyListeners();
  }

  GameCard? get pendingDrawRevealed => _pendingDrawRevealed;
  GameCard? _pendingDrawRevealed;

  void swapDrawnInto(int handSlot) {
    _ensurePhase(SessionPhase.drawnCard);
    _checkSlot(handSlot);
    final actingPlayer = currentPlayer;
    final incoming = game.pendingCard!;
    final replaced = game.swap(handSlot);
    _invalidateObservations(actingPlayer, handSlot);
    _known[actingPlayer][handSlot] = incoming;
    if (mode == SessionMode.passAndPlay) _known[actingPlayer][handSlot] = null;
    _trackDiscards();
    _pendingDrawRevealed = null;
    _addEvent(actingPlayer, GameEventType.swap);
    _afterAction();
    assert(game.discardPile.contains(replaced) || game.roundComplete);
  }

  void discardDrawnCard() {
    _ensurePhase(SessionPhase.drawnCard);
    if (!canDiscardPending)
      throw StateError('Discard-pile cards must be swapped into the hand');
    final actor = currentPlayer;
    final power = game.discardDrawn();
    _pendingDrawRevealed = null;
    _trackDiscards();
    _addEvent(actor, GameEventType.discard);
    if (power == null) {
      _afterAction();
      return;
    }
    _addEvent(actor, GameEventType.power);
    phase = switch (power) {
      Power.peek => SessionPhase.powerPeek,
      Power.spy => SessionPhase.powerSpyTarget,
      Power.khud => SessionPhase.powerKhud,
      Power.lookAndSwap => SessionPhase.powerLookTarget,
      Power.takeAndGive => SessionPhase.powerTakeAndGive,
      Power.kaabDayr => SessionPhase.powerKaabMode,
      Power.basra => SessionPhase.powerBasra,
    };
    notifyListeners();
  }

  void callScrew() {
    _ensureHumanPlaying();
    if (game.pendingCard != null) throw StateError('Call Screw before drawing');
    final actor = currentPlayer;
    game.callScrew();
    _addEvent(actor, GameEventType.screw);
    _cancelTurnTimer();
    _afterAction();
  }

  void chooseOwnPeek(int slot) {
    _ensurePhase(SessionPhase.powerPeek);
    final card = game.peekOwn(slot);
    _known[currentPlayer][slot] = card;
    visibleOwnSlots
      ..clear()
      ..add(slot);
    privateRevealCard = card;
    phase = SessionPhase.powerPeekReveal;
    notifyListeners();
    _peekTimer?.cancel();
    _peekTimer = Timer(peekDurationOverride ?? peekDuration, () {
      if (_disposed || phase != SessionPhase.powerPeekReveal) return;
      visibleOwnSlots.clear();
      privateRevealCard = null;
      game.skipPower();
      _afterAction();
    });
  }

  void chooseSpyTarget(int opponent, int slot) {
    _ensurePhase(SessionPhase.powerSpyTarget);
    _checkOpponent(opponent);
    _checkPlayerSlot(opponent, slot);
    final actor = currentPlayer;
    final card = game.spy(opponent, slot);
    _botObservations[actor][opponent][slot] = card;
    selectedOpponent = opponent;
    selectedOpponentSlot = slot;
    privateRevealCard = card;
    phase = SessionPhase.powerSpyReveal;
    notifyListeners();
    _peekTimer?.cancel();
    _peekTimer = Timer(peekDurationOverride ?? peekDuration, () {
      if (_disposed || phase != SessionPhase.powerSpyReveal) return;
      privateRevealCard = null;
      selectedOpponent = null;
      selectedOpponentSlot = null;
      game.skipPower();
      _afterAction();
    });
  }

  void selectBlindSwapTarget(int player, int slot) {
    _ensurePhase(SessionPhase.powerTakeAndGive);
    _checkPlayer(player);
    _checkPlayerSlot(player, slot);
    if (firstBlindTarget == null && player != currentPlayer) {
      throw StateError('Choose one of your own cards first');
    }
    if (firstBlindTarget != null && player == currentPlayer) {
      throw StateError('Choose a card belonging to another player');
    }
    if (firstBlindTarget == null) {
      firstBlindTarget = (player, slot);
      notifyListeners();
      return;
    }
    final first = firstBlindTarget!;
    final actor = currentPlayer;
    game.takeAndGive(first.$2, player, slot);
    _invalidateObservations(first.$1, first.$2);
    _invalidateObservations(player, slot);
    _known[first.$1][first.$2] = null;
    _known[player][slot] = null;
    firstBlindTarget = null;
    _trackDiscards();
    _addEvent(actor, GameEventType.power);
    _afterAction();
  }

  final Set<int> _kaabSeenSlots = {};
  final Set<int> _kaabSeenPlayers = {};
  int? selectedKhudSlot;
  KaabDayrMode? selectedKaabMode;

  /// Every (player, slot) inspected by the in-progress KAAB DAYR, kept for
  /// the whole power so all selections stay visibly marked until it
  /// resolves. (Previously only the latest pick stayed visible, so KAAB
  /// DAYR looked like it allowed only one card.)
  final Set<(int, int)> kaabInspectedCards = {};

  int get kaabInspectedCount => selectedKaabMode == KaabDayrMode.ownTwo
      ? _kaabSeenSlots.length
      : _kaabSeenPlayers.length;
  int get kaabRequiredCount =>
      selectedKaabMode == KaabDayrMode.ownTwo ? 2 : totalPlayers;

  void selectKaabDayrMode(KaabDayrMode mode) {
    _ensurePhase(SessionPhase.powerKaabMode);
    game.startKaabDayr(mode);
    selectedKaabMode = mode;
    kaabInspectedCards.clear();
    _kaabSeenSlots.clear();
    _kaabSeenPlayers.clear();
    phase = SessionPhase.powerKaabDayr;
    notifyListeners();
  }

  void chooseKaabDayrCard(int player, int slot) {
    _ensurePhase(SessionPhase.powerKaabDayr);
    final mode = selectedKaabMode;
    if (mode == null) throw StateError('Choose a KAAB DAYR mode first');
    if (mode == KaabDayrMode.ownTwo && player != currentPlayer) {
      throw ArgumentError('Own-two mode inspects only your hand');
    }
    if (mode == KaabDayrMode.everyPlayer &&
        _kaabSeenPlayers.contains(player)) {
      throw StateError('Choose one card from each player only');
    }
    if (player == currentPlayer) {
      _checkSlot(slot);
    } else {
      _checkPlayer(player);
      if (slot < 0 || slot >= game.hands[player].length) {
        throw RangeError.range(slot, 0, game.hands[player].length - 1);
      }
    }
    final card = game.kaabDayrPeek(player, slot);
    kaabInspectedCards.add((player, slot));
    if (player == currentPlayer) {
      _known[player][slot] = card;
      // Selections accumulate: earlier inspected own cards stay face-up
      // until KAAB DAYR resolves at the required count.
      visibleOwnSlots.add(slot);
      _kaabSeenSlots.add(slot);
      _kaabSeenPlayers.add(player);
    } else {
      _botObservations[currentPlayer][player][slot] = card;
      selectedOpponent = player;
      selectedOpponentSlot = slot;
      _kaabSeenPlayers.add(player);
    }
    privateRevealCard = card;
    final required = mode == KaabDayrMode.ownTwo ? 2 : totalPlayers;
    final inspected = mode == KaabDayrMode.ownTwo
        ? _kaabSeenSlots.length
        : _kaabSeenPlayers.length;
    if (inspected == required) {
      kaabInspectedCards.clear();
      _kaabSeenSlots.clear();
      _kaabSeenPlayers.clear();
      visibleOwnSlots.clear();
      selectedOpponent = null;
      selectedOpponentSlot = null;
      privateRevealCard = null;
      selectedKaabMode = null;
      game.resolveKaabDayr();
      _afterAction();
    } else {
      notifyListeners();
    }
  }

  void selectKhudCard(int slot) {
    _ensurePhase(SessionPhase.powerKhud);
    _checkSlot(slot);
    selectedKhudSlot = slot;
    notifyListeners();
  }

  void giveSelectedKhudCardTo(int receiver) {
    _ensurePhase(SessionPhase.powerKhud);
    final slot = selectedKhudSlot;
    if (slot == null) throw StateError('Select your card first');
    _checkPlayer(receiver);
    if (receiver == currentPlayer) {
      throw ArgumentError('خُد requires another player');
    }
    final actor = currentPlayer;
    game.khudTransfer(slot, receiver);
    _known[actor] = List<GameCard?>.of(_known[actor])..removeAt(slot);
    _known[receiver] = List<GameCard?>.of(_known[receiver])..add(null);
    for (var observer = 0; observer < totalPlayers; observer++) {
      final actorView = List<GameCard?>.of(_botObservations[observer][actor]);
      if (slot < actorView.length) actorView.removeAt(slot);
      _botObservations[observer][actor] = actorView;
      _botObservations[observer][receiver] =
          List<GameCard?>.of(_botObservations[observer][receiver])..add(null);
    }
    selectedKhudSlot = null;
    _trackDiscards();
    _addEvent(actor, GameEventType.power);
    _afterAction();
  }

  void selectBasraAttemptCard(int slot) {
    _ensureHumanPlaying();
    _checkSlot(slot);
    selectedBasraSlot = slot;
    notifyListeners();
  }

  bool attemptSelectedBasra() {
    final slot = selectedBasraSlot;
    if (slot == null) throw StateError('Select a card for Basra first');
    final success = attemptBasra(slot);
    selectedBasraSlot = null;
    return success;
  }

  bool attemptBasra(int slot) {
    _ensureHumanPlaying();
    _checkSlot(slot);
    final actor = currentPlayer;
    final tableCard = game.topDiscard;
    if (tableCard == null)
      throw StateError('Basra is unavailable while the table is empty');
    final success = game.attemptBasra(slot);
    if (success) {
      _known[actor] = List<GameCard?>.of(_known[actor])..removeAt(slot);
      for (var observer = 0; observer < _botObservations.length; observer++) {
        _botObservations[observer]
            [actor] = List<GameCard?>.of(_botObservations[observer][actor])
          ..removeAt(slot);
      }
    } else {
      _known[actor] = List<GameCard?>.of(_known[actor])..insert(0, tableCard);
      for (var observer = 0; observer < _botObservations.length; observer++) {
        _botObservations[observer]
            [actor] = List<GameCard?>.of(_botObservations[observer][actor])
          ..insert(0, tableCard);
      }
    }
    _trackDiscards();
    _addEvent(actor, GameEventType.power);
    _afterAction();
    return success;
  }

  void chooseBasraCard(int slot) {
    _ensurePhase(SessionPhase.powerBasra);
    _checkSlot(slot);
    final actor = currentPlayer;
    game.resolveBasra(slot);
    _known[actor] = List<GameCard?>.of(_known[actor])..removeAt(slot);
    for (var observer = 0; observer < _botObservations.length; observer++) {
      _botObservations[observer][actor] =
          List<GameCard?>.of(_botObservations[observer][actor])..removeAt(slot);
    }
    _trackDiscards();
    _addEvent(actor, GameEventType.power);
    _afterAction();
  }

  void chooseLookSwapTarget(int opponent, int slot) {
    _ensurePhase(SessionPhase.powerLookTarget);
    _checkOpponent(opponent);
    _checkPlayerSlot(opponent, slot);
    pendingLookOpponent = opponent;
    pendingLookOpponentSlot = slot;
    pendingLookCard = game.lookAndSwapPeek(opponent, slot);
    privateRevealCard = pendingLookCard;
    phase = SessionPhase.powerLookDecision;
    notifyListeners();
  }

  void confirmLookAndSwap(int ownSlot) {
    _ensurePhase(SessionPhase.powerLookDecision);
    _checkSlot(ownSlot);
    final actor = currentPlayer;
    final opponent = pendingLookOpponent!;
    final opponentSlot = pendingLookOpponentSlot!;
    final cardGoingToOwnHand = pendingLookCard!;
    final cardGoingToOpponent = game.hands[actor][ownSlot];
    game.lookAndSwap(opponent, opponentSlot, ownSlot);
    _invalidateObservations(actor, ownSlot);
    _invalidateObservations(opponent, opponentSlot);
    _known[actor][ownSlot] = cardGoingToOwnHand;
    _known[opponent][opponentSlot] = null;
    _clearLookState();
    _addEvent(actor, GameEventType.power);
    _afterAction();
    // Keep the moved-from card's id observable to tests/logging without revealing it publicly.
    assert(cardGoingToOpponent.id.isNotEmpty);
  }

  void skipCurrentPower() {
    if (game.pendingPower == null) throw StateError('No power is active');
    _peekTimer?.cancel();
    visibleOwnSlots.clear();
    privateRevealCard = null;
    selectedOpponent = null;
    selectedOpponentSlot = null;
    firstBlindTarget = null;
    kaabInspectedCards.clear();
    _kaabSeenSlots.clear();
    _clearLookState();
    game.skipPower();
    _afterAction();
  }

  void readyFromPassCover() {
    _ensurePhase(SessionPhase.passCover);
    if (_coverIsForPeek) {
      _initialPeekPlayer = coverTargetPlayer!;
      coverTargetPlayer = null;
      _coverIsForPeek = false;
      selectedPeekSlots.clear();
      phase = SessionPhase.initialPeek;
    } else {
      coverTargetPlayer = null;
      phase = SessionPhase.playing;
      _configureTurnTimer();
    }
    notifyListeners();
  }

  void continueAfterRound() {
    _ensurePhase(SessionPhase.roundResults);
    if (match.complete) {
      phase = SessionPhase.matchResults;
      notifyListeners();
      return;
    }
    _trackDiscards();
    _prepareRoundKnowledge();
    notifyListeners();
  }

  void restartMatch() {
    _peekTimer?.cancel();
    _cancelTurnTimer();
    match = MatchEngine(
        seed: seed,
        playerIds: List<String>.generate(totalPlayers, (i) => 'seat-$i'),
        rounds: rounds);
    _known = List.generate(
        totalPlayers,
        (player) =>
            List<GameCard?>.filled(match.game.hands[player].length, null));
    _botObservations = _newObservationMatrix();
    _seenDiscards
      ..clear()
      ..add(match.game.topDiscard!.id);
    _events.clear();
    lastRoundRawScores = null;
    lastRoundAwards = null;
    lastRoundHands = null;
    lastRoundDrawPile = null;
    lastRoundDiscardPile = null;
    lastRoundRemovedCards = null;
    _prepareRoundKnowledge();
    notifyListeners();
  }

  void _resolveBotPower(Power power, int actor) {
    final g = game;
    switch (power) {
      case Power.peek:
        final slots = List<int>.generate(g.hands[actor].length, (i) => i)
          ..shuffle(_random);
        final slot = slots.firstWhere((i) => _known[actor][i] == null,
            orElse: () => slots.first);
        _known[actor][slot] = g.peekOwn(slot);
        g.skipPower();
      case Power.spy:
        final opponents = List<int>.generate(totalPlayers, (i) => i)
            .where((i) => i != actor)
            .toList()
          ..shuffle(_random);
        final target = opponents.first;
        final slot = _random.nextInt(g.hands[target].length);
        _botObservations[actor][target][slot] = g.spy(target, slot);
        g.skipPower();
      case Power.khud:
        final ownSlot = _highestEstimatedSlot(actor);
        var receiver = (actor + 1) % totalPlayers;
        var receiverTotal = -1;
        for (var candidate = 0; candidate < totalPlayers; candidate++) {
          if (candidate == actor) continue;
          final total = _botObservations[actor][candidate].fold<int>(
              0, (sum, card) => sum + (card?.value ?? _estimatedUnknownCardValue(actor)));
          if (total > receiverTotal) {
            receiverTotal = total;
            receiver = candidate;
          }
        }
        g.khudTransfer(ownSlot, receiver);
        _known[actor] = List<GameCard?>.of(_known[actor])..removeAt(ownSlot);
        _known[receiver] = List<GameCard?>.of(_known[receiver])..add(null);
        for (var observer = 0; observer < totalPlayers; observer++) {
          if (ownSlot < _botObservations[observer][actor].length) {
            _botObservations[observer][actor].removeAt(ownSlot);
          }
          _botObservations[observer][receiver] =
              List<GameCard?>.of(_botObservations[observer][receiver])..add(null);
        }
      case Power.takeAndGive:
        final opponent =
            (actor + 1 + _random.nextInt(totalPlayers - 1)) % totalPlayers;
        final ownSlot = _random.nextInt(g.hands[actor].length);
        final theirSlot = _random.nextInt(g.hands[opponent].length);
        g.takeAndGive(ownSlot, opponent, theirSlot);
        _known[actor][ownSlot] = null;
        _known[opponent][theirSlot] = null;
      case Power.kaabDayr:
        final mode = totalPlayers > 2
            ? KaabDayrMode.everyPlayer
            : KaabDayrMode.ownTwo;
        g.startKaabDayr(mode);
        if (mode == KaabDayrMode.ownTwo) {
          final slots = List<int>.generate(g.hands[actor].length, (i) => i)
            ..shuffle(_random);
          for (final slot in slots.take(2)) {
            _known[actor][slot] = g.kaabDayrPeek(actor, slot);
          }
        } else {
          for (var player = 0; player < totalPlayers; player++) {
            final slot = _random.nextInt(g.hands[player].length);
            final card = g.kaabDayrPeek(player, slot);
            if (player == actor) {
              _known[player][slot] = card;
            } else {
              _botObservations[actor][player][slot] = card;
            }
          }
        }
        g.resolveKaabDayr();
      case Power.basra:
        final slot = _random.nextInt(g.hands[actor].length);
        g.resolveBasra(slot);
        _known[actor] = List<GameCard?>.of(_known[actor])..removeAt(slot);
        for (var observer = 0; observer < _botObservations.length; observer++) {
          _botObservations[observer]
              [actor] = List<GameCard?>.of(_botObservations[observer][actor])
            ..removeAt(slot);
        }
      case Power.lookAndSwap:
        final opponents = List<int>.generate(totalPlayers, (i) => i)
            .where((i) => i != actor)
            .toList()
          ..shuffle(_random);
        final target = opponents.first;
        final targetSlot = _random.nextInt(g.hands[target].length);
        final looked = g.lookAndSwapPeek(target, targetSlot);
        final ownSlot = _highestEstimatedSlot(actor);
        g.lookAndSwap(target, targetSlot, ownSlot);
        _invalidateObservations(actor, ownSlot);
        _invalidateObservations(target, targetSlot);
        _known[actor][ownSlot] = looked;
        _known[target][targetSlot] = null;
    }
  }

  void _runBotTurn() {
    final actor = currentPlayer;
    final g = game;
    if (_shouldCallScrew(actor)) {
      g.callScrew();
      _addEvent(actor, GameEventType.screw);
      return;
    }
    final table = g.topDiscard;
    if (table != null) {
      final matchingSlot = g.hands[actor]
          .indexWhere((card) => g.basraCardsMatch(card, table));
      if (matchingSlot >= 0) {
        g.attemptBasra(matchingSlot);
        _known[actor] = List<GameCard?>.of(_known[actor])
          ..removeAt(matchingSlot);
        for (var observer = 0; observer < _botObservations.length; observer++) {
          _botObservations[observer][actor] =
              List<GameCard?>.of(_botObservations[observer][actor])
                ..removeAt(matchingSlot);
        }
        _addEvent(actor, GameEventType.power);
        return;
      }
    }
    final slot = _highestEstimatedSlot(actor);
    final targetEstimate =
        _known[actor][slot]?.value ?? _estimatedUnknownCardValue(actor);
    final top = g.topDiscard;
    final takeDiscard = top != null &&
        (botLevel == BotLevel.easy
            ? top.value <= 5 && _random.nextBool()
            : top.value < targetEstimate);
    if (takeDiscard) {
      final incoming = g.takeDiscard();
      final replaced = g.swap(slot);
      _invalidateObservations(actor, slot);
      _known[actor][slot] = incoming;
      _seenDiscards.add(replaced.id);
      _addEvent(actor, GameEventType.takeDiscard);
      _addEvent(actor, GameEventType.swap);
      return;
    }

    final incoming = g.drawFromPile();
    final estimate =
        _known[actor][slot]?.value ?? _estimatedUnknownCardValue(actor);
    final usePower = incoming.hasPower && botLevel != BotLevel.easy;
    final swapIt = botLevel == BotLevel.easy
        ? incoming.value <= 5 ||
            (incoming.value <= estimate && _random.nextBool())
        : incoming.value < estimate && !usePower;
    if (swapIt) {
      final replaced = g.swap(slot);
      _invalidateObservations(actor, slot);
      _known[actor][slot] = incoming;
      _seenDiscards.add(replaced.id);
      _addEvent(actor, GameEventType.swap);
      return;
    }

    final power = g.discardDrawn();
    _seenDiscards.add(incoming.id);
    _addEvent(actor, GameEventType.discard);
    if (power != null) {
      _addEvent(actor, GameEventType.power);
      _resolveBotPower(power, actor);
    }
  }

  bool _shouldCallScrew(int actor) {
    if (botLevel == BotLevel.easy ||
        game.screwCaller != null ||
        game.pendingCard != null) return false;
    final estimate = List<int>.generate(game.hands[actor].length,
            (i) => _known[actor][i]?.value ?? _estimatedUnknownCardValue(actor))
        .fold<int>(0, (sum, value) => sum + value);
    final threshold = botLevel == BotLevel.medium ? 12 : 15;
    return estimate <= threshold;
  }

  int _highestEstimatedSlot(int player) {
    var best = 0;
    var bestValue = -1;
    for (var slot = 0; slot < game.hands[player].length; slot++) {
      final value =
          _known[player][slot]?.value ?? _estimatedUnknownCardValue(player);
      if (value > bestValue) {
        best = slot;
        bestValue = value;
      }
    }
    return best;
  }

  int _estimatedUnknownCardValue(int observer) {
    if (botLevel != BotLevel.hard) return 7;
    final knownIds = <String>{..._seenDiscards};
    for (final card in _known[observer]) {
      if (card != null) knownIds.add(card.id);
    }
    for (var player = 0; player < totalPlayers; player++) {
      for (final card in _botObservations[observer][player]) {
        if (card != null) knownIds.add(card.id);
      }
    }
    final unseen = deck.where((card) => !knownIds.contains(card.id)).toList();
    if (unseen.isEmpty) return 7;
    return (unseen.fold<int>(0, (sum, card) => sum + card.value) /
            unseen.length)
        .round();
  }

  void _afterAction() {
    selectedBasraSlot = null;
    _cancelTurnTimer();
    _trackDiscards();
    if (game.roundComplete) {
      _completeRound();
      return;
    }
    _dispatchNextTurn();
  }

  void _dispatchNextTurn() {
    if (_disposed) return;
    if (mode == SessionMode.passAndPlay &&
        phase != SessionPhase.initialPeek &&
        phase != SessionPhase.initialPeekReveal) {
      coverTargetPlayer = game.currentPlayer;
      _coverIsForPeek = false;
      phase = SessionPhase.passCover;
      notifyListeners();
      return;
    }
    if (mode == SessionMode.bots && currentPlayer != 0) {
      _startBotLoop();
      return;
    }
    phase = SessionPhase.playing;
    _configureTurnTimer();
    notifyListeners();
  }

  void _startBotLoop() {
    if (_botLoopRunning || _disposed) return;
    _botLoopRunning = true;
    unawaited(_botLoop());
  }

  Future<void> _botLoop() async {
    while (!_disposed &&
        !game.roundComplete &&
        mode == SessionMode.bots &&
        currentPlayer != 0) {
      phase = SessionPhase.botThinking;
      notifyListeners();
      final span =
          max(0, thinkDelayMax.inMilliseconds - thinkDelayMin.inMilliseconds);
      final delay = thinkDelayMin +
          Duration(milliseconds: span == 0 ? 0 : _random.nextInt(span + 1));
      if (delay > Duration.zero) await Future<void>.delayed(delay);
      if (_disposed || game.roundComplete || currentPlayer == 0) break;
      _runBotTurn();
      _trackDiscards();
    }
    _botLoopRunning = false;
    if (_disposed) return;
    if (game.roundComplete) {
      _completeRound();
    } else {
      phase = SessionPhase.playing;
      _configureTurnTimer();
      notifyListeners();
    }
  }

  void _completeRound() {
    _cancelTurnTimer();
    if (phase == SessionPhase.roundResults ||
        phase == SessionPhase.matchResults) return;
    lastRoundRawScores = List<int>.of(game.rawScores);
    lastRoundHands = game.hands
        .map((hand) => List<GameCard>.unmodifiable(hand))
        .toList(growable: false);
    lastRoundDrawPile = List<GameCard>.unmodifiable(game.drawPile);
    lastRoundDiscardPile = List<GameCard>.unmodifiable(game.discardPile);
    lastRoundRemovedCards = List<GameCard>.unmodifiable(game.removedCards);
    lastRoundAwards = List<int>.of(game.scoreRound());
    match.recordRound();
    phase = SessionPhase.roundResults;
    _addEvent(0, GameEventType.roundComplete);
    notifyListeners();
  }

  void _configureTurnTimer() {
    _cancelTurnTimer();
    if (turnTimer == TurnTimer.off ||
        !isHumanTurn ||
        phase != SessionPhase.playing) return;
    final duration = turnDurationOverride ??
        (turnTimer == TurnTimer.seconds30
            ? const Duration(seconds: 30)
            : const Duration(seconds: 60));
    _armHumanDeadline(duration, currentPlayer);
  }

  void _armHumanDeadline(Duration duration, int actor) {
    _turnDeadline = DateTime.now().add(duration);
    remainingSeconds = duration.inSeconds == 0 ? 1 : duration.inSeconds;
    final tick = duration < const Duration(seconds: 1)
        ? duration
        : const Duration(seconds: 1);
    _turnTimer = Timer.periodic(
        tick.isNegative || tick == Duration.zero
            ? const Duration(milliseconds: 1)
            : tick, (_) {
      if (_disposed || currentPlayer != actor || !isHumanTurn) {
        _cancelTurnTimer();
        return;
      }
      final left = _turnDeadline!.difference(DateTime.now()).inMilliseconds;
      remainingSeconds = left <= 0 ? 0 : (left / 1000).ceil();
      if (left > 0) {
        notifyListeners();
        return;
      }
      timerExpired = true;
      _cancelTurnTimer();
      if (phase == SessionPhase.playing &&
          game.pendingCard == null &&
          game.pendingPower == null) {
        final expiredActor = currentPlayer;
        game.autoPlayOnTimeout();
        _pendingDrawRevealed = null;
        _addEvent(expiredActor, GameEventType.discard);
        _afterAction();
      } else if (phase == SessionPhase.drawnCard && game.pendingCard != null) {
        final expiredActor = currentPlayer;
        if (game.mustSwap) {
          game.swap(0);
          _known[expiredActor][0] = null;
          _addEvent(expiredActor, GameEventType.swap);
        } else {
          final power = game.discardDrawn();
          _pendingDrawRevealed = null;
          _addEvent(expiredActor, GameEventType.discard);
          if (power != null) {
            _addEvent(expiredActor, GameEventType.power);
            game.skipPower();
          }
        }
        _pendingDrawRevealed = null;
        _afterAction();
      } else if (_isPowerPhase(phase) && game.pendingPower != null) {
        _resolvePowerTimeout();
      } else {
        _dispatchNextTurn();
      }
    });
    notifyListeners();
  }

  void _resolvePowerTimeout() {
    final actor = currentPlayer;
    // A forced resolution needs a card from the actor's hand. If Basra/خُد
    // emptied it, skip the power instead of throwing inside the timer.
    if (game.hands[actor].isEmpty &&
        game.pendingPower != null &&
        game.pendingPower != Power.peek &&
        game.pendingPower != Power.spy) {
      skipCurrentPower();
      return;
    }
    if (game.pendingPower == Power.takeAndGive &&
        game.hands[(actor + 1) % totalPlayers].isEmpty) {
      skipCurrentPower();
      return;
    }
    if (game.pendingPower == Power.kaabDayr) {
      final effectiveMode = selectedKaabMode ??
          (totalPlayers > 2 ? KaabDayrMode.everyPlayer : KaabDayrMode.ownTwo);
      final impossible = effectiveMode == KaabDayrMode.ownTwo
          ? game.hands[actor].length < 2
          : game.hands.any((hand) => hand.isEmpty);
      if (impossible) {
        skipCurrentPower();
        return;
      }
    }
    switch (game.pendingPower) {
      case Power.lookAndSwap:
        if (phase == SessionPhase.powerLookDecision &&
            pendingLookOpponent != null &&
            pendingLookOpponentSlot != null) {
          confirmLookAndSwap(_highestEstimatedSlot(actor));
        } else {
          skipCurrentPower();
        }
      case Power.kaabDayr:
        final mode = selectedKaabMode ??
            (totalPlayers > 2
                ? KaabDayrMode.everyPlayer
                : KaabDayrMode.ownTwo);
        if (selectedKaabMode == null) {
          game.startKaabDayr(mode);
          selectedKaabMode = mode;
        }
        if (mode == KaabDayrMode.ownTwo) {
          for (var slot = 0;
              _kaabSeenSlots.length < 2 && slot < game.hands[actor].length;
              slot++) {
            if (_kaabSeenSlots.contains(slot)) continue;
            _known[actor][slot] = game.kaabDayrPeek(actor, slot);
            kaabInspectedCards.add((actor, slot));
            _kaabSeenSlots.add(slot);
          }
        } else {
          for (var player = 0; player < totalPlayers; player++) {
            if (_kaabSeenPlayers.contains(player)) continue;
            final slot = 0;
            final card = game.kaabDayrPeek(player, slot);
            if (player == actor) {
              _known[player][slot] = card;
            } else {
              _botObservations[actor][player][slot] = card;
            }
            kaabInspectedCards.add((player, slot));
            _kaabSeenPlayers.add(player);
          }
        }
        visibleOwnSlots.clear();
        kaabInspectedCards.clear();
        selectedKaabMode = null;
        _kaabSeenSlots.clear();
        _kaabSeenPlayers.clear();
        privateRevealCard = null;
        game.resolveKaabDayr();
        _afterAction();
      case Power.basra:
        chooseBasraCard(0);
      case Power.khud:
        selectedKhudSlot ??= _highestEstimatedSlot(actor);
        giveSelectedKhudCardTo((actor + 1) % totalPlayers);
      case Power.takeAndGive:
        game.takeAndGive(0, (actor + 1) % totalPlayers, 0);
        _known[actor][0] = null;
        _known[(actor + 1) % totalPlayers][0] = null;
        firstBlindTarget = null;
        _afterAction();
      case Power.peek || Power.spy || null:
        skipCurrentPower();
    }
  }

  bool _isPowerPhase(SessionPhase value) =>
      value == SessionPhase.powerPeek ||
      value == SessionPhase.powerPeekReveal ||
      value == SessionPhase.powerSpyTarget ||
      value == SessionPhase.powerSpyReveal ||
      value == SessionPhase.powerTakeAndGive ||
      value == SessionPhase.powerLookTarget ||
      value == SessionPhase.powerLookDecision ||
      value == SessionPhase.powerKaabMode ||
      value == SessionPhase.powerKaabDayr ||
      value == SessionPhase.powerKhud ||
      value == SessionPhase.powerBasra;

  List<List<List<GameCard?>>> _newObservationMatrix() => List.generate(
      totalPlayers,
      (_) => List.generate(totalPlayers,
          (player) => List<GameCard?>.filled(game.hands[player].length, null)));
  void _invalidateObservations(int player, int slot) {
    for (final observer in _botObservations) {
      observer[player][slot] = null;
    }
  }

  void _cancelTurnTimer() {
    _turnTimer?.cancel();
    _turnTimer = null;
    _turnDeadline = null;
    remainingSeconds = null;
  }

  void _trackDiscards() {
    final drawCount = game.drawPile.length;
    if (drawCount > _lastDrawCount) {
      // Engine recycled the discard pile into the draw pile; those identities are
      // no longer known to be outside the deck.
      _seenDiscards.clear();
    }
    for (final card in game.discardPile) {
      _seenDiscards.add(card.id);
    }
    _lastDrawCount = drawCount;
  }

  void _addEvent(int player, GameEventType type) {
    _events.insert(0, GameEvent(player, type));
    if (_events.length > 8) _events.removeLast();
  }

  void _clearLookState() {
    pendingLookCard = null;
    pendingLookOpponent = null;
    pendingLookOpponentSlot = null;
    pendingLookOwnSlot = null;
    privateRevealCard = null;
  }

  void _ensureHumanPlaying() {
    if (phase != SessionPhase.playing ||
        !isHumanTurn ||
        game.pendingCard != null)
      throw StateError('Not ready for a human draw');
  }

  void _ensurePhase(SessionPhase expected) {
    if (phase != expected) throw StateError('Expected $expected, got $phase');
  }

  void _checkSlot(int slot) {
    final count = game.hands[currentPlayer].length;
    if (slot < 0 || slot >= count) throw RangeError.range(slot, 0, count - 1);
  }

  /// Slot validation against a specific player's hand (opponents may hold a
  /// different number of cards than the current player after Basra/خُد).
  void _checkPlayerSlot(int player, int slot) {
    _checkPlayer(player);
    final count = game.hands[player].length;
    if (slot < 0 || slot >= count) throw RangeError.range(slot, 0, count - 1);
  }

  void _checkPlayer(int player) {
    if (player < 0 || player >= totalPlayers)
      throw RangeError.range(player, 0, totalPlayers - 1);
  }

  void _checkOpponent(int player) {
    _checkPlayer(player);
    if (player == currentPlayer) throw ArgumentError('Choose an opponent');
  }

  @override
  void dispose() {
    _disposed = true;
    _peekTimer?.cancel();
    _cancelTurnTimer();
    super.dispose();
  }
}

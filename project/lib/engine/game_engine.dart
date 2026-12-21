import '../config/deck.dart';
import '../config/powers.dart';
import 'player_view.dart';

enum KaabDayrMode { everyPlayer, ownTwo }

/// A deterministic, UI/network-independent round engine. Callers own presentation,
/// persistence, and transport; hidden hands must not be serialized to opponents.
class GameEngine {
  GameEngine({required int seed, required List<String> playerIds})
      : _random = _SeededRandom(seed),
        playerIds = List.unmodifiable(playerIds) {
    if (playerIds.length < 2 || playerIds.length > 4)
      throw ArgumentError('SCREW requires 2–4 players');
    if (playerIds.toSet().length != playerIds.length)
      throw ArgumentError('Player ids must be unique');
    _startRound();
  }

  final List<String> playerIds;
  final _SeededRandom _random;

  /// Serializable authoritative snapshot for durable server recovery. This is
  /// deliberately internal-format data, not a client-facing view.
  Map<String, Object?> toJson() => {
        'playerIds': playerIds,
        'randomState': _random._state,
        'draw': _draw.map((c) => c.id).toList(),
        'discard': _discard.map((c) => c.id).toList(),
        'hands': _hands.map((h) => h.map((c) => c.id).toList()).toList(),
        'roundStarter': _roundStarter,
        'currentPlayer': currentPlayerIndex,
        'roundNumber': roundNumber,
        'turnsAfterScrew': _turnsAfterScrew,
        'screwCaller': screwCaller,
        'roundComplete': roundComplete,
        'pendingCard': pendingCard?.id,
        'pendingFromDraw': pendingFromDraw,
        'pendingPower': pendingPower?.name,
        'kaabDayrSlots': _kaabDayrSlots.toList(),
        'kaabDayrMode': pendingKaabDayrMode?.name,
        'removed': _removed.map((c) => c.id).toList(),
        'lookTargetInspected': _lookTargetInspected,
      };

  factory GameEngine.fromJson(Map<String, dynamic> json) {
    final engine = GameEngine(
      seed: json['randomState'] as int,
      playerIds: (json['playerIds'] as List).cast<String>(),
    );
    GameCard card(String id) => deck.firstWhere((c) => c.id == id);
    engine._random._state = json['randomState'] as int;
    engine._draw = (json['draw'] as List).cast<String>().map(card).toList();
    engine._discard
      ..clear()
      ..addAll((json['discard'] as List).cast<String>().map(card));
    engine._hands = (json['hands'] as List)
        .map((h) => (h as List).cast<String>().map(card).toList())
        .toList();
    engine._roundStarter = json['roundStarter'] as int;
    engine.currentPlayerIndex = json['currentPlayer'] as int;
    engine.roundNumber = json['roundNumber'] as int;
    engine._turnsAfterScrew = json['turnsAfterScrew'] as int;
    engine.screwCaller = json['screwCaller'] as int?;
    engine.roundComplete = json['roundComplete'] as bool;
    final pending = json['pendingCard'] as String?;
    engine.pendingCard = pending == null ? null : card(pending);
    engine.pendingFromDraw = json['pendingFromDraw'] as bool;
    final power = json['pendingPower'] as String?;
    engine.pendingPower =
        power == null ? null : Power.values.firstWhere((p) => p.name == power);
    engine._kaabDayrSlots
        .addAll((json['kaabDayrSlots'] as List? ?? const []).cast<int>());
    final kaabMode = json['kaabDayrMode'] as String?;
    engine.pendingKaabDayrMode = kaabMode == null
        ? null
        : KaabDayrMode.values.firstWhere((mode) => mode.name == kaabMode);
    engine._removed.addAll(
        (json['removed'] as List? ?? const []).cast<String>().map(card));
    engine._lookTargetInspected = json['lookTargetInspected'] as bool? ?? false;
    return engine;
  }
  late List<GameCard> _draw;
  final List<GameCard> _discard = [];
  late List<List<GameCard>> _hands;
  int _roundStarter = 0;
  int currentPlayerIndex = 0;
  int roundNumber = 1;
  int _turnsAfterScrew = 0;
  int? screwCaller;
  bool roundComplete = false;
  GameCard? pendingCard;
  bool pendingFromDraw = false;
  Power? pendingPower;
  final Set<int> _kaabDayrSlots = {};
  KaabDayrMode? pendingKaabDayrMode;
  final List<GameCard> _removed = [];
  bool _lookTargetInspected = false;
  List<GameCard> get removedCards => List.unmodifiable(_removed);

  List<List<GameCard>> get hands =>
      _hands.map((h) => List<GameCard>.unmodifiable(h)).toList(growable: false);
  List<GameCard> get drawPile => List.unmodifiable(_draw);
  List<GameCard> get discardPile => List.unmodifiable(_discard);
  GameCard? get topDiscard => _discard.isEmpty ? null : _discard.last;
  int get currentPlayer => currentPlayerIndex;
  bool get mustSwap => pendingCard != null && !pendingFromDraw;

  /// Makes a visibility-safe snapshot for one player. Unknown own cards are null;
  /// opponents expose only four positional backs, never card identities or values.
  PlayerView playerView(int viewerIndex,
      {List<GameCard?>? ownKnownCards, List<int>? cumulativeScores}) {
    _checkPlayer(viewerIndex);
    final known = ownKnownCards ??
        List<GameCard?>.filled(_hands[viewerIndex].length, null);
    if (known.length != _hands[viewerIndex].length) {
      throw ArgumentError('Own knowledge must match current hand size');
    }
    final opponents = <OpponentView>[];
    for (var i = 0; i < playerIds.length; i++) {
      if (i != viewerIndex)
        opponents.add(OpponentView(
            playerId: playerIds[i],
            cardCount: _hands[i].length,
            positions: List<int>.generate(_hands[i].length, (slot) => slot)));
    }
    return PlayerView(
      playerId: playerIds[viewerIndex],
      ownKnownCards: List.unmodifiable(known),
      discardTop: _discard.isEmpty ? null : _discard.last,
      deckCount: _draw.length,
      opponents: List.unmodifiable(opponents),
      scores: List.unmodifiable(
          cumulativeScores ?? List<int>.filled(playerIds.length, 0)),
      currentPlayerId: playerIds[currentPlayerIndex],
      roundNumber: roundNumber,
    );
  }

  void _startRound() {
    _removed.clear();
    final cards = List<GameCard>.of(deck);
    _random.shuffle(cards);
    _hands = List.generate(playerIds.length, (_) => <GameCard>[]);
    for (var n = 0; n < 4; n++) {
      for (var p = 0; p < playerIds.length; p++)
        _hands[p].add(cards.removeLast());
    }
    _draw = cards;
    _discard.add(_draw.removeLast());
    currentPlayerIndex = _roundStarter;
    roundComplete = false;
    pendingCard = null;
    pendingFromDraw = false;
    pendingPower = null;
    pendingKaabDayrMode = null;
    _lookTargetInspected = false;
    _kaabDayrSlots.clear();
    _turnsAfterScrew = 0;
    screwCaller = null;
  }

  GameCard drawFromPile() {
    _requireTurn();
    if (pendingCard != null) throw StateError('A card is already drawn');
    if (_draw.isEmpty) _recycleDiscard();
    pendingCard = _draw.removeLast();
    pendingFromDraw = true;
    return pendingCard!;
  }

  GameCard takeDiscard() {
    _requireTurn();
    if (pendingCard != null) throw StateError('A card is already drawn');
    if (_discard.isEmpty) throw StateError('Discard pile is empty');
    pendingCard = _discard.removeLast();
    pendingFromDraw = false;
    return pendingCard!;
  }

  /// Swap the drawn card with a hand position. Replaced card is discarded and
  /// never activates a power, including when the incoming card came from discard.
  GameCard swap(int handIndex) {
    final incoming = pendingCard;
    if (incoming == null) throw StateError('Draw a card first');
    _checkSlot(handIndex);
    final replaced = _hands[currentPlayerIndex][handIndex];
    _hands[currentPlayerIndex][handIndex] = incoming;
    _discard.add(replaced);
    pendingCard = null;
    pendingPower = null;
    _finishTurn();
    return replaced;
  }

  /// Only a card from the draw pile may be discarded without swapping.
  Power? discardDrawn() {
    final card = pendingCard;
    if (card == null) throw StateError('Draw a card first');
    if (!pendingFromDraw)
      throw StateError('A discard-pile card must be swapped in');
    _discard.add(card);
    pendingCard = null;
    pendingPower = powerFor(card);
    // A plain discard ends the turn immediately; power cards pause the turn
    // until their effect is resolved or skipped.
    if (pendingPower == null) _finishTurn();
    return pendingPower;
  }

  void resolvePower() {
    if (pendingPower == null) throw StateError('No power to resolve');
    // Mandatory exchange after inspection — unless the actor's hand was
    // emptied (Basra/خُد), in which case no own slot exists to exchange with
    // and skipping is the only possible resolution (e.g. on timeout).
    if (pendingPower == Power.lookAndSwap &&
        _lookTargetInspected &&
        _hands[currentPlayerIndex].isNotEmpty) {
      throw StateError('LOOK & SWAP must complete its mandatory exchange');
    }
    pendingPower = null;
    _lookTargetInspected = false;
    pendingKaabDayrMode = null;
    _kaabDayrSlots.clear();
    _finishTurn();
  }

  void skipPower() => resolvePower();

  /// Power target validation and the hidden-information-safe result are handled
  /// here; caller decides which authorized client is shown a peek.
  GameCard peekOwn(int slot) {
    if (pendingPower != Power.peek && pendingPower != Power.kaabDayr)
      throw StateError('PEEK is not active');
    _checkSlot(slot);
    return _hands[currentPlayerIndex][slot];
  }

  GameCard spy(int opponentIndex, int slot) {
    if (pendingPower != Power.spy) throw StateError('SPY is not active');
    _checkPlayer(opponentIndex);
    if (opponentIndex == currentPlayerIndex)
      throw ArgumentError('SPY requires an opponent');
    _checkSlotFor(opponentIndex, slot);
    return _hands[opponentIndex][slot];
  }

  void startKaabDayr(KaabDayrMode mode) {
    if (pendingPower != Power.kaabDayr)
      throw StateError('KAAB DAYR is not active');
    if (pendingKaabDayrMode != null)
      throw StateError('KAAB DAYR mode is already selected');
    pendingKaabDayrMode = mode;
    _kaabDayrSlots.clear();
  }

  GameCard kaabDayrPeek(int player, int slot) {
    if (pendingPower != Power.kaabDayr)
      throw StateError('KAAB DAYR is not active');
    final mode = pendingKaabDayrMode;
    if (mode == null) throw StateError('Choose a KAAB DAYR mode first');
    _checkPlayer(player);
    _checkSlotFor(player, slot);
    if (mode == KaabDayrMode.ownTwo && player != currentPlayerIndex) {
      throw ArgumentError('Own-two mode can inspect only your own hand');
    }
    if (mode == KaabDayrMode.everyPlayer &&
        _kaabDayrSlots.any((key) => key ~/ 100 == player)) {
      throw StateError('Every-player mode inspects one card per player');
    }
    final key = player * 100 + slot;
    if (!_kaabDayrSlots.add(key)) {
      throw StateError('KAAB DAYR card was already inspected');
    }
    return _hands[player][slot];
  }

  void resolveKaabDayr() {
    if (pendingPower != Power.kaabDayr)
      throw StateError('KAAB DAYR is not active');
    final mode = pendingKaabDayrMode;
    if (mode == null) throw StateError('Choose a KAAB DAYR mode first');
    final required = mode == KaabDayrMode.ownTwo ? 2 : playerIds.length;
    if (_kaabDayrSlots.length != required) {
      throw StateError('KAAB DAYR requires exactly $required inspections');
    }
    resolvePower();
  }

  void khudTransfer(int ownSlot, int receiver) {
    if (pendingPower != Power.khud) throw StateError('خُد is not active');
    _checkSlotFor(currentPlayerIndex, ownSlot);
    _checkPlayer(receiver);
    if (receiver == currentPlayerIndex)
      throw ArgumentError('خُد requires another player');
    final transferred = _hands[currentPlayerIndex].removeAt(ownSlot);
    _hands[receiver].add(transferred);
    resolvePower();
  }

  /// Basra is a turn action, independent of drawing a Basra command card.
  /// Matching uses the printed rank/value for numeral cards; special cards
  /// match only the same special identity. A success removes the selected card;
  /// a miss takes the visible table card and inserts it at hand index zero.
  bool attemptBasra(int ownSlot) {
    _requireTurn();
    // Basra replaces the whole turn action. Allowing it while a drawn card is
    // pending would finish the turn with that card still pending for the next
    // player, corrupting every following turn (and any persisted snapshot).
    if (pendingCard != null)
      throw StateError('Resolve the drawn card before attempting Basra');
    _checkSlotFor(currentPlayerIndex, ownSlot);
    if (_discard.isEmpty) throw StateError('Basra requires a table card');
    final selected = _hands[currentPlayerIndex][ownSlot];
    final table = _discard.last;
    final matches = basraCardsMatch(selected, table);
    if (matches) {
      _removed.add(_hands[currentPlayerIndex].removeAt(ownSlot));
    } else {
      _discard.removeLast();
      _hands[currentPlayerIndex].insert(0, table);
    }
    _finishTurn();
    return matches;
  }

  bool basraCardsMatch(GameCard a, GameCard b) {
    if (a.kind == CardKind.numeral && b.kind == CardKind.numeral) {
      return a.value == b.value;
    }
    return a.kind == b.kind &&
        a.value == b.value &&
        a.commandName == b.commandName;
  }

  /// Legacy drawn-command behavior retained only for compatibility with
  /// configured Basra command cards; the always-available table action is
  /// `attemptBasra`.
  void resolveBasra(int ownSlot) {
    if (pendingPower != Power.basra) throw StateError('BASRA is not active');
    _checkSlotFor(currentPlayerIndex, ownSlot);
    _removed.add(_hands[currentPlayerIndex].removeAt(ownSlot));
    resolvePower();
  }

  void takeAndGive(int ownSlot, int opponent, int opponentSlot) {
    if (pendingPower != Power.takeAndGive)
      throw StateError('TAKE AND GIVE is not active');
    _checkSlot(ownSlot);
    _checkPlayer(opponent);
    _checkSlotFor(opponent, opponentSlot);
    if (opponent == currentPlayerIndex)
      throw ArgumentError('TAKE AND GIVE requires an opponent');
    final own = _hands[currentPlayerIndex][ownSlot];
    _hands[currentPlayerIndex][ownSlot] = _hands[opponent][opponentSlot];
    _hands[opponent][opponentSlot] = own;
    resolvePower();
  }

  GameCard lookAndSwapPeek(int opponentIndex, int slot) {
    if (pendingPower != Power.lookAndSwap)
      throw StateError('LOOK & SWAP is not active');
    _checkPlayer(opponentIndex);
    _checkSlotFor(opponentIndex, slot);
    if (opponentIndex == currentPlayerIndex)
      throw ArgumentError('Target must be an opponent');
    _lookTargetInspected = true;
    return _hands[opponentIndex][slot];
  }

  void lookAndSwap(int opponentIndex, int opponentSlot, int ownSlot) {
    if (pendingPower != Power.lookAndSwap)
      throw StateError('LOOK & SWAP is not active');
    _checkPlayer(opponentIndex);
    _checkSlotFor(opponentIndex, opponentSlot);
    _checkSlotFor(currentPlayerIndex, ownSlot);
    if (opponentIndex == currentPlayerIndex)
      throw ArgumentError('Target must be an opponent');
    final own = _hands[currentPlayerIndex][ownSlot];
    _hands[currentPlayerIndex][ownSlot] = _hands[opponentIndex][opponentSlot];
    _hands[opponentIndex][opponentSlot] = own;
    _lookTargetInspected = false;
    resolvePower();
  }

  /// Deterministic timeout policy: draw the top card and discard it, skipping
  /// any resulting power. Returns the discarded card for animation/event reporting.
  GameCard autoPlayOnTimeout() {
    final card = drawFromPile();
    final power = discardDrawn();
    if (power != null) skipPower();
    return card;
  }

  void callScrew() {
    _requireTurn();
    if (pendingCard != null || screwCaller != null)
      throw StateError('Screw cannot be called now');
    screwCaller = currentPlayerIndex;
    _turnsAfterScrew = playerIds.length - 1;
    // Calling Screw replaces the caller's turn; every other player then gets exactly one turn.
    currentPlayerIndex = (currentPlayerIndex + 1) % playerIds.length;
  }

  void _finishTurn() {
    if (pendingPower != null) return;
    if (screwCaller != null && currentPlayerIndex != screwCaller) {
      _turnsAfterScrew--;
      if (_turnsAfterScrew <= 0) {
        roundComplete = true;
        return;
      }
    }
    currentPlayerIndex = (currentPlayerIndex + 1) % playerIds.length;
  }

  List<int> get rawScores => _hands
      .map((hand) => hand.fold<int>(0, (sum, c) => sum + c.value))
      .toList(growable: false);

  /// Returns the round points awarded to players. Ties for lowest count against caller.
  List<int> scoreRound() {
    if (!roundComplete) throw StateError('Round is not complete');
    final totals = rawScores;
    final low = totals.reduce((a, b) => a < b ? a : b);
    final lowest = [
      for (var i = 0; i < totals.length; i++)
        if (totals[i] == low) i
    ];
    final awards = List<int>.of(totals);
    for (final i in lowest) {
      awards[i] = 0;
    }
    final caller = screwCaller;
    if (caller != null && low < totals[caller]) {
      awards[caller] = totals[caller] * 2;
    }
    return awards;
  }

  void startNextRound() {
    if (!roundComplete) throw StateError('Current round is not complete');
    roundNumber++;
    _roundStarter = (_roundStarter + 1) % playerIds.length;
    _discard.clear();
    _startRound();
  }

  void _recycleDiscard() {
    if (_discard.length <= 1) throw StateError('No cards remain in draw pile');
    final top = _discard.removeLast();
    _draw = List<GameCard>.of(_discard);
    _discard.clear();
    _discard.add(top);
    _random.shuffle(_draw);
  }

  void _checkPlayer(int p) {
    if (p < 0 || p >= playerIds.length) throw RangeError.index(p, playerIds);
  }

  void _checkSlot(int i) => _checkSlotFor(currentPlayerIndex, i);

  void _checkSlotFor(int player, int slot) {
    _checkPlayer(player);
    if (slot < 0 || slot >= _hands[player].length) {
      throw RangeError.range(slot, 0, _hands[player].length - 1);
    }
  }

  void _requireTurn() {
    if (roundComplete) throw StateError('Round is complete');
    if (pendingPower != null)
      throw StateError(
          'Resolve the pending power before taking another turn action');
  }
}

/// Small explicit PRNG: stable results across Dart platforms and SDK versions.
class _SeededRandom {
  _SeededRandom(int seed) : _state = seed & 0x7fffffff;
  int _state;
  int nextInt(int max) {
    _state = (1103515245 * _state + 12345) & 0x7fffffff;
    return _state % max;
  }

  void shuffle<T>(List<T> values) {
    for (var i = values.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final t = values[i];
      values[i] = values[j];
      values[j] = t;
    }
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:screw/config/powers.dart';
import 'package:screw/config/deck.dart' show GameCard, deck, configuredDeckSize;
import 'package:screw/engine/game_engine.dart' show KaabDayrMode;
import 'package:screw/features/game/game_session_controller.dart';

GameSessionController newBots(
        {int seed = 123,
        int rounds = 3,
        int players = 2,
        Duration thinkDelayMin = Duration.zero,
        Duration thinkDelayMax = Duration.zero}) =>
    GameSessionController(
      mode: SessionMode.bots,
      totalPlayers: players,
      rounds: rounds,
      seed: seed,
      botLevel: BotLevel.easy,
      thinkDelayMin: thinkDelayMin,
      thinkDelayMax: thinkDelayMax,
      peekDurationOverride: Duration.zero,
    );

Future<void> startHumanTurn(GameSessionController session) async {
  session.selectInitialPeek(0);
  session.selectInitialPeek(1);
  await session.revealInitialPeek();
  await Future<void>.delayed(const Duration(milliseconds: 1));
}

Future<GameSessionController> sessionWithDrawnKaab({int players = 4}) async {
  for (var seed = 0; seed < 500; seed++) {
    final candidate = newBots(seed: seed, players: players);
    await startHumanTurn(candidate);
    if (powerFor(candidate.game.drawPile.last) == Power.kaabDayr) {
      candidate.drawFromPile();
      candidate.discardDrawnCard();
      return candidate;
    }
    candidate.dispose();
  }
  fail('find a deterministic seed drawing KAAB DAYR');
}

void main() {
  test('initial peek requires exactly two cards and hidden faces flip back',
      () async {
    final s = newBots();
    s.selectInitialPeek(2);
    expect(() => s.revealInitialPeek(), throwsStateError);
    s.selectInitialPeek(1);
    await s.revealInitialPeek();
    expect(s.phase, SessionPhase.playing);
    expect(s.visibleOwnSlots, isEmpty);
    expect(s.viewFor(0).ownKnownCards[1], isNotNull);
    expect(s.currentPlayer, 0);
    s.dispose();
  });

  test('always-available Basra resolves against table card and resizes hand',
      () async {
    final s = GameSessionController(
      mode: SessionMode.bots,
      totalPlayers: 2,
      rounds: 3,
      seed: 441,
      peekDurationOverride: Duration.zero,
      thinkDelayMin: Duration.zero,
      thinkDelayMax: Duration.zero,
    );
    s.selectInitialPeek(0);
    s.selectInitialPeek(1);
    await s.revealInitialPeek();
    final owner = s.currentPlayer;
    final result = s.attemptBasra(0);
    expect(s.game.hands[owner].length, result ? 3 : 5);
    expect(s.viewFor(1 - owner).opponents.single.cardCount, result ? 3 : 5);
    expect(s.viewFor(owner).ownKnownCards, hasLength(result ? 3 : 5));
    s.dispose();
  });

  test('draw, discard-pile forced swap, valid swap and bot turn progression',
      () async {
    final s = newBots(
        thinkDelayMin: const Duration(milliseconds: 150),
        thinkDelayMax: const Duration(milliseconds: 150));
    await startHumanTurn(s);
    expect(() => s.swapDrawnInto(0), throwsStateError);
    final handBefore = s.game.hands[0];
    final incoming = s.game.topDiscard;
    s.takeDiscard();
    expect(() => s.discardDrawnCard(), throwsStateError);
    s.swapDrawnInto(0);
    expect(s.game.hands[0].length, 4);
    expect(s.game.hands[0][0], incoming);
    expect(s.game.discardPile.last, handBefore[0]);
    expect(s.currentPlayer, 1,
        reason: 'the engine should advance to the bot seat');
    expect(s.phase, SessionPhase.botThinking);
    expect(handBefore.length, 4);
    s.dispose();
    await Future<void>.delayed(const Duration(milliseconds: 160));
  });

  test('Screw ends the round after every other seat receives one last turn',
      () async {
    final s = newBots(players: 4);
    await startHumanTurn(s);
    s.callScrew();
    expect(s.phase, SessionPhase.roundResults);
    expect(s.lastRoundHands, hasLength(4));
    expect(
        s.lastRoundHands!
            .map((hand) => hand.fold<int>(0, (sum, card) => sum + card.value))
            .toList(),
        s.lastRoundRawScores);
    expect(s.lastRoundHands!.every((hand) => hand.isNotEmpty), isTrue);
    final locatedCards = <GameCard>[
      ...s.lastRoundHands!.expand((hand) => hand),
      ...s.lastRoundDrawPile!,
      ...s.lastRoundDiscardPile!,
      ...s.lastRoundRemovedCards!,
      if (s.game.pendingCard != null) s.game.pendingCard!,
    ];
    final locatedIds = locatedCards.map((card) => card.id).toList();
    final deckIds = deck.map((card) => card.id).toSet();
    expect(locatedIds.toSet(), deckIds,
        reason: 'Missing: ${deckIds.difference(locatedIds.toSet())}; '
            'unexpected/duplicate count: ${locatedIds.length - locatedIds.toSet().length}');
    expect(locatedIds.length, configuredDeckSize);
    expect(s.match.completedRounds, 1);
    expect(s.lastRoundDrawPile, isNotNull);
    expect(s.lastRoundDiscardPile, isNotNull);
    expect(s.lastRoundRawScores, hasLength(4));
    expect(s.lastRoundAwards, hasLength(4));
    expect(s.match.completedRounds, 1);
    s.dispose();
  });

  test('complete three-round match, rotate starters, rank and restart',
      () async {
    final s = newBots(rounds: 3, players: 2);
    for (var round = 0; round < 3; round++) {
      await startHumanTurn(s);
      expect(s.currentPlayer, 0);
      s.callScrew();
      expect(s.phase, SessionPhase.roundResults);
      expect(s.match.completedRounds, round + 1);
      s.continueAfterRound();
      if (round < 2) expect(s.phase, SessionPhase.initialPeek);
    }
    expect(s.phase, SessionPhase.matchResults);
    expect(s.match.ranking, hasLength(2));
    s.restartMatch();
    expect(s.phase, SessionPhase.initialPeek);
    expect(s.match.completedRounds, 0);
    s.dispose();
  });

  test('all draw-discard power actions are reachable and finish a human turn',
      () async {
    for (final power in [
      Power.peek,
      Power.spy,
      Power.takeAndGive,
      Power.kaabDayr,
      Power.basra,
      Power.khud,
      Power.lookAndSwap
    ]) {
      GameSessionController? active;
      for (var seed = 0; seed < 500 && active == null; seed++) {
        final candidate = newBots(seed: seed);
        await startHumanTurn(candidate);
        final topDraw = candidate.game.drawPile.last;
        if (powerFor(topDraw) == power) {
          candidate.drawFromPile();
          candidate.discardDrawnCard();
          active = candidate;
        } else {
          candidate.dispose();
        }
      }
      expect(active, isNotNull, reason: 'find a deterministic seed for $power');
      final s = active!;
      switch (power) {
        case Power.peek:
          expect(s.phase, SessionPhase.powerPeek);
          s.chooseOwnPeek(0);
          await Future<void>.delayed(const Duration(milliseconds: 2));
          break;
        case Power.spy:
          expect(s.phase, SessionPhase.powerSpyTarget);
          s.chooseSpyTarget(1, 0);
          await Future<void>.delayed(const Duration(milliseconds: 2));
          break;
        case Power.khud:
          s.selectKhudCard(0);
          s.giveSelectedKhudCardTo(1);
          break;
        case Power.lookAndSwap:
          s.chooseLookSwapTarget(1, 0);
          s.confirmLookAndSwap(0);
          break;
        case Power.takeAndGive:
          expect(s.phase, SessionPhase.powerTakeAndGive);
          s.selectBlindSwapTarget(0, 0);
          s.selectBlindSwapTarget(1, 0);
          break;
        case Power.kaabDayr:
          expect(s.phase, SessionPhase.powerKaabMode);
          s.selectKaabDayrMode(KaabDayrMode.ownTwo);
          expect(s.phase, SessionPhase.powerKaabDayr);
          expect(() => s.chooseKaabDayrCard(1, 0), throwsArgumentError);
          s.chooseKaabDayrCard(0, 0);
          s.chooseKaabDayrCard(0, 1);
          break;
        case Power.basra:
          expect(s.phase, SessionPhase.powerBasra);
          s.chooseBasraCard(0);
          break;
      }
      expect(s.phase, SessionPhase.playing,
          reason:
              '$power should resolve then return to human after bot action');
      expect(s.currentPlayer, 0);
      s.dispose();
    }
  });

  test('pass-and-play hides the next hand behind a full-screen cover',
      () async {
    final s = GameSessionController(
        mode: SessionMode.passAndPlay,
        totalPlayers: 2,
        rounds: 3,
        seed: 8,
        peekDurationOverride: Duration.zero);
    s.selectInitialPeek(0);
    s.selectInitialPeek(1);
    await s.revealInitialPeek();
    expect(s.phase, SessionPhase.passCover);
    expect(s.coverTargetPlayer, 1);
    s.readyFromPassCover();
    expect(s.phase, SessionPhase.initialPeek);
    expect(s.currentPlayer, 1);
    s.selectInitialPeek(2);
    s.selectInitialPeek(3);
    await s.revealInitialPeek();
    expect(s.phase, SessionPhase.passCover);
    s.readyFromPassCover();
    expect(s.phase, SessionPhase.playing,
        reason: 'the start-player cover is dismissed and the match begins');
    expect(s.currentPlayer, s.game.currentPlayer);
    s.drawFromPile();
    s.swapDrawnInto(0);
    expect(s.phase, SessionPhase.passCover);
    expect(s.coverTargetPlayer, s.game.currentPlayer);
    s.dispose();
  });

  test('KAAB DAYR own-two selections accumulate visibly until resolve',
      () async {
    final s = await sessionWithDrawnKaab();
    s.selectKaabDayrMode(KaabDayrMode.ownTwo);
    expect(s.kaabRequiredCount, 2);
    s.chooseKaabDayrCard(0, 0);
    // Regression: the first pick must stay visible/marked after the next
    // pick -- selections accumulate instead of only the latest card showing.
    expect(s.phase, SessionPhase.powerKaabDayr);
    expect(s.kaabInspectedCount, 1);
    expect(s.visibleOwnSlots, contains(0));
    expect(s.kaabInspectedCards, contains((0, 0)));
    s.chooseKaabDayrCard(0, 1);
    expect(s.kaabInspectedCards, isEmpty);
    expect(s.phase, isNot(SessionPhase.powerKaabDayr));
    s.dispose();
  });

  test('KAAB DAYR every-player inspections accumulate across players',
      () async {
    final s = await sessionWithDrawnKaab();
    s.selectKaabDayrMode(KaabDayrMode.everyPlayer);
    expect(s.kaabRequiredCount, 4);
    s.chooseKaabDayrCard(0, 0);
    s.chooseKaabDayrCard(1, 0);
    expect(s.kaabInspectedCount, 2);
    expect(s.kaabInspectedCards, containsAll(<(int, int)>[(0, 0), (1, 0)]));
    expect(s.phase, SessionPhase.powerKaabDayr);
    s.chooseKaabDayrCard(2, 0);
    s.chooseKaabDayrCard(3, 0);
    expect(s.kaabInspectedCards, isEmpty);
    expect(s.phase, isNot(SessionPhase.powerKaabDayr));
    s.dispose();
  });
}

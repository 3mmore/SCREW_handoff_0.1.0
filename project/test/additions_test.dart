import 'package:flutter_test/flutter_test.dart';
import 'package:screw/config/deck.dart';
import 'package:screw/engine/game_engine.dart';
import 'package:screw/engine/match_engine.dart';

void finishRound(GameEngine game) {
  game.callScrew();
  while (!game.roundComplete) {
    game.drawFromPile();
    game.swap(0);
  }
}

void main() {
  test('match snapshot restores cumulative score and next-round engine state',
      () {
    final match = MatchEngine(seed: 1234, playerIds: ['a', 'b'], rounds: 3);
    finishRound(match.game);
    match.recordRound();
    final restored =
        MatchEngine.fromJson(Map<String, dynamic>.from(match.toJson()));
    expect(restored.scores, match.scores);
    expect(restored.completedRounds, 1);
    expect(restored.game.hands, match.game.hands);
    expect(restored.game.currentPlayer, match.game.currentPlayer);
    restored.game.drawFromPile();
    match.game.drawFromPile();
    expect(restored.game.pendingCard, match.game.pendingCard);
  });

  test(
      'PlayerView exposes own knowledge but opponent slots contain no card values',
      () {
    final game = GameEngine(seed: 92, playerIds: ['me', 'other', 'third']);
    final view = game.playerView(0);
    expect(view.ownKnownCards, everyElement(isNull));
    expect(view.discardTop, game.topDiscard);
    expect(view.deckCount,
        configuredDeckSize - 12 - 1); // 60 - 12 dealt - 1 discard
    expect(view.opponents.map((p) => p.playerId), ['other', 'third']);
    for (final opponent in view.opponents) {
      expect(opponent.cardCount, 4);
      expect(opponent.positions, [0, 1, 2, 3]);
      expect(opponent.toString().contains('value'), isFalse);
      expect(opponent.toString().contains('emblem'), isFalse);
    }
    final known = game.hands[0][0];
    expect(
        game
            .playerView(0, ownKnownCards: [known, null, null, null])
            .ownKnownCards
            .first,
        known);
  });

  test('timeout performs draw then discard, skips power, and advances', () {
    final game = GameEngine(seed: 14, playerIds: ['a', 'b']);
    final first = game.currentPlayer;
    final hand = game.hands[first];
    final discarded = game.autoPlayOnTimeout();
    expect(game.pendingCard, isNull);
    expect(game.pendingPower, isNull);
    expect(game.currentPlayer, 1 - first);
    expect(game.hands[first], hand);
    expect(game.discardPile.last, discarded);
  });

  test('match validates round choices, aggregates, rotates, and ranks ties',
      () {
    expect(() => MatchEngine(seed: 1, playerIds: ['a', 'b'], rounds: 4),
        throwsArgumentError);
    final match = MatchEngine(seed: 1, playerIds: ['a', 'b'], rounds: 3);
    expect(match.game.currentPlayer, 0);
    for (var i = 0; i < 3; i++) {
      finishRound(match.game);
      match.recordRound();
      expect(match.completedRounds, i + 1);
      if (i < 2) expect(match.game.currentPlayer, (i + 1) % 2);
    }
    expect(match.complete, isTrue);
    expect(match.ranking.length, 2);
    expect(match.ranking.first.rank, 1);
  });
}

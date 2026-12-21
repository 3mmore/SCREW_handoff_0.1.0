import 'package:flutter_test/flutter_test.dart';
import 'package:screw/config/deck.dart';
import 'package:screw/config/powers.dart';
import 'package:screw/engine/game_engine.dart';

void main() {
  group('deck and powers', () {
    test(
        '60-card composition reports provisional quantities and verified powers/values',
        () {
      expect(deck.length, configuredDeckSize);
      expect(deck.map((c) => c.id).toSet().length, configuredDeckSize);
      expect(deck.where((c) => c.kind == CardKind.wild), isEmpty);
      expect(deck.where((c) => c.kind == CardKind.penalty), isEmpty);
      expect(deck.where((c) => c.kind == CardKind.numeral).length, 46);
      expect(deck.where((c) => powerFor(c) == Power.khud), hasLength(1));
      expect(deck.where((c) => powerFor(c) == Power.lookAndSwap), hasLength(1));
      expect(
          deck
              .where((c) => c.value == 7)
              .every((c) => powerFor(c) == Power.peek),
          isTrue);
      expect(
          deck
              .where((c) => c.value == 8)
              .every((c) => powerFor(c) == Power.peek),
          isTrue);
      expect(
          deck
              .where((c) => c.value == 9)
              .every((c) => powerFor(c) == Power.spy),
          isTrue);
      expect(
          deck
              .where((c) => c.value == 10 && c.kind == CardKind.numeral)
              .every((c) => powerFor(c) == Power.spy),
          isTrue);
      expect(deck.where((c) => c.value == -1).length, 1);
      expect(deck.singleWhere((c) => c.value == -1).cardColor, CardColor.green);
      expect(deck.where((c) => c.kind == CardKind.screwDriver).single.cardColor,
          CardColor.green);
      expect(deck.where((c) => c.value == 0).length, 1);
      expect(deck.where((c) => c.value == 20).length, 1);
      expect(deck.singleWhere((c) => c.value == 20).cardColor, CardColor.red);
      expect(
          deck
              .where((c) => c.kind == CardKind.redScrew && c.value == 25)
              .length,
          1);
      expect(
          deck
              .where((c) => c.commandName == 'takeAndGive')
              .every((c) => powerFor(c) == Power.takeAndGive),
          isTrue);
      expect(
          deck
              .where((c) => c.commandName == 'kaabDayr')
              .every((c) => powerFor(c) == Power.kaabDayr),
          isTrue);
      expect(
          deck
              .where((c) => c.commandName == 'basra')
              .every((c) => powerFor(c) == Power.basra),
          isTrue);
      expect(unverifiedCardQuantities.values.fold<int>(0, (a, b) => a + b),
          configuredDeckSize);
    });
  });
  group('round engine', () {
    test('seed is deterministic and hands are private immutable copies', () {
      final a = GameEngine(seed: 42, playerIds: ['a', 'b']);
      final b = GameEngine(seed: 42, playerIds: ['a', 'b']);
      expect(a.hands, b.hands);
      expect(a.hands.map((h) => h.length), everyElement(4));
      expect(() => a.hands[0].add(deck.first), throwsUnsupportedError);
    });
    test('held command cards do not activate and keep their configured score',
        () {
      final engine = GameEngine(seed: 41, playerIds: ['a', 'b']);
      expect(engine.hands.map((hand) => hand.length), everyElement(4));
      expect(engine.pendingPower, isNull);
      final heldCommands = engine.hands
          .expand((hand) => hand)
          .where((card) => powerFor(card) != null)
          .toList();
      expect(heldCommands, isNotEmpty);
      expect(
          heldCommands.every((card) =>
              card.value == 7 ||
              card.value == 8 ||
              card.value == 9 ||
              card.value == 10),
          isTrue);
      expect(powerFor(deck.firstWhere((card) => card.id.contains('number-7'))),
          Power.peek);
      expect(powerFor(deck.firstWhere((card) => card.id.contains('number-8'))),
          Power.peek);
      expect(powerFor(deck.firstWhere((card) => card.id.contains('number-9'))),
          Power.spy);
      expect(powerFor(deck.firstWhere((card) => card.id.contains('number-10'))),
          Power.spy);
    });
    test(
        'engine snapshot restores exact cards, pending state, and future randomness',
        () {
      final original = GameEngine(seed: 918, playerIds: ['a', 'b']);
      final drawn = original.drawFromPile();
      final restored =
          GameEngine.fromJson(Map<String, dynamic>.from(original.toJson()));
      expect(restored.hands, original.hands);
      expect(restored.drawPile, original.drawPile);
      expect(restored.discardPile, original.discardPile);
      expect(restored.pendingCard, drawn);
      original.swap(2);
      restored.swap(2);
      expect(restored.hands, original.hands);
      expect(restored.currentPlayer, original.currentPlayer);
      expect(restored.drawPile, original.drawPile);
    });
    test('draw and swap never trigger power from replaced card', () {
      final g = GameEngine(seed: 1, playerIds: ['a', 'b']);
      final before = g.hands[0];
      g.drawFromPile();
      g.swap(0);
      expect(g.pendingPower, isNull);
      expect(g.hands[0].length, 4);
      expect(g.discardPile.last, before[0]);
    });
    test('discard take is mandatory swap and never power-triggering', () {
      final g = GameEngine(seed: 2, playerIds: ['a', 'b']);
      g.takeDiscard();
      expect(() => g.discardDrawn(), throwsStateError);
      g.swap(0);
      expect(g.pendingPower, isNull);
    });
    test('cannot draw, take discard, or call Screw while a power is unresolved',
        () {
      GameEngine? selected;
      for (var seed = 0; seed < 100 && selected == null; seed++) {
        final candidate = GameEngine(seed: seed, playerIds: ['a', 'b']);
        if (powerFor(candidate.drawFromPile()) != null) selected = candidate;
      }
      final game = selected!;
      expect(game.discardDrawn(), isNotNull);
      expect(() => game.drawFromPile(), throwsStateError);
      expect(() => game.takeDiscard(), throwsStateError);
      expect(() => game.callScrew(), throwsStateError);
      game.skipPower();
      expect(game.pendingPower, isNull);
    });
    test('discarding a drawn non-power card advances exactly one turn', () {
      GameEngine? selected;
      for (var seed = 0; seed < 100 && selected == null; seed++) {
        final candidate = GameEngine(seed: seed, playerIds: ['a', 'b']);
        final card = candidate.drawFromPile();
        if (powerFor(card) == null) selected = candidate;
      }
      final game = selected!;
      final actor = game.currentPlayer;
      expect(game.pendingCard, isNotNull);
      expect(game.discardDrawn(), isNull);
      expect(game.currentPlayer, isNot(actor));
      expect(game.pendingCard, isNull);
    });
    test('drawn discard activates appropriate power and skip ends turn', () {
      final g = GameEngine(seed: 3, playerIds: ['a', 'b']);
      var found = false;
      for (var tries = 0; tries < 59 && !found; tries++) {
        if (g.pendingCard != null) g.skipPower();
        final card = g.drawFromPile();
        final power = powerFor(card);
        final active = g.discardDrawn();
        expect(active, power);
        if (active != null) {
          found = true;
          g.skipPower();
        }
      }
      expect(found, isTrue);
    });
    test('all power actions validate and resolve', () {
      for (final target in [
        'number-7',
        'number-9',
        'takeAndGive',
        'kaabDayr',
        'basra',
        'khud',
        'lookAndSwap'
      ]) {
        // Search deterministically by resetting only between rounds is unnecessary;
        // verify each power's public target operation on a known active state by seed search.
        var located = false;
        for (var seed = 0; seed < 300 && !located; seed++) {
          final e = GameEngine(seed: seed, playerIds: ['a', 'b']);
          for (var n = 0; n < 59 && !located; n++) {
            final c = e.drawFromPile();
            if ((c.id.contains(target) && c.kind == CardKind.numeral) ||
                (c.commandName == target && c.kind == CardKind.command)) {
              e.discardDrawn();
              switch (powerFor(c)!) {
                case Power.peek:
                  expect(e.peekOwn(0), isA<GameCard>());
                  e.skipPower();
                case Power.spy:
                  expect(e.spy((e.currentPlayer + 1) % 2, 0), isA<GameCard>());
                  e.skipPower();
                case Power.khud:
                  final sender = e.currentPlayer;
                  final beforeOwn = e.hands[sender].length;
                  final receiver = (sender + 1) % 2;
                  final beforeReceiver = e.hands[receiver].length;
                  final cardId = e.hands[sender][0].id;
                  e.khudTransfer(0, receiver);
                  expect(e.hands[sender].length, beforeOwn - 1);
                  expect(e.hands[receiver].length, beforeReceiver + 1);
                  expect(e.hands[receiver].last.id, cardId);
                case Power.lookAndSwap:
                  final o = (e.currentPlayer + 1) % 2;
                  e.lookAndSwapPeek(o, 0);
                  e.lookAndSwap(o, 0, 0);
                case Power.takeAndGive:
                  e.takeAndGive(0, (e.currentPlayer + 1) % 2, 0);
                case Power.kaabDayr:
                  e.startKaabDayr(KaabDayrMode.ownTwo);
                  final player = e.currentPlayer;
                  expect(() => e.kaabDayrPeek((player + 1) % 2, 0),
                      throwsArgumentError);
                  expect(e.kaabDayrPeek(player, 0), isA<GameCard>());
                  expect(e.kaabDayrPeek(player, 1), isA<GameCard>());
                  e.resolveKaabDayr();
                case Power.basra:
                  e.resolveBasra(0);
              }
              located = true;
            } else {
              e.discardDrawn();
              if (e.pendingPower != null) e.skipPower();
            }
          }
        }
        expect(located, isTrue, reason: 'power for $target');
      }
    });
    test('Screw ends after each other player gets one final turn', () {
      final g = GameEngine(seed: 9, playerIds: ['a', 'b', 'c', 'd']);
      g.callScrew();
      for (var i = 0; i < 3; i++) {
        g.drawFromPile();
        g.swap(0);
      }
      expect(g.roundComplete, isTrue);
      expect(g.scoreRound().length, 4);
    });
    test('round ties do not penalize caller; starting player rotates', () {
      final g = GameEngine(seed: 19, playerIds: ['a', 'b']);
      g.callScrew();
      g.drawFromPile();
      g.swap(0);
      expect(g.roundComplete, isTrue);
      final awards = g.scoreRound();
      expect(awards.length, 2);
      g.startNextRound();
      expect(g.currentPlayer, 1);
      expect(g.roundNumber, 2);
    });
    test('Basra match removes a card; miss prepends table card and grows hand',
        () {
      GameEngine prepared({required bool match}) {
        final original = GameEngine(seed: 812, playerIds: ['a', 'b']);
        final json = Map<String, Object?>.from(original.toJson());
        final hands = (json['hands'] as List)
            .map((row) => List<String>.from(row as List))
            .toList();
        final discard = List<String>.from(json['discard'] as List);
        final tableId = discard.last;
        final topCard = deck.firstWhere((c) => c.id == tableId);
        final other = deck.firstWhere(
            (c) => c.kind == CardKind.numeral && c.value != topCard.value);
        hands[0][0] = match ? tableId : other.id;
        json['hands'] = hands;
        return GameEngine.fromJson(Map<String, dynamic>.from(json));
      }

      final success = prepared(match: true);
      final publicTable = success.topDiscard!.id;
      expect(success.attemptBasra(0), isTrue);
      expect(success.hands[0], hasLength(3));
      expect(success.topDiscard!.id, publicTable);
      expect(success.currentPlayer, 1);
      final otherView = success.playerView(1);
      expect(otherView.opponents.single.cardCount, 3);
      expect(otherView.ownKnownCards, hasLength(4));

      final miss = prepared(match: false);
      final received = miss.topDiscard!.id;
      final retainedSelected = miss.hands[0][0].id;
      expect(miss.attemptBasra(0), isFalse);
      expect(miss.hands[0], hasLength(5));
      expect(miss.hands[0].first.id, received);
      expect(miss.hands[0][1].id, retainedSelected);
      expect(miss.currentPlayer, 1);
      expect(miss.playerView(1).opponents.single.cardCount, 5);
    });
    test('Basra is rejected while a drawn card is pending and preserves state',
        () {
      final game = GameEngine(seed: 812, playerIds: ['a', 'b']);
      final actor = game.currentPlayer;
      final drawn = game.drawFromPile();
      final handBefore = game.hands[actor];
      final discardBefore = game.discardPile;
      expect(() => game.attemptBasra(0), throwsStateError);
      // The rejected attempt must not finish the turn or lose the drawn card:
      // the same player can still resolve the pending card normally.
      expect(game.currentPlayer, actor);
      expect(game.pendingCard, drawn);
      expect(game.hands[actor], handBefore);
      expect(game.discardPile, discardBefore);
      game.swap(0);
      expect(game.currentPlayer, isNot(actor));
      expect(game.pendingCard, isNull);
    });
    test('SCREW penalty doubles only when another player is strictly lower',
        () {
      GameEngine finalState(List<int> values) {
        final base = GameEngine(seed: 93, playerIds: ['caller', 'other']);
        final json = Map<String, Object?>.from(base.toJson());
        final ids = <String>[];
        for (final value in values) {
          final card = deck.firstWhere(
              (c) => c.kind == CardKind.numeral && c.value == value);
          ids.add(card.id);
        }
        json['hands'] = [ids.take(4).toList(), ids.skip(4).take(4).toList()];
        json['screwCaller'] = 0;
        json['roundComplete'] = true;
        return GameEngine.fromJson(Map<String, dynamic>.from(json));
      }

      final tie = finalState([1, 1, 1, 1, 1, 1, 1, 1]);
      expect(tie.scoreRound(), [0, 0]);
      final callerSoleLowest = finalState([1, 1, 1, 1, 1, 2, 2, 2]);
      expect(callerSoleLowest.scoreRound(), [0, 7]);
      final lowerOpponent = finalState([2, 2, 2, 2, 1, 1, 1, 1]);
      expect(lowerOpponent.scoreRound(), [16, 0]);
    });
    test('KAAB DAYR mode A inspects one distinct card from every player', () {
      final base = GameEngine(seed: 170, playerIds: ['a', 'b', 'c']);
      final state = Map<String, Object?>.from(base.toJson())
        ..['pendingPower'] = Power.kaabDayr.name;
      final game = GameEngine.fromJson(Map<String, dynamic>.from(state));
      game.startKaabDayr(KaabDayrMode.everyPlayer);
      for (var player = 0; player < 3; player++) {
        expect(game.kaabDayrPeek(player, 1), isA<GameCard>());
        expect(() => game.kaabDayrPeek(player, 2), throwsStateError);
      }
      game.resolveKaabDayr();
      expect(game.pendingPower, isNull);
    });

    test('KAAB DAYR mode B inspects two own cards and rejects opponents', () {
      final base = GameEngine(seed: 171, playerIds: ['a', 'b', 'c']);
      final state = Map<String, Object?>.from(base.toJson())
        ..['pendingPower'] = Power.kaabDayr.name;
      final game = GameEngine.fromJson(Map<String, dynamic>.from(state));
      game.startKaabDayr(KaabDayrMode.ownTwo);
      expect(() => game.kaabDayrPeek(1, 0), throwsArgumentError);
      game.kaabDayrPeek(0, 0);
      game.kaabDayrPeek(0, 1);
      game.resolveKaabDayr();
    });

    test('خُد transfers exact card without replacement and preserves card locations', () {
      final base = GameEngine(seed: 172, playerIds: ['a', 'b', 'c']);
      final state = Map<String, Object?>.from(base.toJson())
        ..['pendingPower'] = Power.khud.name;
      final game = GameEngine.fromJson(Map<String, dynamic>.from(state));
      final identity = game.hands[0][2].id;
      game.khudTransfer(2, 2);
      expect(game.hands[0], hasLength(3));
      expect(game.hands[2], hasLength(5));
      expect(game.hands[2].last.id, identity);
      expect(game.hands.expand((h) => h).map((c) => c.id).toSet().length,
          12);
      expect(() => game.khudTransfer(0, 0), throwsStateError);
    });

    test('Basra same numeral matches across emblems and preserves removed card', () {
      final base = GameEngine(seed: 173, playerIds: ['a', 'b']);
      final hand = base.hands[0];
      final table = base.topDiscard!;
      final match = hand.indexWhere((c) =>
          c.kind == CardKind.numeral &&
          table.kind == CardKind.numeral &&
          c.value == table.value &&
          c.emblem != table.emblem);
      if (match >= 0) {
        expect(base.basraCardsMatch(hand[match], table), isTrue);
        base.attemptBasra(match);
        expect(base.removedCards, contains(hand[match]));
      }
      final specials = deck.where((c) => c.kind == CardKind.command && c.commandName == 'basra').toList();
      expect(base.basraCardsMatch(specials[0], specials[1]), isTrue);
      expect(base.basraCardsMatch(specials[0], deck.firstWhere((c) => c.value == 20)), isFalse);
    });

    test('LOOK & SWAP cannot be skipped after private inspection', () {
      final base = GameEngine(seed: 174, playerIds: ['a', 'b']);
      final state = Map<String, Object?>.from(base.toJson())
        ..['pendingPower'] = Power.lookAndSwap.name;
      final game = GameEngine.fromJson(Map<String, dynamic>.from(state));
      final opponent = (game.currentPlayer + 1) % 2;
      game.lookAndSwapPeek(opponent, 0);
      expect(() => game.skipPower(), throwsStateError);
      game.lookAndSwap(opponent, 0, 0);
      expect(game.pendingPower, isNull);
    });
    test('inspected LOOK & SWAP may be skipped only when the hand is empty',
        () {
      final base = GameEngine(seed: 174, playerIds: ['a', 'b']);
      final state = Map<String, Object?>.from(base.toJson())
        ..['pendingPower'] = Power.lookAndSwap.name;
      final game = GameEngine.fromJson(Map<String, dynamic>.from(state));
      final actor = game.currentPlayer;
      final opponent = (actor + 1) % 2;
      game.lookAndSwapPeek(opponent, 0);
      // Empty the actor hand in the snapshot (Basra/خُد can do this in play):
      // no legal exchange slot exists, so timeout/skip must resolve instead
      // of throwing and stalling the turn forever.
      final emptied = Map<String, Object?>.from(game.toJson());
      (emptied['hands'] as List)[actor] = <String>[];
      final restored = GameEngine.fromJson(Map<String, dynamic>.from(emptied));
      restored.skipPower();
      expect(restored.pendingPower, isNull);
      expect(restored.currentPlayer, isNot(actor));
    });

    test('validates player counts', () {
      expect(() => GameEngine(seed: 0, playerIds: ['a']), throwsArgumentError);
      expect(() => GameEngine(seed: 0, playerIds: ['a', 'a']),
          throwsArgumentError);
    });
  });
}

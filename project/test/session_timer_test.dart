import 'package:flutter_test/flutter_test.dart';
import 'package:screw/config/powers.dart';
import 'package:screw/config/rules.dart';
import 'package:screw/features/game/game_session_controller.dart';

Future<GameSessionController> ready(
    {required int seed, required bool powerOnTop}) async {
  for (var candidateSeed = seed; candidateSeed < seed + 500; candidateSeed++) {
    final session = GameSessionController(
      mode: SessionMode.bots,
      totalPlayers: 2,
      rounds: 3,
      seed: candidateSeed,
      turnTimer: TurnTimer.seconds30,
      turnDurationOverride: const Duration(milliseconds: 25),
      thinkDelayMin: Duration.zero,
      thinkDelayMax: Duration.zero,
      peekDurationOverride: Duration.zero,
    );
    session.selectInitialPeek(0);
    session.selectInitialPeek(1);
    await session.revealInitialPeek();
    if ((powerFor(session.game.drawPile.last) != null) == powerOnTop)
      return session;
    session.dispose();
  }
  throw StateError(
      'Could not find deterministic seed for requested card category');
}

void main() {
  test('expired human turn auto-plays once and resumes progression', () async {
    final s = await ready(seed: 1, powerOnTop: false);
    await Future<void>.delayed(const Duration(milliseconds: 45));
    expect(s.timerExpired, isTrue);
    expect(s.game.pendingCard, isNull);
    expect(
        s.phase,
        anyOf(SessionPhase.playing, SessionPhase.botThinking,
            SessionPhase.passCover, SessionPhase.roundResults));
    expect(s.events.any((e) => e.type == GameEventType.discard), isTrue);
    s.dispose();
  });

  test('pending draw decision is deterministically completed on timeout',
      () async {
    final s = await ready(seed: 2, powerOnTop: false);
    s.drawFromPile();
    expect(s.phase, SessionPhase.drawnCard);
    await Future<void>.delayed(const Duration(milliseconds: 45));
    expect(s.timerExpired, isTrue);
    expect(s.game.pendingCard, isNull);
    expect(s.phase, isNot(SessionPhase.drawnCard));
    s.dispose();
  });

  test(
      'expired unresolved power is skipped deterministically and turn continues',
      () async {
    final game = await ready(seed: 0, powerOnTop: true);
    game.drawFromPile();
    final power = game.pendingCard!;
    game.discardDrawnCard();
    expect(game.game.pendingPower, isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 55));
    expect(game.timerExpired, isTrue);
    expect(game.game.pendingPower, isNull);
    expect(
        game.phase,
        anyOf(SessionPhase.playing, SessionPhase.botThinking,
            SessionPhase.passCover, SessionPhase.roundResults));
    expect(game.events.any((e) => e.type == GameEventType.power), isTrue);
    expect(power.hasPower, isTrue);
    game.dispose();
  });
}

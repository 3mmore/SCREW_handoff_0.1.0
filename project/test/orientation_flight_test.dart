import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw/features/game/game_screens.dart';
import 'package:screw/features/game/game_session_controller.dart';
import 'package:screw/l10n/app_localizations.dart';

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

/// A four-player bots session in the playing phase (human is player 0),
/// so opponent seats are: player 1 top, player 2 left/start, player 3
/// right/end in LTR.
Future<GameSessionController> _playingSession(WidgetTester tester) async {
  final session = GameSessionController(
    mode: SessionMode.bots,
    totalPlayers: 4,
    rounds: 5,
    seed: 4242,
    thinkDelayMin: Duration.zero,
    thinkDelayMax: Duration.zero,
    peekDurationOverride: Duration.zero,
  );
  session.selectInitialPeek(0);
  session.selectInitialPeek(1);
  final reveal = session.revealInitialPeek();
  await tester.pump(const Duration(milliseconds: 1));
  await reveal;
  return session;
}

int _seatTurns(WidgetTester tester, int player) {
  final finder = find.descendant(
      of: find.byKey(ValueKey('seat-$player')),
      matching: find.byType(RotatedBox));
  expect(finder, findsWidgets,
      reason: 'seat $player cards should carry an orientation');
  return tester.widget<RotatedBox>(finder.first).quarterTurns;
}

void main() {
  testWidgets('opponent cards face their own seat inward', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final session = await _playingSession(tester);
    expect(session.phase, SessionPhase.playing);
    await tester.pumpWidget(
        _app(GameSessionScreen(session: session, onHome: () {})));
    await tester.pump();

    // Bottom (viewer/human) cards stay upright; top seat is rotated 180
    // degrees so it faces the top player; side seats point their card
    // tops toward the table center (start seat clockwise, end seat
    // counter-clockwise in LTR).
    expect(_seatTurns(tester, 1), 2, reason: 'top seat faces top player');
    expect(_seatTurns(tester, 2), 1, reason: 'left seat tops toward center');
    expect(_seatTurns(tester, 3), 3, reason: 'right seat tops toward center');
    expect(tester.takeException(), isNull,
        reason: 'rotated seats must not overflow a narrow screen');
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });

  testWidgets('draw flight animates once and is deduped by card id',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final session = await _playingSession(tester);
    expect(session.phase, SessionPhase.playing);
    session.drawFromPile();
    expect(session.pendingDrawRevealed, isNotNull);

    await tester.pumpWidget(
        _app(GameSessionScreen(session: session, onHome: () {})));
    // First frame schedules the pile->hand flight for the drawn card.
    await tester.pump();
    expect(find.byKey(const ValueKey('card-flight')), findsOneWidget);

    // Rebuilds while the same card is pending must not duplicate it.
    await tester.pump();
    expect(find.byKey(const ValueKey('card-flight')), findsOneWidget);

    // The flight is presentation-only and removes itself on completion.
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(find.byKey(const ValueKey('card-flight')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
  });
}

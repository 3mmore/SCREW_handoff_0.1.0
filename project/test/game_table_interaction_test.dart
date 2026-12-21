import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw/features/game/game_screens.dart';
import 'package:screw/features/game/game_session_controller.dart';
import 'package:screw/l10n/app_localizations.dart';

void main() {
  testWidgets('draw pile tap invokes engine and presents the actual pending card', (tester) async {
    final session = GameSessionController(
      mode: SessionMode.bots,
      totalPlayers: 2,
      rounds: 3,
      seed: 712,
      thinkDelayMin: Duration.zero,
      thinkDelayMax: Duration.zero,
      peekDurationOverride: Duration.zero,
    );
    session.selectInitialPeek(0);
    session.selectInitialPeek(1);
    final reveal = session.revealInitialPeek();
    await tester.pump(const Duration(milliseconds: 1));
    await reveal;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: GameSessionScreen(session: session, onHome: () {}),
    ));
    expect(session.phase, SessionPhase.playing);
    expect(find.byKey(const ValueKey('draw-pile')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('draw-pile')));
    await tester.pump();
    expect(session.phase, SessionPhase.drawnCard);
    expect(session.pendingCard, isNotNull);
    expect(session.pendingDrawRevealed, session.pendingCard);
    expect(find.byKey(ValueKey('pending-${session.pendingCard!.id}')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Pass & Play handoff replaces the table after clearing temporary peeks', (tester) async {
    final session = GameSessionController(mode: SessionMode.passAndPlay, totalPlayers: 2, rounds: 3, seed: 18, peekDurationOverride: Duration.zero);
    session.selectInitialPeek(0);
    session.selectInitialPeek(1);
    final reveal = session.revealInitialPeek();
    await tester.pump(const Duration(milliseconds: 1));
    await reveal;
    expect(session.phase, SessionPhase.passCover);
    expect(session.visibleOwnSlots, isEmpty);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: GameSessionScreen(session: session, onHome: () {}),
    ));
    expect(find.byKey(const ValueKey('draw-pile')), findsNothing);
    expect(find.text('Pass the device to the next player'), findsOneWidget);
    expect(find.text('Player Two'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

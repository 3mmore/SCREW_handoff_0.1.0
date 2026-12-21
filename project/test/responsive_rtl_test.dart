import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw/features/game/game_screens.dart';
import 'package:screw/features/game/game_session_controller.dart';
import 'package:screw/features/online/online_client.dart';
import 'package:screw/features/online/online_screens.dart';
import 'package:screw/l10n/app_localizations.dart';

Widget _app(Locale locale, Widget home) => MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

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

void main() {
  group('onlineHandCardWidth', () {
    test('fits the whole hand inside the available width', () {
      // Footprint per card is width + 10 (container + gesture padding).
      for (final available in [280.0, 300.0, 320.0, 360.0]) {
        for (final count in [4, 5, 6, 7]) {
          final width = onlineHandCardWidth(available, count);
          expect(width * count + count * 10, lessThanOrEqualTo(available),
              reason: 'available=$available count=$count width=$width');
          expect(width, inInclusiveRange(20.0, 76.0));
        }
      }
    });

    test('keeps the previous size for a normal four-card hand on wide screens',
        () {
      expect(onlineHandCardWidth(360, 4), 76);
      expect(onlineHandCardWidth(300, 4), 65);
    });

    test('degenerate hand counts do not divide by zero', () {
      expect(onlineHandCardWidth(300, 0), 76);
      expect(onlineHandCardWidth(0, 4), 20);
    });
  });

  group('reconnectDelay', () {
    test('backs off exponentially and caps at 30 seconds', () {
      expect(OnlineClient.reconnectDelay(0), const Duration(seconds: 1));
      expect(OnlineClient.reconnectDelay(1), const Duration(seconds: 2));
      expect(OnlineClient.reconnectDelay(2), const Duration(seconds: 4));
      expect(OnlineClient.reconnectDelay(3), const Duration(seconds: 8));
      expect(OnlineClient.reconnectDelay(4), const Duration(seconds: 16));
      expect(OnlineClient.reconnectDelay(5), const Duration(seconds: 30));
      expect(OnlineClient.reconnectDelay(99), const Duration(seconds: 30));
      expect(OnlineClient.reconnectDelay(-3), const Duration(seconds: 1));
    });
  });

  // A 320x640 logical surface is a small portrait phone. The local table
  // must lay out in both locales without a RenderFlex overflow, with the
  // seating mirrored by directionality in Arabic.
  for (final locale in [const Locale('ar'), const Locale('en')]) {
    testWidgets('local table fits a narrow ${locale.languageCode} screen',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final session = await _playingSession(tester);
      expect(session.phase, SessionPhase.playing);
      await tester.pumpWidget(_app(
        locale,
        GameSessionScreen(session: session, onHome: () {}),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('draw-pile')), findsOneWidget);
      expect(
        Directionality.of(
            tester.element(find.byKey(const ValueKey('draw-pile')))),
        locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}

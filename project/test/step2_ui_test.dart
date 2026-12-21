import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screw/features/step2/screw_screens.dart';
import 'package:screw/l10n/app_localizations.dart';

void main() {
  testWidgets('home exposes Stitch mode actions and English locale',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate
      ],
      home: ScrewHomeScreen(
          onLanguage: (_) {}, onOpenLogin: () {}, onOpen: (_) {}),
    ));
    expect(find.text('Play vs Bots'), findsOneWidget);
    expect(find.text('Pass & Play'), findsOneWidget);
    expect(find.text('Create Room'), findsOneWidget);
    expect(find.text('Join Room'), findsOneWidget);
    expect(find.text('Settings & Rules'), findsOneWidget);
  });

  testWidgets('home labels localize to Arabic and select RTL direction',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate
      ],
      home: ScrewHomeScreen(
          onLanguage: (_) {}, onOpenLogin: () {}, onOpen: (_) {}),
    ));
    expect(find.text('العب ضد الروبوتات'), findsOneWidget);
    expect(find.text('إنشاء غرفة'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('العب ضد الروبوتات'))),
        TextDirection.rtl);
  });

  testWidgets(
      'login keeps Guest working and clearly disables unconfigured Google auth',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate
      ],
      home: ScrewLoginScreen(onLanguage: (_) {}, onGuest: () {}, onHome: () {}),
    ));
    expect(find.text('Continue as Guest'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Facebook'), findsNothing);
    expect(find.text('Continue with Apple'), findsNothing);
    expect(
        find.textContaining(
            'Google sign-in is disabled until OAuth credentials'),
        findsOneWidget);
    final googleButton = tester.widget<OutlinedButton>(find.ancestor(
      of: find.text('Continue with Google'),
      matching: find.byType(OutlinedButton),
    ));
    expect(googleButton.onPressed, isNull);
  });
}

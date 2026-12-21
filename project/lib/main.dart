import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio/screw_audio.dart';
import 'features/step2/screw_screens.dart';
import 'features/game/game_screens.dart';
import 'features/game/game_session_controller.dart';
import 'features/online/online_screens.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      const [DeviceOrientation.portraitUp]);
  // Restore persisted mute/volume before the first sound icon or cue is shown.
  await ScrewAudio.instance.ensureLoaded();
  runApp(const ScrewApp());
}

enum _AppStage { splash, login, home }

class ScrewApp extends StatefulWidget {
  const ScrewApp({super.key});
  @override
  State<ScrewApp> createState() => _ScrewAppState();
}

class _ScrewAppState extends State<ScrewApp> {
  Locale _locale = const Locale('en');
  _AppStage _stage = _AppStage.splash;

  @override
  void initState() {
    super.initState();
    _loadLocale();
  }

  Future<void> _loadLocale() async {
    final preferences = await SharedPreferences.getInstance();
    final language = preferences.getString('languageCode');
    if (!mounted) return;
    setState(() {
      if (language == 'ar' || language == 'en') _locale = Locale(language!);
    });
  }

  Future<void> _setLocale(Locale locale) async {
    setState(() => _locale = locale);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('languageCode', locale.languageCode);
  }

  void _openPage(BuildContext context, ScrewPage page) {
    if (page == ScrewPage.modeSetup || page == ScrewPage.passPlay) {
      final mode = page == ScrewPage.modeSetup
          ? SessionMode.bots
          : SessionMode.passAndPlay;
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (setupContext) => BotGameSetupScreen(
                mode: mode,
                onBack: () => Navigator.of(setupContext).pop(),
                onStart: (config) {
                  final session = GameSessionController(
                    mode: config.mode,
                    totalPlayers: config.players,
                    rounds: config.rounds,
                    seed: DateTime.now().microsecondsSinceEpoch,
                    botLevel: config.botLevel,
                    turnTimer: config.turnTimer,
                  );
                  Navigator.of(setupContext)
                      .pushReplacement(MaterialPageRoute<void>(
                          builder: (gameContext) => GameSessionScreen(
                                session: session,
                                onHome: () => Navigator.of(gameContext)
                                    .popUntil((route) => route.isFirst),
                              )));
                },
              )));
      return;
    }
    if (page == ScrewPage.createRoom || page == ScrewPage.joinRoom) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (roomContext) => OnlineHubScreen(
          onBack: () => Navigator.of(roomContext).pop(),
          initialTab: 0,
          startInJoinMode: page == ScrewPage.joinRoom,
        ),
      ));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (pageContext) => ScrewReferenceScreen(
              page: page,
              onBack: () => Navigator.of(pageContext).pop(),
              onOpen: (next) => _openPage(pageContext, next),
              onLanguage: _setLocale,
            )));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: _locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: screwNavy,
          colorScheme: const ColorScheme.dark(
              primary: screwGold,
              onPrimary: screwNavy,
              surface: screwNavy,
              onSurface: screwIvory),
          fontFamily: 'Inter',
        ),
        home: Builder(
            builder: (context) => switch (_stage) {
                  _AppStage.splash => ScrewSplashScreen(onComplete: () {
                      if (mounted) setState(() => _stage = _AppStage.login);
                    }),
                  _AppStage.login => ScrewLoginScreen(
                      onLanguage: _setLocale,
                      onGuest: () => setState(() => _stage = _AppStage.home),
                      onHome: () => setState(() => _stage = _AppStage.home),
                    ),
                  _AppStage.home => ScrewHomeScreen(
                      onLanguage: _setLocale,
                      onOpenLogin: () =>
                          setState(() => _stage = _AppStage.login),
                      onOpen: (page) => _openPage(context, page),
                    ),
                }),
      );
}

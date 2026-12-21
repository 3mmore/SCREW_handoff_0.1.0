import 'dart:async';
import 'package:flutter/material.dart';
import '../../audio/screw_audio.dart';
import '../../l10n/app_localizations.dart';

const screwFelt = Color(0xFF0B3D2E);
const screwVignette = Color(0xFF062218);
const screwNavy = Color(0xFF0A1128);
const screwGold = Color(0xFFD4AF37);
const screwGoldLight = Color(0xFFF4E3A1);
const screwGoldDark = Color(0xFF8A6D1F);
const screwIvory = Color(0xFFF5EFE0);
const screwMuted = Color(0xFFA8B0A5);
const cardIvory = Color(0xFFFAF6EC);

class ScrewSplashScreen extends StatefulWidget {
  const ScrewSplashScreen({super.key, required this.onComplete});
  final VoidCallback onComplete;
  @override
  State<ScrewSplashScreen> createState() => _ScrewSplashScreenState();
}

class _ScrewSplashScreenState extends State<ScrewSplashScreen> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1100), widget.onComplete);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const _Crest(size: 142),
      const SizedBox(height: 20),
      Text(l.appTitle,
          style: const TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: 32,
              letterSpacing: 4,
              color: screwGold,
              fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      Text('سكرو',
          textDirection: TextDirection.rtl,
          style: const TextStyle(
              fontFamily: 'Cairo', fontSize: 18, color: screwGoldLight)),
      const SizedBox(height: 38),
      const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
              strokeWidth: 1.5, color: screwGoldDark)),
      const SizedBox(height: 12),
      Text(l.splash,
          style: const TextStyle(
              color: screwMuted, fontSize: 12, letterSpacing: .3)),
    ])))));
  }
}

class ScrewLoginScreen extends StatelessWidget {
  const ScrewLoginScreen(
      {super.key,
      required this.onLanguage,
      required this.onGuest,
      required this.onHome});
  final ValueChanged<Locale> onLanguage;
  final VoidCallback onGuest;
  final VoidCallback onHome;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: Center(
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 24),
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 390),
                            child: Column(children: [
                              const _Crest(size: 108),
                              const SizedBox(height: 24),
                              Text(l.login,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontFamily: 'PlayfairDisplay',
                                      fontSize: 27,
                                      color: screwIvory,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 8),
                              Text(l.guestNote,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: screwMuted, fontSize: 14)),
                              const SizedBox(height: 30),
                              _AuthButton(
                                  label: l.guest,
                                  icon: Icons.person_outline,
                                  primary: true,
                                  onPressed: onGuest),
                              const SizedBox(height: 11),
                              _AuthButton(
                                  label: l.google,
                                  icon: Icons.g_mobiledata,
                                  onPressed: null),
                              const SizedBox(height: 8),
                              Text(l.authNotice,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: screwMuted,
                                      fontSize: 12,
                                      height: 1.4)),
                              const SizedBox(height: 22),
                              _LanguageChooser(onChanged: onLanguage),
                              const SizedBox(height: 18),
                              Wrap(spacing: 20, children: [
                                TextButton(
                                    onPressed: () =>
                                        _authInfo(context, l.terms),
                                    child: Text(l.terms,
                                        style: const TextStyle(
                                            color: screwMuted, fontSize: 12))),
                                TextButton(
                                    onPressed: () =>
                                        _authInfo(context, l.privacy),
                                    child: Text(l.privacy,
                                        style: const TextStyle(
                                            color: screwMuted, fontSize: 12)))
                              ]),
                              TextButton(
                                  onPressed: onHome,
                                  child: Text(l.home,
                                      style: const TextStyle(
                                          color: screwGoldDark))),
                            ])))))));
  }
}

class ScrewHomeScreen extends StatefulWidget {
  const ScrewHomeScreen(
      {super.key,
      required this.onLanguage,
      required this.onOpenLogin,
      required this.onOpen});
  final ValueChanged<Locale> onLanguage;
  final VoidCallback onOpenLogin;
  final ValueChanged<ScrewPage> onOpen;
  @override
  State<ScrewHomeScreen> createState() => _ScrewHomeScreenState();
}

class _ScrewHomeScreenState extends State<ScrewHomeScreen> {
  bool _sound = true;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                                minHeight: box.maxHeight - 36, maxWidth: 430),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(children: [
                                  Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                          color: screwNavy,
                                          borderRadius:
                                              BorderRadius.circular(30),
                                          border: Border.all(
                                              color: screwGoldDark.withValues(
                                                  alpha: .5))),
                                      child: Row(children: [
                                        Container(
                                            width: 7,
                                            height: 7,
                                            decoration: const BoxDecoration(
                                                color: Color(0xFF2ECC71),
                                                shape: BoxShape.circle)),
                                        const SizedBox(width: 8),
                                        Text(l.tableReady,
                                            style: const TextStyle(
                                                color: screwMuted,
                                                fontSize: 11))
                                      ])),
                                  const Spacer(),
                                  _LanguageChooser(
                                      onChanged: widget.onLanguage,
                                      compact: true),
                                ]),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 26),
                                    child: Column(children: [
                                      const _Crest(size: 126),
                                      const SizedBox(height: 12),
                                      const Text('SCREW',
                                          style: TextStyle(
                                              fontFamily: 'PlayfairDisplay',
                                              color: screwGold,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 5,
                                              fontSize: 30)),
                                      const SizedBox(height: 1),
                                      const Text('سكرو',
                                          textDirection: TextDirection.rtl,
                                          style: TextStyle(
                                              fontFamily: 'Cairo',
                                              color: screwGoldLight,
                                              fontSize: 16)),
                                    ])),
                                Column(children: [
                                  _GoldAction(
                                      label: l.playBots,
                                      icon: Icons.smart_toy_outlined,
                                      onPressed: () =>
                                          widget.onOpen(ScrewPage.modeSetup)),
                                  const SizedBox(height: 12),
                                  Row(children: [
                                    Expanded(
                                        child: _DarkAction(
                                            label: l.passPlay,
                                            icon: Icons.groups_2_outlined,
                                            onPressed: () => widget
                                                .onOpen(ScrewPage.passPlay))),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: _DarkAction(
                                            label: l.createRoom,
                                            icon: Icons.add_circle_outline,
                                            onPressed: () => widget
                                                .onOpen(ScrewPage.createRoom))),
                                  ]),
                                  const SizedBox(height: 12),
                                  _DarkAction(
                                      label: l.joinRoom,
                                      icon: Icons.meeting_room_outlined,
                                      highlight: true,
                                      onPressed: () =>
                                          widget.onOpen(ScrewPage.joinRoom)),
                                  const SizedBox(height: 12),
                                  _DarkAction(
                                      label: l.settingsRules,
                                      icon: Icons.tune_rounded,
                                      trailing: true,
                                      onPressed: () =>
                                          widget.onOpen(ScrewPage.settings)),
                                ]),
                                Padding(
                                    padding: const EdgeInsets.only(top: 22),
                                    child: Row(children: [
                                      InkWell(
                                          onTap: widget.onOpenLogin,
                                          borderRadius:
                                              BorderRadius.circular(30),
                                          child: Container(
                                              padding:
                                                  const EdgeInsets.fromLTRB(
                                                      5, 5, 12, 5),
                                              decoration: BoxDecoration(
                                                  color: screwNavy.withValues(
                                                      alpha: .62),
                                                  borderRadius:
                                                      BorderRadius.circular(30),
                                                  border: Border.all(
                                                      color: screwGoldDark
                                                          .withValues(
                                                              alpha: .45))),
                                              child: Row(children: [
                                                CircleAvatar(
                                                    radius: 14,
                                                    backgroundColor: screwGold,
                                                    child: Text(
                                                        String.fromCharCode(l
                                                            .guestName
                                                            .runes
                                                            .first),
                                                        style: const TextStyle(
                                                            color: screwNavy,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700))),
                                                const SizedBox(width: 8),
                                                Text(l.guestName,
                                                    style: const TextStyle(
                                                        color: screwIvory,
                                                        fontSize: 13))
                                              ]))),
                                      const Spacer(),
                                      IconButton(
                                          onPressed: () =>
                                              setState(() => _sound = !_sound),
                                          tooltip: l.soundEffects,
                                          icon: Icon(
                                              _sound
                                                  ? Icons.volume_up_rounded
                                                  : Icons.volume_off_rounded,
                                              color: screwIvory),
                                          style: IconButton.styleFrom(
                                              backgroundColor: screwNavy,
                                              side: const BorderSide(
                                                  color: screwGoldDark))),
                                    ])),
                              ],
                            ),
                          ),
                        )))));
  }
}

enum ScrewPage {
  table,
  power,
  rules,
  settings,
  modeSetup,
  passPlay,
  createRoom,
  joinRoom
}

class ScrewReferenceScreen extends StatelessWidget {
  const ScrewReferenceScreen(
      {super.key,
      required this.page,
      required this.onBack,
      required this.onOpen,
      required this.onLanguage});
  final ScrewPage page;
  final VoidCallback onBack;
  final ValueChanged<ScrewPage> onOpen;
  final ValueChanged<Locale> onLanguage;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return switch (page) {
      ScrewPage.table => _TableScreen(
          onBack: onBack, onOpenPower: () => onOpen(ScrewPage.power)),
      ScrewPage.power => _PowerStateScreen(onBack: onBack),
      ScrewPage.rules => _RulesScreen(onBack: onBack),
      ScrewPage.settings => _SettingsScreen(
          onBack: onBack,
          onLanguage: onLanguage,
          onOpenRules: () => onOpen(ScrewPage.rules)),
      ScrewPage.modeSetup =>
        _MissingReferenceScreen(title: l.modeSetup, onBack: onBack),
      ScrewPage.passPlay =>
        _MissingReferenceScreen(title: l.passPlay, onBack: onBack),
      ScrewPage.createRoom =>
        _MissingReferenceScreen(title: l.createRoom, onBack: onBack),
      ScrewPage.joinRoom =>
        _MissingReferenceScreen(title: l.joinRoom, onBack: onBack),
    };
  }
}

class _MissingReferenceScreen extends StatelessWidget {
  const _MissingReferenceScreen({required this.title, required this.onBack});
  final String title;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: _PageFrame(
                    title: title,
                    onBack: onBack,
                    child: Center(
                        child: _InfoPanel(
                            icon: Icons.design_services_outlined,
                            title: title,
                            subtitle: l.designRefMissing))))));
  }
}

class _TableScreen extends StatelessWidget {
  const _TableScreen({required this.onBack, required this.onOpenPower});
  final VoidCallback onBack;
  final VoidCallback onOpenPower;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                    child: Column(children: [
                      Row(children: [
                        IconButton(
                            onPressed: onBack,
                            icon: const Icon(Icons.arrow_back_ios_new,
                                color: screwGold)),
                        const Text('SCREW',
                            style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                color: screwGold,
                                letterSpacing: 2)),
                        IconButton(
                            tooltip: l.powerGuide,
                            onPressed: onOpenPower,
                            icon: const Icon(Icons.auto_awesome,
                                color: screwGold)),
                        const Spacer(),
                        Text(l.roundTurn(2, 4),
                            style: const TextStyle(
                                color: screwIvory, fontSize: 12)),
                        IconButton(
                            tooltip: l.paused,
                            onPressed: () =>
                                _authInfo(context, l.designRefMissing),
                            icon: const Icon(Icons.pause_circle_outline,
                                color: screwGold))
                      ]),
                      const SizedBox(height: 4),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _Seat(
                                name: l.playerLayla,
                                score: 18,
                                count: 4,
                                horizontal: true,
                                active: true)
                          ]),
                      const SizedBox(height: 12),
                      Expanded(
                          child: Row(children: [
                        _Seat(
                            name: l.playerOmar,
                            score: 14,
                            count: 4,
                            horizontal: false),
                        Expanded(
                            child: Center(
                                child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                        color: const Color(0x50062218),
                                        borderRadius: BorderRadius.circular(28),
                                        border: Border.all(
                                            color: const Color(0x478A6D1F))),
                                    child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const _CardBack(
                                                    width: 68, height: 96),
                                                const SizedBox(height: 5),
                                                Text(l.deckCount(28),
                                                    style: const TextStyle(
                                                        color: screwMuted,
                                                        fontSize: 10))
                                              ]),
                                          const SizedBox(width: 16),
                                          Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const _FaceCard(
                                                    value: '6',
                                                    emblem: '☾',
                                                    width: 68,
                                                    height: 96),
                                                const SizedBox(height: 5),
                                                Text(l.discard,
                                                    style: const TextStyle(
                                                        color: screwMuted,
                                                        fontSize: 10))
                                              ]),
                                        ])))),
                        _Seat(
                            name: l.playerNora,
                            score: 22,
                            count: 4,
                            horizontal: false),
                      ])),
                      const SizedBox(height: 6),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(
                                radius: 13,
                                backgroundColor: screwGold,
                                child: Text(
                                    String.fromCharCode(
                                        l.playerKarim.runes.first),
                                    style: const TextStyle(
                                        color: screwNavy,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11))),
                            const SizedBox(width: 7),
                            Text(l.playerKarim,
                                style: const TextStyle(
                                    color: screwIvory,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(width: 8),
                            Text(l.yourTurn,
                                style: const TextStyle(
                                    color: screwGoldLight, fontSize: 11))
                          ]),
                      const SizedBox(height: 5),
                      Text(l.yourCards,
                          style:
                              const TextStyle(color: screwMuted, fontSize: 11)),
                      const SizedBox(height: 6),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            _CardBack(width: 62, height: 87),
                            SizedBox(width: 5),
                            _CardBack(width: 62, height: 87),
                            SizedBox(width: 5),
                            _CardBack(width: 62, height: 87),
                            SizedBox(width: 5),
                            _CardBack(width: 62, height: 87)
                          ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: _DarkAction(
                                label: l.swap,
                                icon: Icons.swap_horiz,
                                onPressed: () =>
                                    _authInfo(context, l.tablePreviewNotice))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: _DarkAction(
                                label: l.callScrew,
                                icon: Icons.layers_outlined,
                                highlight: true,
                                onPressed: () =>
                                    _authInfo(context, l.tablePreviewNotice)))
                      ]),
                    ])))));
  }
}

class _PowerStateScreen extends StatelessWidget {
  const _PowerStateScreen({required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: _PageFrame(
                    title: l.powerGuide,
                    onBack: onBack,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                  color: const Color(0x553C2D13),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: const Color(0xFFFFB547))),
                              child: Column(children: [
                                Text(l.chooseCards,
                                    style: const TextStyle(
                                        color: screwGoldLight,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 12),
                                Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: const [
                                      _FaceCard(
                                          value: '11',
                                          emblem: '♛',
                                          width: 70,
                                          height: 102,
                                          glow: true),
                                      SizedBox(width: 16),
                                      Icon(Icons.swap_horiz,
                                          color: Color(0xFFFFB547), size: 28),
                                      SizedBox(width: 16),
                                      _FaceCard(
                                          value: '7',
                                          emblem: '☼',
                                          width: 70,
                                          height: 102,
                                          glow: true)
                                    ])
                              ])),
                          const SizedBox(height: 16),
                          _InfoPanel(
                              icon: Icons.visibility_outlined,
                              title: l.peek,
                              subtitle: l.chooseCards),
                          const SizedBox(height: 10),
                          _InfoPanel(
                              icon: Icons.swap_horiz,
                              title: l.blindSwap,
                              subtitle: l.chooseCards),
                          const Spacer(),
                          Row(children: [
                            Expanded(
                                child: _DarkAction(
                                    label: l.skipPower,
                                    icon: Icons.close,
                                    onPressed: onBack)),
                            const SizedBox(width: 10),
                            Expanded(
                                child: _GoldAction(
                                    label: l.confirmSwap,
                                    icon: Icons.check,
                                    onPressed: onBack))
                          ]),
                        ])))));
  }
}

class _RulesScreen extends StatelessWidget {
  const _RulesScreen({required this.onBack});
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: _PageFrame(
                    title: l.rulesTitle,
                    onBack: onBack,
                    child: ListView(children: [
                      Text(l.howToPlay,
                          style: const TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontSize: 22,
                              color: screwGoldLight)),
                      const SizedBox(height: 12),
                      _RuleStep(
                          number: '1',
                          title: l.dealPeekTitle,
                          body: l.dealPeekBody),
                      _RuleStep(
                          number: '2',
                          title: l.drawSwapTitle,
                          body: l.drawSwapBody),
                      _RuleStep(
                          number: '3', title: l.screwTitle, body: l.screwBody),
                      _RuleStep(
                          number: '4',
                          title: l.scoringTitle,
                          body: l.scoringBody),
                      const SizedBox(height: 12),
                      Text(l.cardReference,
                          style: const TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              fontSize: 20,
                              color: screwGoldLight)),
                      const SizedBox(height: 8),
                      for (final row in [
                        (l.peek, '7–8', l.peek),
                        (l.spy, '9–10', l.spy),
                        (l.blindSwap, '11–12', l.blindSwap),
                        (l.lookSwap, '13', l.lookSwap),
                        (l.wildCard, '0', l.wildPoints),
                        (l.penaltyCard, '+15', l.penaltyPoints)
                      ])
                        _CardGuideRow(
                            title: row.$1, value: row.$2, description: row.$3),
                    ])))));
  }
}

class _SettingsScreen extends StatefulWidget {
  const _SettingsScreen(
      {required this.onBack,
      required this.onLanguage,
      required this.onOpenRules});
  final VoidCallback onBack;
  final ValueChanged<Locale> onLanguage;
  final VoidCallback onOpenRules;
  @override
  State<_SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsScreen> {
  // Sound Effects drives the real ScrewAudio service (persisted mute),
  // not a preview-only local boolean.
  bool sound = !ScrewAudio.instance.muted, music = true, haptics = true;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        body: _FeltBackground(
            child: SafeArea(
                child: _PageFrame(
                    title: l.settingsTitle,
                    onBack: widget.onBack,
                    child: ListView(children: [
                      Text(l.tableLanguage,
                          style: const TextStyle(
                              color: screwMuted,
                              fontSize: 12,
                              letterSpacing: 1)),
                      const SizedBox(height: 8),
                      _LanguageChooser(onChanged: widget.onLanguage),
                      const SizedBox(height: 22),
                      Text(l.audioHaptics,
                          style: const TextStyle(
                              color: screwMuted,
                              fontSize: 12,
                              letterSpacing: 1)),
                      const SizedBox(height: 6),
                      _SettingToggle(
                          icon: Icons.volume_up,
                          label: l.soundEffects,
                          value: sound,
                          onChanged: (v) => setState(() {
                                sound = v;
                                ScrewAudio.instance.muted = !v;
                              })),
                      _SettingToggle(
                          icon: Icons.music_note,
                          label: l.ambientMusic,
                          value: music,
                          onChanged: (v) => setState(() => music = v)),
                      _SettingToggle(
                          icon: Icons.vibration,
                          label: l.cardHaptics,
                          value: haptics,
                          onChanged: (v) => setState(() => haptics = v)),
                      const SizedBox(height: 18),
                      Text(l.tableFelt,
                          style: const TextStyle(
                              color: screwMuted,
                              fontSize: 12,
                              letterSpacing: 1)),
                      const SizedBox(height: 8),
                      _InfoPanel(
                          icon: Icons.palette_outlined,
                          title: l.emeraldClassic,
                          subtitle: l.tableFelt),
                      const SizedBox(height: 12),
                      InkWell(
                          onTap: widget.onOpenRules,
                          child: _InfoPanel(
                              icon: Icons.menu_book_outlined,
                              title: l.rulesTitle,
                              subtitle: l.cardReference)),
                      const SizedBox(height: 12),
                      _InfoPanel(
                          icon: Icons.info_outline,
                          title: l.aboutScrew,
                          subtitle: l.versionLabel),
                    ])))));
  }
}

class _FeltBackground extends StatelessWidget {
  const _FeltBackground({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
      decoration: const BoxDecoration(
          gradient: RadialGradient(
              center: Alignment(0, -.15),
              radius: 1.25,
              colors: [screwFelt, screwVignette, screwNavy],
              stops: [.05, .6, 1])),
      child: child);
}

class _Crest extends StatelessWidget {
  const _Crest({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .08),
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: screwNavy,
          border: Border.all(color: screwGold, width: 1.5),
          boxShadow: const [
            BoxShadow(
                color: Color(0x99020C08), blurRadius: 22, offset: Offset(0, 10))
          ]),
      child: ClipOval(
          child: Image.asset('assets/brand/screw_crest.jpg',
              fit: BoxFit.cover, filterQuality: FilterQuality.medium)));
}

class _LanguageChooser extends StatelessWidget {
  const _LanguageChooser({required this.onChanged, this.compact = false});
  final ValueChanged<Locale> onChanged;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: screwNavy,
            border: Border.all(color: screwGoldDark.withValues(alpha: .6)),
            borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _LangChip(
              label: compact ? 'EN' : AppLocalizations.of(context)!.english,
              arabic: false,
              selected: !isArabic,
              onTap: () => onChanged(const Locale('en'))),
          _LangChip(
              label: compact
                  ? AppLocalizations.of(context)!.languageShortArabic
                  : AppLocalizations.of(context)!.arabic,
              arabic: true,
              selected: isArabic,
              onTap: () => onChanged(const Locale('ar'))),
        ]));
  }
}

class _LangChip extends StatelessWidget {
  const _LangChip(
      {required this.label,
      required this.selected,
      required this.onTap,
      required this.arabic});
  final String label;
  final bool selected, arabic;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
              color: selected ? screwGold : Colors.transparent,
              borderRadius: BorderRadius.circular(24)),
          child: Text(label,
              style: TextStyle(
                  color: selected ? screwNavy : screwMuted,
                  fontFamily: arabic ? 'Cairo' : null,
                  fontSize: 11,
                  fontWeight: FontWeight.w600))));
}

class _GoldAction extends StatelessWidget {
  const _GoldAction(
      {required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 56,
      width: double.infinity,
      child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [screwGoldLight, screwGold, screwGoldDark]),
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                    color: Color(0xAA020C08),
                    blurRadius: 16,
                    offset: Offset(0, 8))
              ]),
          child: ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, color: screwNavy),
              label: Text(label,
                  style: const TextStyle(
                      color: screwNavy,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))))));
}

class _DarkAction extends StatelessWidget {
  const _DarkAction(
      {required this.label,
      required this.icon,
      required this.onPressed,
      this.highlight = false,
      this.trailing = false});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool highlight, trailing;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 50,
      width: double.infinity,
      child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
              backgroundColor: screwNavy,
              foregroundColor: highlight ? screwGold : screwIvory,
              side: BorderSide(
                  color: highlight
                      ? screwGoldDark
                      : screwGoldDark.withValues(alpha: .65)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 19, color: screwGold),
            const SizedBox(width: 8),
            Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600))),
            if (trailing) const Spacer(),
            if (trailing) const Icon(Icons.chevron_right, size: 18)
          ])));
}

class _AuthButton extends StatelessWidget {
  const _AuthButton(
      {required this.label,
      required this.icon,
      required this.onPressed,
      this.primary = false});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon, size: 21),
          label:
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          style: OutlinedButton.styleFrom(
              foregroundColor: primary ? screwNavy : screwIvory,
              backgroundColor:
                  primary ? screwGold : screwFelt.withValues(alpha: .25),
              side: BorderSide(color: primary ? screwGold : screwGoldDark),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13)))));
}

class _PageFrame extends StatelessWidget {
  const _PageFrame(
      {required this.title, required this.onBack, required this.child});
  final String title;
  final VoidCallback onBack;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(children: [
        Row(children: [
          IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_ios_new, color: screwGold)),
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontFamily: 'PlayfairDisplay',
                      fontSize: 21,
                      color: screwIvory,
                      fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 14),
        Expanded(child: child)
      ]));
}

class _InfoPanel extends StatelessWidget {
  const _InfoPanel(
      {required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: screwNavy.withValues(alpha: .92),
          border: Border.all(color: screwGoldDark.withValues(alpha: .55)),
          borderRadius: BorderRadius.circular(13)),
      child: Row(children: [
        Icon(icon, color: screwGold, size: 20),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  color: screwIvory, fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(subtitle,
              style: const TextStyle(color: screwMuted, fontSize: 12))
        ]))
      ]));
}

class _RuleStep extends StatelessWidget {
  const _RuleStep(
      {required this.number, required this.title, required this.body});
  final String number, title, body;
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: screwNavy,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: screwGoldDark.withValues(alpha: .5))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
            radius: 13,
            backgroundColor: screwGold,
            child: Text(_localizedDigits(context, number),
                style: const TextStyle(
                    color: screwNavy,
                    fontWeight: FontWeight.w700,
                    fontSize: 12))),
        const SizedBox(width: 10),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  color: screwGoldLight, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(body,
              style:
                  const TextStyle(color: screwMuted, fontSize: 12, height: 1.4))
        ]))
      ]));
}

class _CardGuideRow extends StatelessWidget {
  const _CardGuideRow(
      {required this.title, required this.value, required this.description});
  final String title, value, description;
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
          color: screwNavy.withValues(alpha: .8),
          borderRadius: BorderRadius.circular(9)),
      child: Row(children: [
        SizedBox(
            width: 44,
            child: Text(_localizedDigits(context, value),
                style: const TextStyle(
                    color: screwGold, fontWeight: FontWeight.w700))),
        Expanded(
            child: Text(title,
                style: const TextStyle(color: screwIvory, fontSize: 12))),
        Text(description,
            style: const TextStyle(color: screwMuted, fontSize: 10))
      ]));
}

class _SettingToggle extends StatelessWidget {
  const _SettingToggle(
      {required this.icon,
      required this.label,
      required this.value,
      required this.onChanged});
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(icon, color: screwGold),
      title:
          Text(label, style: const TextStyle(color: screwIvory, fontSize: 14)),
      value: value,
      activeColor: screwGold,
      onChanged: onChanged);
}

class _Seat extends StatelessWidget {
  const _Seat(
      {required this.name,
      required this.score,
      required this.count,
      required this.horizontal,
      this.active = false});
  final String name;
  final int score, count;
  final bool horizontal, active;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
          color: screwNavy.withValues(alpha: .8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: active ? screwGold : screwGoldDark.withValues(alpha: .55),
              width: active ? 1.5 : .8),
          boxShadow: active
              ? const [BoxShadow(color: Color(0x55D4AF37), blurRadius: 12)]
              : null),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircleAvatar(
            radius: 15,
            backgroundColor: active ? screwGold : screwFelt,
            child: Text(String.fromCharCode(name.runes.first),
                style: const TextStyle(
                    color: screwIvory,
                    fontSize: 11,
                    fontWeight: FontWeight.w700))),
        const SizedBox(height: 3),
        Text(name,
            style: const TextStyle(color: screwIvory, fontSize: 10),
            maxLines: 1),
        Text(_localizedDigits(context, '$score'),
            style: const TextStyle(color: screwGoldLight, fontSize: 10)),
        const SizedBox(height: 3),
        if (horizontal)
          Row(
              children: List.generate(
                  count,
                  (_) => const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 1),
                      child: _MiniBack())))
        else
          Column(
              children: List.generate(
                  count,
                  (_) => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 1),
                      child: _MiniBack())))
      ]));
}

class _MiniBack extends StatelessWidget {
  const _MiniBack();
  @override
  Widget build(BuildContext context) => Container(
      width: 15,
      height: 21,
      decoration: BoxDecoration(
          color: screwNavy,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: screwGoldDark),
          gradient: const LinearGradient(colors: [screwFelt, screwNavy])));
}

class _CardBack extends StatelessWidget {
  const _CardBack({required this.width, required this.height});
  final double width, height;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
      child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: screwGold, width: 1.1),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 7,
                    offset: Offset(1, 3))
              ]),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset('assets/cards/card_back_premium.png',
                  fit: BoxFit.fill, filterQuality: FilterQuality.medium))));
}

class _FaceCard extends StatelessWidget {
  const _FaceCard(
      {required this.value,
      required this.emblem,
      required this.width,
      required this.height,
      this.glow = false});
  final String value, emblem;
  final double width, height;
  final bool glow;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: cardIvory,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
                color: glow ? const Color(0xFFFFB547) : screwGold,
                width: glow ? 2 : 1),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: .35),
                  blurRadius: 7,
                  offset: const Offset(1, 3)),
              if (glow)
                const BoxShadow(color: Color(0x77FFB547), blurRadius: 12),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: glow
                        ? const Color(0x668A6D1F)
                        : const Color(0x77D4AF37),
                    width: .8)),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Stack(children: [
                Center(
                    child: Opacity(
                        opacity: .06,
                        child: Icon(Icons.diamond_outlined,
                            size: width * .68, color: screwGoldDark))),
                Align(
                    alignment: Alignment.topLeft,
                    child: Text(_localizedDigits(context, value),
                        style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            color: int.tryParse(value) != null &&
                                    int.parse(value) >= 11
                                ? const Color(0xFFB3202A)
                                : screwNavy,
                            fontSize: 14,
                            fontWeight: FontWeight.w700))),
                Center(
                    child: Text(emblem,
                        style: const TextStyle(
                            color: screwGoldDark, fontSize: 30))),
                Align(
                    alignment: Alignment.bottomRight,
                    child: Transform.rotate(
                        angle: 3.14,
                        child: Text(_localizedDigits(context, value),
                            style: const TextStyle(
                                color: screwNavy, fontSize: 10)))),
              ]),
            ),
          ),
        ),
      );
}

String _localizedDigits(BuildContext context, String value) {
  if (Localizations.localeOf(context).languageCode != 'ar') return value;
  const digits = '٠١٢٣٤٥٦٧٨٩';
  return value.replaceAllMapped(
      RegExp(r'[0-9]'), (match) => digits[int.parse(match.group(0)!)]);
}

void _authInfo(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(text), backgroundColor: screwNavy));

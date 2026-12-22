import 'dart:async';
import 'package:flutter/material.dart';
import '../../audio/screw_audio.dart';
import '../../config/deck.dart';
import '../../config/powers.dart';
import '../../engine/game_engine.dart' show KaabDayrMode;
import '../../config/rules.dart';
import '../../l10n/app_localizations.dart';
import '../step2/screw_screens.dart'
    show
        screwFelt,
        screwVignette,
        screwNavy,
        screwGold,
        screwGoldLight,
        screwGoldDark,
        screwIvory,
        screwMuted,
        cardIvory;
import 'game_session_controller.dart';

class GameSessionConfig {
  const GameSessionConfig(
      {required this.mode,
      required this.players,
      required this.rounds,
      required this.botLevel,
      required this.turnTimer});
  final SessionMode mode;
  final int players, rounds;
  final BotLevel botLevel;
  final TurnTimer turnTimer;
}

class BotGameSetupScreen extends StatefulWidget {
  const BotGameSetupScreen(
      {super.key,
      required this.mode,
      required this.onBack,
      required this.onStart});
  final SessionMode mode;
  final VoidCallback onBack;
  final ValueChanged<GameSessionConfig> onStart;
  @override
  State<BotGameSetupScreen> createState() => _BotGameSetupScreenState();
}

class _BotGameSetupScreenState extends State<BotGameSetupScreen> {
  int players = 4, rounds = defaultRounds;
  BotLevel level = BotLevel.medium;
  TurnTimer timer = TurnTimer.off;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _Scaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                          title: widget.mode == SessionMode.bots
                              ? l.playBotsTitle
                              : l.passPlay,
                          onBack: widget.onBack),
                      const SizedBox(height: 22),
                      _SetupRow(
                          title: l.playersLabel,
                          child: Wrap(spacing: 8, children: [
                            for (var n = 2; n <= 4; n++)
                              _Pill(
                                  label: '$n',
                                  selected: players == n,
                                  onTap: () => setState(() => players = n))
                          ])),
                      if (widget.mode == SessionMode.bots) ...[
                        const SizedBox(height: 18),
                        _SetupRow(
                            title: l.difficultyLabel,
                            child: Wrap(spacing: 8, children: [
                              _Pill(
                                  label: l.easyLabel,
                                  selected: level == BotLevel.easy,
                                  onTap: () =>
                                      setState(() => level = BotLevel.easy)),
                              _Pill(
                                  label: l.mediumLabel,
                                  selected: level == BotLevel.medium,
                                  onTap: () =>
                                      setState(() => level = BotLevel.medium)),
                              _Pill(
                                  label: l.hardLabel,
                                  selected: level == BotLevel.hard,
                                  onTap: () =>
                                      setState(() => level = BotLevel.hard)),
                            ]))
                      ],
                      const SizedBox(height: 18),
                      _SetupRow(
                          title: l.roundsLabel,
                          child: Wrap(spacing: 8, children: [
                            for (final n in roundChoices)
                              _Pill(
                                  label: '$n',
                                  selected: rounds == n,
                                  onTap: () => setState(() => rounds = n))
                          ])),
                      const SizedBox(height: 18),
                      _SetupRow(
                          title: l.turnTimerLabel,
                          child: Wrap(spacing: 8, children: [
                            _Pill(
                                label: l.timerOffLabel,
                                selected: timer == TurnTimer.off,
                                onTap: () =>
                                    setState(() => timer = TurnTimer.off)),
                            _Pill(
                                label: l.seconds30Label,
                                selected: timer == TurnTimer.seconds30,
                                onTap: () => setState(
                                    () => timer = TurnTimer.seconds30)),
                            _Pill(
                                label: l.seconds60Label,
                                selected: timer == TurnTimer.seconds60,
                                onTap: () => setState(
                                    () => timer = TurnTimer.seconds60)),
                          ])),
                      const Spacer(),
                      _GoldButton(
                          label: l.startGame,
                          icon: Icons.play_arrow,
                          onPressed: () => widget.onStart(GameSessionConfig(
                              mode: widget.mode,
                              players: players,
                              rounds: rounds,
                              botLevel: level,
                              turnTimer: timer))),
                    ]))));
  }
}

class GameSessionScreen extends StatefulWidget {
  const GameSessionScreen(
      {super.key, required this.session, required this.onHome});
  final GameSessionController session;
  final VoidCallback onHome;
  @override
  State<GameSessionScreen> createState() => _GameSessionScreenState();
}

class _GameSessionScreenState extends State<GameSessionScreen> {
  SessionPhase? _lastPhase;

  void initState() {
    super.initState();
    _lastPhase = widget.session.phase;
    widget.session.addListener(_playPhaseCue);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ScrewAudio.instance.play('deal'));
    });
  }

  void _playPhaseCue() {
    final phase = widget.session.phase;
    if (phase != _lastPhase &&
        (phase == SessionPhase.roundResults ||
            phase == SessionPhase.matchResults)) {
      unawaited(ScrewAudio.instance.play('round'));
    }
    _lastPhase = phase;
  }

  @override
  void dispose() {
    widget.session.removeListener(_playPhaseCue);
    widget.session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.session,
      builder: (context, _) {
        final s = widget.session;
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOut,
          child: switch (s.phase) {
            SessionPhase.roundResults => KeyedSubtree(
                key: const ValueKey('phase-results'),
                child: _RoundResults(
                    session: s,
                    onContinue: s.continueAfterRound,
                    onHome: widget.onHome)),
            SessionPhase.matchResults => KeyedSubtree(
                key: const ValueKey('phase-match'),
                child: _MatchResults(
                    session: s,
                    onAgain: s.restartMatch,
                    onHome: widget.onHome)),
            SessionPhase.passCover => KeyedSubtree(
                key: const ValueKey('phase-pass'),
                child: _PassCover(
                    session: s,
                    onReady: s.readyFromPassCover,
                    onHome: widget.onHome)),
            _ => KeyedSubtree(
                key: const ValueKey('phase-table'),
                child: _Table(session: s, onHome: widget.onHome)),
          },
        );
      });
}

class _Table extends StatelessWidget {
  const _Table({required this.session, required this.onHome});
  final GameSessionController session;
  final VoidCallback onHome;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _Scaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 9),
                child: Column(children: [
                  Row(children: [
                    IconButton(
                        onPressed: onHome,
                        icon: const Icon(Icons.close, color: screwGold)),
                    const Text('SCREW',
                        style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            color: screwGold,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w700)),
                    const Spacer(),
                    Text(
                        'R${_digits(context, session.game.roundNumber)}/${_digits(context, session.rounds)}',
                        style:
                            const TextStyle(color: screwMuted, fontSize: 10)),
                    IconButton(
                        tooltip: l.soundEffects,
                        onPressed: () => _soundSettings(context),
                        icon: ListenableBuilder(
                            listenable: ScrewAudio.instance,
                            builder: (context, _) => Icon(
                                ScrewAudio.instance.muted
                                    ? Icons.volume_off
                                    : Icons.volume_up,
                                color: screwGold))),
                    const SizedBox(width: 2),
                    IconButton(
                        tooltip: l.rulesTitle,
                        onPressed: () => _guide(context, l),
                        icon: const Icon(Icons.auto_awesome, color: screwGold))
                  ]),
                  _TurnStrip(session: session),
                  Expanded(child: _TableLayout(session: session)),
                  _PlayerHand(session: session),
                  const SizedBox(height: 7),
                  _ActionBar(session: session),
                  const SizedBox(height: 5),
                  _EventStrip(session: session),
                ]))));
  }
}

class _TableLayout extends StatelessWidget {
  const _TableLayout({required this.session});
  final GameSessionController session;
  @override
  Widget build(BuildContext context) {
    final opponents = List<int>.generate(session.totalPlayers, (i) => i)
        .where((i) => i != session.currentPlayer)
        .toList();
    final top = opponents.isNotEmpty ? opponents[0] : null;
    final left = opponents.length > 1 ? opponents[1] : null;
    final right = opponents.length > 2 ? opponents[2] : null;
    return LayoutBuilder(builder: (context, box) {
      // Card sizes grow with the phone width (capped) so hands stay large
      // and readable on modern phones instead of fixed small sizes, while
      // narrow phones keep the previous compact layout via the clamp floor.
      final rtl = Directionality.of(context) == TextDirection.rtl;
      final widthScale = (box.maxWidth / 320).clamp(.85, 1.3).toDouble();
      // Landscape/short screens also shrink cards so seats never collide.
      final heightScale = (box.maxHeight / 340).clamp(.7, 1.3).toDouble();
      final scale = widthScale < heightScale ? widthScale : heightScale;
      return Stack(children: [
        if (top != null)
          Positioned(
              top: 2,
              left: 0,
              right: 0,
              child: Center(
                  child: _OpponentSeat(
                      session: session,
                      player: top,
                      cardScale: scale,
                      seatTurns: 2))),
        if (left != null)
          PositionedDirectional(
              start: 0,
              top: box.maxHeight * .35,
              child: _OpponentSeat(
                  session: session,
                  player: left,
                  side: true,
                  cardScale: scale,
                  // Card tops point toward the table center from this seat.
                  seatTurns: rtl ? 3 : 1)),
        if (right != null)
          PositionedDirectional(
              end: 0,
              top: box.maxHeight * .35,
              child: _OpponentSeat(
                  session: session,
                  player: right,
                  side: true,
                  cardScale: scale,
                  seatTurns: rtl ? 1 : 3)),
        Positioned.fill(
            child: Padding(
                padding: EdgeInsetsDirectional.only(
                    top: top == null ? 0 : 92,
                    start: left == null ? 5 : 64,
                    end: right == null ? 5 : 64,
                    bottom: 8),
                child: Center(
                    child: _Piles(session: session, cardScale: scale)))),
      ]);
    });
  }
}

class _OpponentSeat extends StatelessWidget {
  const _OpponentSeat(
      {required this.session,
      required this.player,
      this.side = false,
      this.cardScale = 1,
      this.seatTurns = 0});
  final GameSessionController session;
  final int player;
  final bool side;
  final double cardScale;

  /// Card orientation for this seat: 0 faces the bottom player, 2 the top
  /// player (upside-down to the viewer below), 1/3 the side players with
  /// card tops pointing toward the table center. Applied per card (not to
  /// the whole seat) so names/labels stay readable for the local player
  /// while card faces/backs/touch areas orient to their owner.
  final int seatTurns;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final active = session.currentPlayer == player;
    final cards = List.generate(
        session.game.hands[player].length,
        (i) => Padding(
            padding: EdgeInsets.symmetric(
                horizontal: side ? 0 : 1, vertical: side ? 1 : 0),
            child: GestureDetector(
                onTap: () => _tap(context, i),
                child: RotatedBox(
                    quarterTurns: seatTurns,
                    child: _BackCard(
                    width: side ? 25 * cardScale : 37 * cardScale,
                    height: side ? 34 * cardScale : 52 * cardScale,
                    selected:
                        session.kaabInspectedCards.contains((player, i)) ||
                            (session.firstBlindTarget?.$1 == player &&
                                session.firstBlindTarget?.$2 == i),
                    child: session.selectedOpponent == player &&
                            session.selectedOpponentSlot == i &&
                            session.privateRevealCard != null
                        ? _FaceCard(
                            card: session.privateRevealCard!,
                            width: side ? 23 * cardScale : 35 * cardScale,
                            height: side ? 32 * cardScale : 50 * cardScale)
                        : null)))));
    return RepaintBoundary(
        child: Container(
            key: ValueKey('seat-$player'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
                color: screwNavy.withValues(alpha: .9),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: active
                        ? screwGold
                        : screwGoldDark.withValues(alpha: .55),
                    width: active ? 1.4 : .7)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                    radius: 10,
                    backgroundColor: active ? screwGold : screwFelt,
                    child: Text(_name(l, player, session.mode).characters.first,
                        style: const TextStyle(
                            color: screwNavy,
                            fontSize: 9,
                            fontWeight: FontWeight.w700))),
                const SizedBox(width: 4),
                Text(_name(l, player, session.mode),
                    style: const TextStyle(color: screwIvory, fontSize: 9)),
                if (active)
                  const Icon(Icons.circle, size: 6, color: Color(0xFF2ECC71))
              ]),
              const SizedBox(height: 3),
              side
                  ? Column(mainAxisSize: MainAxisSize.min, children: cards)
                  // Wrap (not Row) so a grown opponent hand wraps instead of
                  // overflowing the table on narrow screens.
                  : Wrap(
                      alignment: WrapAlignment.center, children: cards),
            ])));
  }

  void _tap(BuildContext context, int slot) {
    try {
      switch (session.phase) {
        case SessionPhase.powerSpyTarget:
          session.chooseSpyTarget(player, slot);
        case SessionPhase.powerLookTarget:
          session.chooseLookSwapTarget(player, slot);
        case SessionPhase.powerTakeAndGive:
          session.selectBlindSwapTarget(player, slot);
        case SessionPhase.powerKaabDayr:
          session.chooseKaabDayrCard(player, slot);
        case SessionPhase.powerKhud:
          session.giveSelectedKhudCardTo(player);
        default:
          break;
      }
    } on Object catch (e) {
      _message(context, e);
    }
  }
}

class _Piles extends StatefulWidget {
  const _Piles({required this.session, this.cardScale = 1});
  final GameSessionController session;
  final double cardScale;
  @override
  State<_Piles> createState() => _PilesState();
}

class _PilesState extends State<_Piles> with SingleTickerProviderStateMixin {
  GameSessionController get session => widget.session;
  double get cardScale => widget.cardScale;

  /// Card ids already animated, so rebuilds/replayed notifications never
  /// duplicate a flight (presentation dedupe keyed by authoritative ids).
  String? _drawFlightId;
  String? _discardFlightId;
  final List<AnimationController> _flightControllers = [];
  final List<OverlayEntry> _flightEntries = [];

  @override
  void dispose() {
    for (final entry in _flightEntries) {
      entry.remove();
    }
    _flightEntries.clear();
    for (final controller in _flightControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  RenderBox? _renderBoxForKey(Key key) {
    RenderBox? found;
    void visit(Element element) {
      if (found != null) return;
      if (element.widget.key == key && element.renderObject is RenderBox) {
        found = element.renderObject as RenderBox;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }

  /// Flies the actual card (drawer's drawn card, or the public discard)
  /// between two mounted table positions. Fire-and-forget presentation
  /// only: never blocks logic/input/sync, skips silently if an endpoint
  /// is not mounted, and reveals nothing beyond what state already shows.
  void _flyCard(
      {required Key fromKey, required Key toKey, required Widget card}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final from = _renderBoxForKey(fromKey);
      final to = _renderBoxForKey(toKey);
      if (from == null || to == null) return;
      final fromCenter = from.localToGlobal(Offset.zero) +
          Offset(from.size.width / 2, from.size.height / 2);
      final toCenter = to.localToGlobal(Offset.zero) +
          Offset(to.size.width / 2, to.size.height / 2);
      final overlay = Overlay.of(context);
      late OverlayEntry entry;
      final controller = AnimationController(
          vsync: this, duration: const Duration(milliseconds: 380));
      _flightControllers.add(controller);
      entry = OverlayEntry(
          builder: (_) => AnimatedBuilder(
              animation: controller,
              builder: (flightContext, _) {
                final t = Curves.easeInOut.transform(controller.value);
                final center = Offset.lerp(fromCenter, toCenter, t)!;
                return Positioned(
                    key: const ValueKey('card-flight'),
                    left: center.dx - 28,
                    top: center.dy - 40,
                    child: IgnorePointer(
                        child: Opacity(
                            opacity: .95,
                            child: SizedBox(
                                width: 56, height: 79, child: card))));
              }));
      controller.addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _flightEntries.remove(entry);
          _flightControllers.remove(controller);
          controller.dispose();
          entry.remove();
        }
      });
      _flightEntries.add(entry);
      overlay.insert(entry);
      controller.forward();
    });
  }

  int? _lastDiscardActor() {
    for (final e in session.events.reversed) {
      if (e.type == GameEventType.discard ||
          e.type == GameEventType.swap ||
          e.type == GameEventType.takeDiscard) {
        return e.playerIndex;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final canDraw =
        session.phase == SessionPhase.playing && session.isHumanTurn;
    final pending = session.pendingDrawRevealed;
    // Real-event flights, deduped by card id: drawn card pile->hand, and
    // discarded/swapped-out card hand->discard pile.
    if (pending != null && pending.id != _drawFlightId) {
      _drawFlightId = pending.id;
      _flyCard(
          fromKey: const ValueKey('draw-pile'),
          toKey: const ValueKey('hand-slot-0'),
          card: _FaceCard(card: pending, width: 56, height: 79));
    }
    final discardCard = session.game.topDiscard;
    if (discardCard != null) {
      if (_discardFlightId == null) {
        _discardFlightId = discardCard.id;
      } else if (discardCard.id != _discardFlightId) {
        _discardFlightId = discardCard.id;
        final actor = _lastDiscardActor();
        if (actor != null) {
          _flyCard(
              fromKey: actor == session.handOwner
                  ? const ValueKey('hand-slot-0')
                  : ValueKey('seat-$actor'),
              toKey: const ValueKey('discard-pile'),
              card: _FaceCard(card: discardCard, width: 56, height: 79));
        }
      }
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (session.phase == SessionPhase.initialPeek ||
          session.phase == SessionPhase.initialPeekReveal)
        Text(l.initialPeekPrompt,
            textAlign: TextAlign.center,
            style: const TextStyle(color: screwGoldLight, fontSize: 9)),
      if (session.phase == SessionPhase.powerLookDecision &&
          session.privateRevealCard != null)
        Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('${l.lookSwap}: ',
                  style: const TextStyle(color: screwGoldLight, fontSize: 9)),
              _FaceCard(card: session.privateRevealCard!, width: 38, height: 54)
            ])),
      Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
              color: const Color(0x44062218),
              borderRadius: BorderRadius.circular(21),
              border: Border.all(color: screwGoldDark.withValues(alpha: .45))),
          // Scale down instead of overflowing when the pile labels are
          // wider than the cards on narrow screens (long Arabic labels,
          // small phones). Wide screens keep the exact design size.
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                  key: const ValueKey('draw-pile'),
                  onTap: canDraw ? () => _draw(context) : null,
                  child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: _flipCard,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      child: pending == null
                          ? const _CardBack(
                              key: ValueKey('draw-pile-back'),
                              width: 56 * cardScale,
                              height: 79 * cardScale)
                          : _FaceCard(
                              key: ValueKey('pending-${pending.id}'),
                              card: pending,
                              width: 56 * cardScale,
                              height: 79 * cardScale,
                              glow: true))),
              const SizedBox(height: 4),
              Text(
                  '${l.drawPile} (${_digits(context, session.game.drawPile.length)})',
                  style: const TextStyle(color: screwMuted, fontSize: 8)),
            ]),
            const SizedBox(width: 9),
            Column(mainAxisSize: MainAxisSize.min, children: [
              GestureDetector(
                  key: const ValueKey('discard-pile'),
                  onTap: canDraw && session.game.topDiscard != null
                      ? () => _takeDiscard(context)
                      : null,
                  child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: _flipCard,
                      child: session.game.topDiscard == null
                          ? const _CardBack(
                              key: ValueKey('empty-discard'),
                              width: 56 * cardScale,
                              height: 79 * cardScale)
                          : _FaceCard(
                              key: ValueKey(
                                  'discard-${session.game.topDiscard!.id}'),
                              card: session.game.topDiscard!,
                              width: 56 * cardScale,
                              height: 79 * cardScale))),
              const SizedBox(height: 4),
              Text(l.discard,
                  style: const TextStyle(color: screwMuted, fontSize: 8))
            ]),
          ]))),
      if (session.phase == SessionPhase.powerSpyReveal &&
          session.privateRevealCard != null)
        Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.spy,
                  style: const TextStyle(color: screwGoldLight, fontSize: 9)),
              const SizedBox(width: 5),
              _FaceCard(card: session.privateRevealCard!, width: 34, height: 48)
            ])),
      if (pending != null && session.phase == SessionPhase.drawnCard)
        Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(session.game.mustSwap ? l.discardMustSwap : l.tapToSwap,
                textAlign: TextAlign.center,
                style: const TextStyle(color: screwGoldLight, fontSize: 9))),
    ]);
  }

  void _draw(BuildContext context) {
    try {
      session.drawFromPile();
      unawaited(ScrewAudio.instance.play('draw'));
    } on Object catch (e) {
      _message(context, e);
    }
  }

  void _takeDiscard(BuildContext context) {
    try {
      session.takeDiscard();
      unawaited(ScrewAudio.instance.play('draw'));
    } on Object catch (e) {
      _message(context, e);
    }
  }
}

class _PlayerHand extends StatelessWidget {
  const _PlayerHand({required this.session});
  final GameSessionController session;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final owner = session.handOwner;
    final hand = session.game.hands[owner];
    return LayoutBuilder(builder: (context, box) {
      final count = hand.length;
      // Own cards fill the available phone width (capped at a comfortable
      // maximum) instead of one fixed size for every device; the
      // FittedBox below still scales longer hands down instead of
      // overflowing.
      final cardW = count == 0
          ? 56.0
          : ((box.maxWidth - count * 10) / count).clamp(44.0, 76.0).toDouble();
      final cardH = cardW * 79 / 56;
      return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        CircleAvatar(
            radius: 9,
            backgroundColor: screwGold,
            child: Text(_name(l, owner, session.mode).characters.first,
                style: const TextStyle(
                    color: screwNavy,
                    fontSize: 8,
                    fontWeight: FontWeight.w700))),
        const SizedBox(width: 5),
        Text(_name(l, owner, session.mode),
            style: const TextStyle(
                color: screwIvory, fontSize: 10, fontWeight: FontWeight.w600)),
        if (session.phase == SessionPhase.playing)
          Padding(
              padding: const EdgeInsetsDirectional.only(start: 5),
              child: Text(l.yourTurn,
                  style: const TextStyle(color: screwGoldLight, fontSize: 8)))
      ]),
      const SizedBox(height: 4),
      // Hands can grow past four cards (Basra miss, خُد). FittedBox keeps the
      // normal layout pixel-identical but scales the row down instead of
      // overflowing on narrow phones with 5+ cards.
      FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < hand.length; i++)
          Padding(
              key: ValueKey('hand-slot-$i'),
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: GestureDetector(
                onTap: () => _tap(context, i),
                child: _BackCard(
                    width: cardW,
                    height: cardH,
                    selected: session.kaabInspectedCards.contains((owner, i)) ||
                        session.selectedPeekSlots.contains(i) ||
                        session.selectedBasraSlot == i ||
                        (session.firstBlindTarget?.$1 == owner &&
                            session.firstBlindTarget?.$2 == i),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      transitionBuilder: _flipCard,
                      child: session.isCardVisibleForCurrentHuman(owner, i)
                          ? _FaceCard(
                              key: ValueKey('face-${hand[i].id}'),
                              card: hand[i],
                              width: cardW - 2,
                              height: cardH - 2)
                          : const _CardBack(
                              key: ValueKey('hidden-card'),
                              width: cardW - 2,
                              height: cardH - 2),
                    )),
              )),
          ])),
      ]);
    });
  }

  void _tap(BuildContext context, int slot) {
    final before = session.phase;
    try {
      switch (session.phase) {
        case SessionPhase.initialPeek:
          session.selectInitialPeek(slot);
        case SessionPhase.playing:
          if (session.isHumanTurn) session.selectBasraAttemptCard(slot);
        case SessionPhase.drawnCard:
          session.swapDrawnInto(slot);
        case SessionPhase.powerPeek:
          session.chooseOwnPeek(slot);
        case SessionPhase.powerTakeAndGive:
          session.selectBlindSwapTarget(session.handOwner, slot);
        case SessionPhase.powerKhud:
          session.selectKhudCard(slot);
        case SessionPhase.powerKaabDayr:
          session.chooseKaabDayrCard(session.handOwner, slot);
        case SessionPhase.powerBasra:
          session.chooseBasraCard(slot);
        case SessionPhase.powerLookDecision:
          session.confirmLookAndSwap(slot);
        default:
          break;
      }
      final cue = switch (before) {
        SessionPhase.drawnCard => 'discard',
        SessionPhase.powerKhud || SessionPhase.powerTakeAndGive => 'transfer',
        SessionPhase.powerPeek || SessionPhase.powerSpyTarget ||
        SessionPhase.powerLookTarget || SessionPhase.powerLookDecision ||
        SessionPhase.powerKaabDayr => 'reveal',
        SessionPhase.powerBasra || SessionPhase.playing => 'discard',
        _ => 'deal',
      };
      unawaited(ScrewAudio.instance.play(cue));
    } on Object catch (e) {
      _message(context, e);
    }
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.session});
  final GameSessionController session;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final p = session.phase;
    if (p == SessionPhase.powerKaabMode)
      return Row(children: [
        Expanded(
            child: _GoldButton(
                label: l.kaabModeEveryPlayer,
                icon: Icons.groups_2_outlined,
                enabled: true,
                onPressed: () => session.selectKaabDayrMode(KaabDayrMode.everyPlayer))),
        const SizedBox(width: 8),
        Expanded(
            child: _GoldButton(
                label: l.kaabModeOwnTwo,
                icon: Icons.visibility_outlined,
                enabled: true,
                onPressed: () => session.selectKaabDayrMode(KaabDayrMode.ownTwo)))
      ]);
    if (p == SessionPhase.initialPeek)
      return Row(children: [
        Expanded(
            child: Text(
                session.selectedPeekSlots.length == 2
                    ? l.confirmPeek
                    : l.initialPeekPrompt,
                style: const TextStyle(color: screwMuted, fontSize: 8))),
        const SizedBox(width: 4),
        _GoldButton(
            label: l.confirmPeek,
            icon: Icons.visibility_outlined,
            enabled: session.selectedPeekSlots.length == 2,
            onPressed: session.revealInitialPeek)
      ]);
    if (p == SessionPhase.initialPeekReveal)
      return _Status(text: l.initialPeekPrompt);
    if (p == SessionPhase.botThinking)
      return _Status(text: l.botThinking, busy: true);
    if (p == SessionPhase.drawnCard)
      return Row(children: [
        Expanded(
            child: Text(session.game.mustSwap ? l.discardMustSwap : l.tapToSwap,
                style: const TextStyle(color: screwMuted, fontSize: 8))),
        if (session.canDiscardPending)
          _OutlineButton(
              label: l.discardDrawn,
              icon: Icons.delete_outline,
              onPressed: session.discardDrawnCard)
      ]);
    if (p == SessionPhase.powerPeekReveal || p == SessionPhase.powerSpyReveal)
      return Row(children: [
        Expanded(
            child: Text(p == SessionPhase.powerPeekReveal ? l.peek : l.spy,
                style: const TextStyle(color: screwGoldLight, fontSize: 9))),
        _OutlineButton(
            label: l.skipPower,
            icon: Icons.skip_next,
            onPressed: session.skipCurrentPower)
      ]);
    if ([
      SessionPhase.powerPeek,
      SessionPhase.powerSpyTarget,
      SessionPhase.powerTakeAndGive,
      SessionPhase.powerKhud,
      SessionPhase.powerLookTarget,
      SessionPhase.powerLookDecision,
      SessionPhase.powerKaabDayr,
      SessionPhase.powerBasra
    ].contains(p))
      return Row(children: [
        Expanded(
            child: Text(
                p == SessionPhase.powerKaabDayr
                    ? '${l.powerHintKaabDayr} · ${l.kaabProgress(session.kaabInspectedCount, session.kaabRequiredCount)}'
                    : _powerHint(l, p),
                style: const TextStyle(color: screwGoldLight, fontSize: 9))),
        if (p != SessionPhase.powerLookDecision &&
            p != SessionPhase.powerKaabDayr &&
            p != SessionPhase.powerKhud &&
            p != SessionPhase.powerBasra)
          _OutlineButton(
              label: l.skipPower,
              icon: Icons.skip_next,
              onPressed: session.skipCurrentPower)
      ]);
    if (p == SessionPhase.playing && session.isHumanTurn)
      return Row(children: [
        Expanded(
            child: _OutlineButton(
                label: l.callScrew,
                icon: Icons.campaign_outlined,
                onPressed: session.callScrew)),
        const SizedBox(width: 7),
        Expanded(
            child: _OutlineButton(
          label: l.basraPower,
          icon: Icons.delete_sweep_outlined,
          onPressed: session.selectedBasraSlot == null || session.game.topDiscard == null
              ? null
              : () {
                  session.attemptSelectedBasra();
                },
        )),
        const SizedBox(width: 7),
        Expanded(
            child: Text(l.yourTurn,
                textAlign: TextAlign.end,
                style: const TextStyle(color: screwGoldLight, fontSize: 9)))
      ]);
    return _Status(
        text:
            p == SessionPhase.initialPeek || p == SessionPhase.initialPeekReveal
                ? l.initialPeekPrompt
                : l.botThinking,
        busy: p == SessionPhase.botThinking);
  }
}

class _TurnStrip extends StatelessWidget {
  const _TurnStrip({required this.session});
  final GameSessionController session;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final current = session.currentPlayer;
    final thinking = session.phase == SessionPhase.botThinking;
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
            color: screwNavy.withValues(alpha: .65),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: screwGoldDark.withValues(alpha: .5))),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (thinking)
            const Padding(
                padding: EdgeInsetsDirectional.only(end: 6),
                child: SizedBox(
                    width: 11,
                    height: 11,
                    child: CircularProgressIndicator(
                        strokeWidth: 1.4, color: screwGold))),
          Text(
              thinking
                  ? '${l.botThinking} ${_name(l, current, session.mode)}'
                  : session.isHumanTurn
                      ? '${l.yourTurn} · ${_name(l, current, session.mode)}${session.remainingSeconds == null ? '' : ' · ${_digits(context, session.remainingSeconds!)}s'}'
                      : _name(l, current, session.mode),
              style: const TextStyle(
                  color: screwGoldLight,
                  fontSize: 9,
                  fontWeight: FontWeight.w600))
        ]));
  }
}

class _EventStrip extends StatelessWidget {
  const _EventStrip({required this.session});
  final GameSessionController session;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return SizedBox(
        height: 20,
        child: InkWell(
            onTap: () => _showActivityHistory(context, session),
            child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final e in session.events.take(5))
            Padding(
                padding: EdgeInsetsDirectional.only(end: 4),
                child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                        color: screwNavy,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                            color: screwGoldDark.withValues(alpha: .4))),
                    child: Text(
                        '${_name(l, e.playerIndex, session.mode)} · ${_event(l, e.type)}',
                        style:
                            const TextStyle(color: screwMuted, fontSize: 8))))
            ])));
  }
}

/// Full public activity history (tap the event strip). Shows only public
/// events already broadcast to every player: who acted and what they did.
void _showActivityHistory(BuildContext context, GameSessionController session) {
  final l = AppLocalizations.of(context)!;
  showModalBottomSheet<void>(
      context: context,
      backgroundColor: screwNavy,
      builder: (sheetContext) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
                padding: const EdgeInsets.all(14),
                child: Text(l.activityTitle,
                    style: const TextStyle(
                        color: screwGold,
                        fontSize: 16,
                        fontWeight: FontWeight.w700))),
            Flexible(
                child: session.events.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(l.empty,
                            style: const TextStyle(color: screwIvory)))
                    : ListView(shrinkWrap: true, children: [
                        for (final e in session.events.reversed)
                          ListTile(
                              dense: true,
                              leading: const Icon(Icons.circle,
                                  size: 8, color: screwGold),
                              title: Text(_name(l, e.playerIndex, session.mode),
                                  style: const TextStyle(color: screwIvory)),
                              subtitle: Text(_event(l, e.type),
                                  style: const TextStyle(color: screwMuted)))
                      ])),
            const SizedBox(height: 10),
          ])));
}

class _PassCover extends StatelessWidget {
  const _PassCover(
      {required this.session, required this.onReady, required this.onHome});
  final GameSessionController session;
  final VoidCallback onReady, onHome;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final target = session.coverTargetPlayer ?? session.currentPlayer;
    return _Scaffold(
        child: SafeArea(
            child: Center(
                child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.phonelink_lock,
                          size: 54, color: screwGold),
                      const SizedBox(height: 18),
                      Text(l.passDevice,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontFamily: 'PlayfairDisplay',
                              color: screwIvory,
                              fontSize: 22)),
                      const SizedBox(height: 8),
                      Text(_name(l, target, session.mode),
                          style: const TextStyle(
                              color: screwGoldLight,
                              fontSize: 18,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 25),
                      _GoldButton(
                          label: l.readyLabel,
                          icon: Icons.touch_app,
                          onPressed: onReady),
                      const SizedBox(height: 9),
                      _OutlineButton(
                          label: l.backToHome,
                          icon: Icons.home_outlined,
                          onPressed: onHome)
                    ])))));
  }
}

class _RoundResults extends StatelessWidget {
  const _RoundResults(
      {required this.session, required this.onContinue, required this.onHome});
  final GameSessionController session;
  final VoidCallback onContinue, onHome;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final raw = session.lastRoundRawScores ?? const <int>[];
    final awards = session.lastRoundAwards ?? const <int>[];
    final hands = session.lastRoundHands ?? const <List<GameCard>>[];
    return _Scaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(title: l.roundFinished, onBack: onHome),
                      const SizedBox(height: 12),
                      Expanded(
                          child: ListView.builder(
                              itemCount: session.totalPlayers,
                              itemBuilder: (context, p) {
                                final winningTotal = awards.isNotEmpty
                                    ? awards.reduce((a, b) => a < b ? a : b)
                                    : -1;
                                final winner = p < awards.length &&
                                    awards[p] == winningTotal;
                                final cards = p < hands.length
                                    ? hands[p]
                                    : const <GameCard>[];
                                return Container(
                                    margin: const EdgeInsets.only(bottom: 9),
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                        color: screwNavy,
                                        borderRadius: BorderRadius.circular(11),
                                        border: Border.all(
                                            color: winner
                                                ? screwGold
                                                : screwGoldDark.withValues(
                                                    alpha: .65))),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(children: [
                                            if (winner)
                                              const Padding(
                                                  padding:
                                                      EdgeInsetsDirectional.only(end: 5),
                                                  child: Icon(
                                                      Icons.emoji_events,
                                                      color: screwGold,
                                                      size: 15)),
                                            Expanded(
                                                child: Text(
                                                    _name(l, p, session.mode),
                                                    style: const TextStyle(
                                                        color: screwIvory,
                                                        fontWeight:
                                                            FontWeight.w600))),
                                            Text(
                                                '${l.rawScore}: ${_digits(context, raw[p])}',
                                                style: const TextStyle(
                                                    color: screwMuted,
                                                    fontSize: 9)),
                                            const SizedBox(width: 7),
                                            Text(
                                                '${l.awardedPoints}: ${_digits(context, awards[p])}',
                                                style: const TextStyle(
                                                    color: screwGoldLight,
                                                    fontSize: 9,
                                                    fontWeight:
                                                        FontWeight.w700))
                                          ]),
                                          const SizedBox(height: 7),
                                          // Wrap so revealed hands larger than
                                          // four cards fit narrow screens.
                                          Wrap(
                                              alignment: WrapAlignment.center,
                                              children: [
                                                for (final card in cards)
                                                  Padding(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 3),
                                                      child: _FaceCard(
                                                          card: card,
                                                          width: 39,
                                                          height: 56))
                                              ]),
                                        ]));
                              })),
                      _GoldButton(
                          label: l.continueLabel,
                          icon: Icons.arrow_forward,
                          onPressed: onContinue),
                    ]))));
  }
}

class _MatchResults extends StatelessWidget {
  const _MatchResults(
      {required this.session, required this.onAgain, required this.onHome});
  final GameSessionController session;
  final VoidCallback onAgain, onHome;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final standings = session.match.ranking;
    return _Scaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(title: l.matchFinished, onBack: onHome),
                      const SizedBox(height: 20),
                      for (final r in standings)
                        Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                                color: screwNavy,
                                border: Border.all(
                                    color: r.rank == 1
                                        ? screwGold
                                        : screwGoldDark),
                                borderRadius: BorderRadius.circular(11)),
                            child: Row(children: [
                              Text('#${_digits(context, r.rank)}',
                                  style: const TextStyle(
                                      color: screwGold,
                                      fontSize: 17,
                                      fontFamily: 'PlayfairDisplay')),
                              const SizedBox(width: 9),
                              Expanded(
                                  child: Text(
                                      _name(
                                          l,
                                          session.playerIds.indexOf(r.playerId),
                                          session.mode),
                                      style:
                                          const TextStyle(color: screwIvory))),
                              Text(_digits(context, r.score),
                                  style: const TextStyle(
                                      color: screwGoldLight,
                                      fontWeight: FontWeight.w700))
                            ])),
                      const Spacer(),
                      _GoldButton(
                          label: l.playAgain,
                          icon: Icons.replay,
                          onPressed: onAgain),
                      const SizedBox(height: 8),
                      _OutlineButton(
                          label: l.backToHome,
                          icon: Icons.home_outlined,
                          onPressed: onHome)
                    ]))));
  }
}

class OnlineNotAvailableScreen extends StatelessWidget {
  const OnlineNotAvailableScreen(
      {super.key,
      required this.onBack,
      required this.onBots,
      required this.onPassPlay});
  final VoidCallback onBack, onBots, onPassPlay;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return _Scaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(title: l.onlineRooms, onBack: onBack),
                      const Spacer(),
                      const Icon(Icons.cloud_off_outlined,
                          color: screwGold, size: 50),
                      const SizedBox(height: 16),
                      Text(l.onlineNotAvailable,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: screwIvory, fontSize: 15, height: 1.4)),
                      const Spacer(),
                      _GoldButton(
                          label: l.playBotsTitle,
                          icon: Icons.smart_toy_outlined,
                          onPressed: onBots),
                      const SizedBox(height: 8),
                      _OutlineButton(
                          label: l.passPlay,
                          icon: Icons.groups_2_outlined,
                          onPressed: onPassPlay)
                    ]))));
  }
}

class _FaceCard extends StatelessWidget {
  const _FaceCard(
      {super.key,
      required this.card,
      required this.width,
      required this.height,
      this.glow = false});
  final GameCard card;
  final double width, height;
  final bool glow;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final face = switch (card.kind) {
      CardKind.minusOne => '-1',
      CardKind.screwDriver => '0',
      CardKind.plusTwenty => '+20',
      CardKind.redScrew => '25',
      CardKind.command => switch (card.commandName) {
          'lookOwn' => '7/8',
          'lookOpponent' => '9/10',
          'khud' => 'خُد',
          'lookAndSwap' => 'LOOK & SWAP',
          'takeAndGive' => 'TAKE & GIVE',
          'kaabDayr' => '360°',
          'basra' => 'BASRA',
          _ => 'ACT',
        },
      CardKind.wild => l.wildCard,
      CardKind.penalty => l.penaltyCard,
      CardKind.numeral => card.value.toString(),
    };
    final power = powerFor(card);
    final col = switch (card.cardColor) {
      CardColor.red => const Color(0xFFB3202A),
      CardColor.green => const Color(0xFF1E7A56),
      CardColor.neutral => screwNavy,
    };
    final emblem = _emblem(card);
    final drawnFace = RepaintBoundary(
        child: Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: cardIvory,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: glow ? const Color(0xFFFFB547) : screwGold,
              width: glow ? 2 : 1),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: .28),
                blurRadius: 5,
                offset: const Offset(1, 3)),
            if (glow) const BoxShadow(color: Color(0x66FFB547), blurRadius: 10)
          ]),
      child: DecoratedBox(
          decoration: BoxDecoration(
              border: Border.all(
                  color: screwGold.withValues(alpha: .55), width: .7),
              borderRadius: BorderRadius.circular(5)),
          child: Padding(
              padding: const EdgeInsets.all(3),
              child: Stack(children: [
                Align(
                    alignment: Alignment.topLeft,
                    child: Text(face,
                        style: TextStyle(
                            fontFamily: 'PlayfairDisplay',
                            fontSize: width * .19,
                            color: col,
                            fontWeight: FontWeight.w800))),
                Center(
                    child: power == null
                        ? Text(emblem,
                            style: TextStyle(
                                color: col.withValues(alpha: .9),
                                fontSize: width * .38))
                        : Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(_powerIcon(power),
                                size: width * .31, color: col),
                            if (width > 45)
                              Text(_powerShortLabel(power),
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: col,
                                      fontSize: width * .105,
                                      fontWeight: FontWeight.w800,
                                      height: 1.0))
                          ])),
                Align(
                    alignment: Alignment.bottomRight,
                    child: RotatedBox(
                        quarterTurns: 2,
                        child: Text(face,
                            style: TextStyle(
                                fontFamily: 'PlayfairDisplay',
                                fontSize: width * .15,
                                color: col,
                                fontWeight: FontWeight.w700)))),
              ])))));
    // Stitch front artwork is the visual source of truth when the kit
    // supplies an individual image for this identity; the drawn face above
    // remains the fallback (khud has no supplied front yet).
    final art = cardArtFor(card);
    if (art == null) return drawnFace;
    return RepaintBoundary(
        child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: glow ? const Color(0xFFFFB547) : screwGold,
                    width: glow ? 2 : 1),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: .28),
                      blurRadius: 5,
                      offset: const Offset(1, 3)),
                  if (glow)
                    const BoxShadow(color: Color(0x66FFB547), blurRadius: 10)
                ]),
            child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(art,
                    width: width,
                    height: height,
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) => drawnFace))));
  }
}

Widget _flipCard(Widget child, Animation<double> animation) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) => Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .001)
          ..rotateY((1 - animation.value) * 1.5708),
        child: child));
IconData _powerIcon(Power p) => switch (p) {
      Power.peek => Icons.visibility_outlined,
      Power.spy => Icons.manage_search,
      Power.khud => Icons.send_outlined,
      Power.lookAndSwap => Icons.find_replace,
      Power.takeAndGive => Icons.swap_horizontal_circle_outlined,
      Power.kaabDayr => Icons.groups_2_outlined,
      Power.basra => Icons.delete_sweep_outlined
    };
String _powerShortLabel(Power p) => switch (p) {
      Power.peek => 'PEEK',
      Power.spy => 'SPY',
      Power.khud => 'خُد',
      Power.lookAndSwap => 'LOOK & SWAP',
      Power.takeAndGive => 'Take & Give',
      Power.kaabDayr => 'Kaab Dayr',
      Power.basra => 'Basra'
    };

class _CardBack extends StatelessWidget {
  const _CardBack({super.key, required this.width, required this.height});
  final double width, height;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
          child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.asset('assets/cards/png/card_back.png',
            width: width,
            height: height,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) =>
                _FallbackBack(width: width, height: height)),
      ));
}

class _FallbackBack extends StatelessWidget {
  const _FallbackBack({required this.width, required this.height});
  final double width, height;
  @override
  Widget build(BuildContext context) {
    const monogram = Text('S',
        style: TextStyle(
            fontFamily: 'PlayfairDisplay',
            color: screwGold,
            fontSize: 22,
            fontWeight: FontWeight.w700));
    final inset = Container(
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            border: Border.all(color: screwGoldDark),
            borderRadius: BorderRadius.circular(4)),
        child: Center(child: monogram));
    return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF173D32), Color(0xFF081A17)]),
            border: Border.all(color: screwGold, width: 1),
            borderRadius: BorderRadius.circular(6)),
        child: Center(child: inset));
  }
}

class _BackCard extends StatelessWidget {
  const _BackCard(
      {required this.width,
      required this.height,
      this.selected = false,
      this.child});
  final double width, height;
  final bool selected;
  final Widget? child;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: width,
        height: height,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
                color: selected ? const Color(0xFFFFB547) : screwGoldDark,
                width: selected ? 2 : .7),
            boxShadow: selected
                ? const [BoxShadow(color: Color(0x66FFB547), blurRadius: 6)]
                : null),
        child: AnimatedSlide(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            offset: selected ? const Offset(0, -0.06) : Offset.zero,
            child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: child ??
                Image.asset('assets/cards/png/card_back.png',
                    fit: BoxFit.fill,
                    errorBuilder: (_, __, ___) =>
                        _FallbackBack(width: width, height: height)))),
      );
}

class _Scaffold extends StatelessWidget {
  const _Scaffold({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
      body: DecoratedBox(
          decoration: const BoxDecoration(
              gradient: RadialGradient(
                  center: Alignment(0, -.1),
                  radius: 1.3,
                  colors: [screwFelt, screwVignette, screwNavy],
                  stops: [.08, .62, 1])),
          child: child));
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.onBack});
  final String title;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => Row(children: [
        IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new, color: screwGold)),
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontFamily: 'PlayfairDisplay',
                    color: screwIvory,
                    fontSize: 21,
                    fontWeight: FontWeight.w600)))
      ]);
}

class _SetupRow extends StatelessWidget {
  const _SetupRow({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                color: screwMuted, fontSize: 12, letterSpacing: .6)),
        const SizedBox(height: 7),
        child
      ]);
}

class _Pill extends StatelessWidget {
  const _Pill(
      {required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
              color: selected ? screwGold : screwNavy,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: selected ? screwGold : screwGoldDark)),
          child: Text(label,
              style: TextStyle(
                  color: selected ? screwNavy : screwIvory,
                  fontSize: 12,
                  fontWeight: FontWeight.w600))));
}

class _GoldButton extends StatelessWidget {
  const _GoldButton(
      {required this.label,
      required this.icon,
      required this.onPressed,
      this.enabled = true});
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool enabled;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 46,
      child: DecoratedBox(
          decoration: BoxDecoration(
              gradient: LinearGradient(
                  colors: enabled
                      ? [screwGoldLight, screwGold, screwGoldDark]
                      : [screwGoldDark, screwGoldDark]),
              borderRadius: BorderRadius.circular(10)),
          child: ElevatedButton.icon(
              onPressed: enabled ? onPressed : null,
              icon: Icon(icon, color: screwNavy),
              // Long Arabic labels must ellipsize inside the button instead
              // of overflowing its fixed height/width on narrow phones.
              label: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: screwNavy, fontWeight: FontWeight.w700)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10))))));
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton(
      {required this.label, required this.icon, required this.onPressed});
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 40,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10)),
        style: OutlinedButton.styleFrom(
            foregroundColor: screwIvory,
            backgroundColor: screwNavy,
            side: const BorderSide(color: screwGoldDark),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
      ));
}

class _Status extends StatelessWidget {
  const _Status({required this.text, this.busy = false});
  final String text;
  final bool busy;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 40,
      child: Center(
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (busy)
          const Padding(
              padding: EdgeInsetsDirectional.only(end: 6),
              child: SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                      strokeWidth: 1.4, color: screwGold))),
        Text(text, style: const TextStyle(color: screwGoldLight, fontSize: 10))
      ])));
}

String _name(AppLocalizations l, int p, SessionMode mode) =>
    mode == SessionMode.bots
        ? switch (p) {
            0 => l.youLabel,
            1 => l.botOne,
            2 => l.botTwo,
            _ => l.botThree
          }
        : switch (p) {
            0 => l.playerOneSeat,
            1 => l.playerTwoSeat,
            2 => l.playerThreeSeat,
            _ => l.playerFourSeat
          };
String _event(AppLocalizations l, GameEventType t) => switch (t) {
      GameEventType.roundStart => l.eventRoundStart,
      GameEventType.draw => l.eventDraw,
      GameEventType.takeDiscard => l.eventTakeDiscard,
      GameEventType.swap => l.eventSwap,
      GameEventType.discard => l.eventDiscard,
      GameEventType.screw => l.eventScrew,
      GameEventType.power => l.eventPower,
      GameEventType.roundComplete => l.eventRound
    };
String _powerHint(AppLocalizations l, SessionPhase p) => switch (p) {
      SessionPhase.powerPeek => l.peek,
      SessionPhase.powerSpyTarget => l.spy,
      SessionPhase.powerTakeAndGive => l.powerHintTakeGive,
      SessionPhase.powerLookTarget ||
      SessionPhase.powerLookDecision =>
        l.lookSwap,
      SessionPhase.powerKaabMode => l.powerHintKaabMode,
      SessionPhase.powerKaabDayr => l.powerHintKaabDayr,
      SessionPhase.powerKhud => l.powerHintKhud,
      SessionPhase.powerBasra => l.powerHintBasra,
      _ => l.powerGuide
    };
String _emblem(GameCard c) => switch (c.emblem) {
      Emblem.sunBurst => '☼',
      Emblem.crescentMoon => '☾',
      Emblem.laurelLeaf => '❧',
      Emblem.crownDiamond => '♛',
      Emblem.none => c.commandName ??
          switch (c.kind) {
            CardKind.minusOne => '-1',
            CardKind.screwDriver => '0',
            CardKind.plusTwenty => '+20',
            CardKind.redScrew => '25',
            CardKind.command => '✦',
            CardKind.wild => '★',
            CardKind.penalty => '+15',
            CardKind.numeral => ''
          }
    };
String _digits(BuildContext c, int value) {
  final s = '$value';
  if (Localizations.localeOf(c).languageCode != 'ar') return s;
  const d = '٠١٢٣٤٥٦٧٨٩';
  return s.replaceAllMapped(RegExp(r'[0-9]'), (m) => d[int.parse(m.group(0)!)]);
}

Future<void> _soundSettings(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context)!;
      final audio = ScrewAudio.instance;
      // AnimatedBuilder (not local dialog state) so the table's sound icon,
      // which listens to the same notifier, updates as soon as this closes.
      return AnimatedBuilder(
          animation: audio,
          builder: (context, _) => AlertDialog(
                backgroundColor: screwNavy,
                title: Text(l.soundEffects,
                    style: const TextStyle(color: screwGoldLight)),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  SwitchListTile(
                    title: Text(l.muteEffects,
                        style: const TextStyle(color: screwIvory)),
                    value: audio.muted,
                    onChanged: (value) => audio.muted = value,
                  ),
                  Row(children: [
                    const Icon(Icons.volume_down, color: screwMuted),
                    Expanded(
                        child: Slider(
                      value: audio.volume,
                      min: 0,
                      max: 1,
                      onChanged: (value) => audio.volume = value,
                    )),
                    const Icon(Icons.volume_up, color: screwMuted),
                  ]),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l.close,
                          style: const TextStyle(color: screwGoldLight)))
                ],
              ));
    });

void _message(BuildContext c, Object e) => ScaffoldMessenger.of(c).showSnackBar(
    SnackBar(content: Text(e.toString()), backgroundColor: screwNavy));
void _guide(BuildContext c, AppLocalizations l) => showModalBottomSheet<void>(
    context: c,
    backgroundColor: screwNavy,
    builder: (c) => SafeArea(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('${l.peek} · ${l.spy} · ${l.blindSwap} · ${l.lookSwap}',
                style: const TextStyle(color: screwIvory)))));

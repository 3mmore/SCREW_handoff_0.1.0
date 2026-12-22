import 'dart:async';
import 'package:flutter/material.dart';
import '../../audio/screw_audio.dart';
import '../../config/deck.dart';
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
import 'online_client.dart';

class OnlineHubScreen extends StatefulWidget {
  const OnlineHubScreen({
    super.key,
    required this.onBack,
    this.initialTab = 0,
    this.startInJoinMode = false,
  });
  final VoidCallback onBack;
  final int initialTab;
  final bool startInJoinMode;
  @override
  State<OnlineHubScreen> createState() => _OnlineHubScreenState();
}

class _OnlineHubScreenState extends State<OnlineHubScreen>
    with SingleTickerProviderStateMixin {
  late final OnlineClient client;
  late final TabController tabs;
  StreamSubscription<Map<String, dynamic>>? subscription;
  Map<String, dynamic>? room;
  Map<String, dynamic>? friendData;
  List<Map<String, dynamic>> friendSearchResults = [];
  final joinCode = TextEditingController();
  final friendCode = TextEditingController();
  final name = TextEditingController();
  String? roomCode;
  bool loading = true;
  Object? problem;

  @override
  void initState() {
    super.initState();
    client = OnlineClient();
    tabs = TabController(
        length: 3,
        vsync: this,
        initialIndex: widget.initialTab.clamp(0, 2).toInt());
    subscription = client.messages.listen(_message);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      await client.initialize();
      await _refreshFriends();
    } on Object catch (e) {
      problem = e;
    }
    if (mounted) setState(() => loading = false);
  }

  /// Header refresh: re-run bootstrap while we have no identity yet (server
  /// was unreachable on first launch), otherwise just refresh friends.
  Future<void> _retryOrRefresh() async {
    if (client.identity == null) {
      if (mounted) setState(() => loading = true);
      await _initialize();
    } else {
      await _refreshFriends();
    }
  }

  void _message(Map<String, dynamic> m) {
    if (!mounted) return;
    if (m['type'] == 'room.state') {
      final incomingRevision = m['revision'] as int? ?? 0;
      final currentRevision = room?['revision'] as int? ?? -1;
      if (incomingRevision < currentRevision) return;
      room = m;
      roomCode = m['code'] as String?;
    }
    if (m['type'] == 'room.created') {
      roomCode = m['code'] as String?;
    }
    if (m['type'] == 'room.invite') {
      joinCode.text = m['code'] as String? ?? '';
      tabs.animateTo(0);
      _showRoomInvite(joinCode.text);
    }
    if (m['type'] == 'friend.request' || m['type'] == 'friend.updated') {
      unawaited(_refreshFriends());
      final l = AppLocalizations.of(context)!;
      _toast(m['type'] == 'friend.request'
          ? l.newFriendRequest
          : l.friendListUpdated);
    }
    if (m['type'] == 'error')
      _toast(_friendlyError(m['error']?.toString() ?? 'unknown'));
    setState(() {});
  }

  Future<void> _showRoomInvite(String code) async {
    final join = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final l = AppLocalizations.of(dialogContext)!;
        return AlertDialog(
          backgroundColor: screwNavy,
          title:
              Text(l.roomInvitation, style: const TextStyle(color: screwGold)),
          content: Text(l.joinRoomPrompt(code),
              style: const TextStyle(color: screwIvory)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(l.later)),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(l.joinRoom)),
          ],
        );
      },
    );
    if (join == true && mounted) {
      _send({'type': 'room.join', 'code': code});
    }
  }

  Future<void> _searchPlayers() async {
    final query = friendCode.text.trim();
    if (query.isEmpty) return;
    try {
      final response = await client.searchPlayers(query);
      friendSearchResults = (response['results'] as List? ?? const [])
          .map((entry) => Map<String, dynamic>.from(entry as Map))
          .toList();
      if (friendSearchResults.isEmpty)
        _toast(AppLocalizations.of(context)!.noMatchingPlayer);
      if (mounted) setState(() {});
    } on Object catch (e) {
      _toast(e.toString());
    }
  }

  String _friendlyError(String code) {
    final l = AppLocalizations.of(context)!;
    return switch (code) {
      'not_your_turn' => l.notYourTurnMsg,
      'room_not_found' => l.roomNotFoundMsg,
      'room_full_or_started' => l.roomFullOrStartedMsg,
      'players_not_ready' => l.playersNotReadyMsg,
      'host_only' => l.hostOnlyMsg,
      'invalid_slot' || 'select_two_distinct_slots' => l.chooseValidDistinctMsg,
      _ => code.replaceAll('_', ' '),
    };
  }
  void _toast(String value) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _refreshFriends() async {
    try {
      friendData = await client.friends();
      if (mounted) setState(() {});
    } on Object catch (e) {
      problem = e;
      if (mounted) setState(() {});
    }
  }

  void _send(Map<String, Object?> message) {
    try {
      client.send(message);
    } on Object catch (e) {
      _toast(e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    if (loading)
      return _OnlineScaffold(
          child:
              const Center(child: CircularProgressIndicator(color: screwGold)));
    if (room != null && room!['status'] != 'lobby')
      return _OnlineGameView(
          client: client, room: room!, onBackToLobby: widget.onBack);
    return _OnlineScaffold(
        child: SafeArea(
            child: Column(children: [
      Row(children: [
        IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back_ios_new, color: screwGold)),
        Expanded(
            child: Text(l.onlineRooms,
                style: const TextStyle(
                    color: screwIvory,
                    fontFamily: 'PlayfairDisplay',
                    fontSize: 21))),
        IconButton(
            onPressed: _retryOrRefresh,
            icon: const Icon(Icons.refresh, color: screwGold))
      ]),
      if (problem != null && client.identity == null)
        _Notice(text: '${l.cannotConnectNotice} ${problem.toString()}'),
      if (client.identity != null)
        _IdentityChip(identity: client.identity!, onEdit: _editName),
      if (!client.ready && client.identity != null)
        _Notice(text: l.connectingToGameServer),
      TabBar(
          controller: tabs,
          labelColor: screwGold,
          unselectedLabelColor: screwMuted,
          indicatorColor: screwGold,
          tabs: [
            Tab(text: l.tabRooms),
            Tab(text: l.tabFriends),
            Tab(text: l.profile)
          ]),
      Expanded(
          child: TabBarView(
              controller: tabs,
              children: [_roomsTab(), _friendsTab(), _profileTab()])),
    ])));
  }

  Widget _roomsTab() {
    final l = AppLocalizations.of(context)!;
    if (room != null) return _roomLobby(room!);
    return ListView(padding: const EdgeInsets.all(16), children: [
      _Notice(text: l.onlinePlayNotice),
      const SizedBox(height: 15),
      _ActionButton(
          label: l.createRoom,
          icon: Icons.add_circle_outline,
          onTap: client.ready
              ? () => _send({'type': 'room.create', 'capacity': 4})
              : null),
      const SizedBox(height: 16),
      TextField(
          controller: joinCode,
          textCapitalization: TextCapitalization.characters,
          maxLength: 6,
          autofocus: widget.startInJoinMode,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(color: screwIvory),
          decoration: _field(l.roomCodeLabel)),
      _ActionButton(
          label: l.joinRoom,
          icon: Icons.meeting_room_outlined,
          onTap: client.ready && joinCode.text.trim().length == 6
              ? () => _send({
                    'type': 'room.join',
                    'code': joinCode.text.trim().toUpperCase()
                  })
              : null),
      const SizedBox(height: 18),
      if (!client.ready)
        Text(
          client.lastError?.toString() ?? l.connectingToServer,
          style: const TextStyle(color: screwMuted, fontSize: 11),
        ),
    ]);
  }

  Widget _roomLobby(Map<String, dynamic> r) {
    final l = AppLocalizations.of(context)!;
    final people = (r['players'] as List? ?? const []).cast<Map>();
    final host = people
        .any((p) => p['host'] == true && p['id'] == client.identity?['id']);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
            color: screwNavy,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: screwGold)),
        child: Column(children: [
          Text(l.roomCodeLabel.toUpperCase(),
              style: const TextStyle(color: screwMuted, letterSpacing: 2)),
          const SizedBox(height: 5),
          SelectableText(roomCode ?? '',
              style: const TextStyle(
                  color: screwGold,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 5)),
          const SizedBox(height: 3),
          Text(l.seatsCount(people.length, (r['capacity'] as int?) ?? 0),
              style: const TextStyle(color: screwMuted)),
        ]),
      ),
      const SizedBox(height: 14),
      for (final p in people)
        ListTile(
          leading: Icon(
            p['connected'] == true ? Icons.circle : Icons.circle_outlined,
            size: 13,
            color: p['connected'] == true ? Colors.greenAccent : screwMuted,
          ),
          title: Text(
            p['name']?.toString() ?? 'Player',
            style: const TextStyle(color: screwIvory),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (p['host'] == true)
                const Icon(Icons.star, color: screwGold, size: 16),
              if (p['id'] == client.identity?['id'])
                TextButton(
                  onPressed: () => _send({
                    'type': 'room.ready',
                    'code': roomCode,
                    'ready': p['ready'] != true,
                  }),
                  child: Text(
                    p['ready'] == true ? '${l.readyLabel} ✓' : l.readyLabel,
                    style: const TextStyle(color: screwGold),
                  ),
                ),
            ],
          ),
        ),
      if (host)
        _ActionButton(
            label: l.startMatch,
            icon: Icons.play_arrow,
            onTap: people.length >= 2 && people.every((p) => p['ready'] == true)
                ? () =>
                    _send({'type': 'room.start', 'code': roomCode, 'rounds': 3})
                : null),
      const SizedBox(height: 12),
      if (friendData != null)
        for (final f
            in (friendData!['friends'] as List? ?? const []).cast<Map>())
          if (f['online'] == true)
            TextButton.icon(
                onPressed: () => _send({
                      'type': 'room.invite',
                      'code': roomCode,
                      'playerId': f['id']
                    }),
                icon: const Icon(Icons.send, size: 15),
                label: Text(l.invitePlayer('${f['displayName']}'),
                    style: const TextStyle(color: screwGoldLight))),
      TextButton(
          onPressed: () {
            _send({'type': 'room.leave', 'code': roomCode});
            setState(() => room = null);
          },
          child: Text(l.leaveRoom,
              style: const TextStyle(color: Colors.redAccent))),
    ]);
  }

  Widget _friendsTab() {
    final l = AppLocalizations.of(context)!;
    final data = friendData;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
            child: TextField(
                controller: friendCode,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: screwIvory),
                decoration: _field(l.searchPlayersHint),
                onSubmitted: (_) => _searchPlayers())),
        const SizedBox(width: 8),
        IconButton(
            tooltip: l.searchPlayers,
            onPressed: _searchPlayers,
            icon: const Icon(Icons.search, color: screwGold))
      ]),
      const SizedBox(height: 12),
      for (final result in friendSearchResults)
        ListTile(
          leading: Icon(Icons.person_add_alt_1,
              color: result['online'] == true ? Colors.greenAccent : screwGold),
          title: Text(result['username']?.toString() ?? '@Player',
              style: const TextStyle(
                  color: screwIvory, fontWeight: FontWeight.w700)),
          subtitle: Text('${result['displayName']} · ${result['friendCode']}',
              style: const TextStyle(color: screwMuted)),
          trailing: TextButton(
            onPressed: () async {
              try {
                await client.addFriend(result['friendCode'].toString());
                friendSearchResults = [];
                friendCode.clear();
                await _refreshFriends();
                _toast(l.friendRequestSent);
              } on Object catch (e) {
                _toast(e.toString());
              }
            },
            child: Text(l.addFriend, style: const TextStyle(color: screwGold)),
          ),
        ),
      const SizedBox(height: 12),
      for (final f in (data?['friends'] as List? ?? const []).cast<Map>())
        ListTile(
            leading: Icon(Icons.person,
                color: f['online'] == true ? Colors.greenAccent : screwMuted),
            title: Text(f['displayName'].toString(),
                style: const TextStyle(color: screwIvory)),
            subtitle: Text(f['online'] == true ? l.playerOnline : l.playerOffline,
                style: const TextStyle(color: screwMuted)),
            trailing: IconButton(
                onPressed: () async {
                  await client.removeFriend(f['id'].toString());
                  await _refreshFriends();
                },
                icon: const Icon(Icons.person_remove_outlined,
                    color: screwMuted))),
      const SizedBox(height: 12),
      Text(l.friendRequestsTitle, style: const TextStyle(color: screwGoldLight)),
      for (final r in (data?['incoming'] as List? ?? const []).cast<Map>())
        ListTile(
            title: Text(
                (r['sender'] as Map?)?['displayName']?.toString() ?? 'Player',
                style: const TextStyle(color: screwIvory)),
            trailing: Wrap(children: [
              IconButton(
                  onPressed: () async {
                    await client.respondFriend(r['id'].toString(), true);
                    await _refreshFriends();
                  },
                  icon: const Icon(Icons.check, color: Colors.greenAccent)),
              IconButton(
                  onPressed: () async {
                    await client.respondFriend(r['id'].toString(), false);
                    await _refreshFriends();
                  },
                  icon: const Icon(Icons.close, color: Colors.redAccent))
            ])),
    ]);
  }

  Widget _profileTab() {
    final l = AppLocalizations.of(context)!;
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (client.identity != null)
        _IdentityChip(identity: client.identity!, onEdit: _editName),
      const SizedBox(height: 12),
      _Notice(text: l.guestIdentityNotice)
    ]);
  }
  Future<void> _editName() async {
    name.text = client.identity?['displayName']?.toString() ?? '';
    final value = await showDialog<String>(
        context: context,
        builder: (c) {
          final l = AppLocalizations.of(c)!;
          return AlertDialog(
              title: Text(l.displayNameLabel),
              content: TextField(controller: name, maxLength: 22),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: Text(l.cancel)),
                TextButton(
                    onPressed: () => Navigator.pop(c, name.text),
                    child: Text(l.saveLabel))
              ]);
        });
    if (value == null) return;
    try {
      await client.changeName(value);
      setState(() {});
    } on Object catch (e) {
      _toast(e.toString());
    }
  }

  @override
  void dispose() {
    unawaited(subscription?.cancel());
    tabs.dispose();
    joinCode.dispose();
    friendCode.dispose();
    name.dispose();
    client.dispose();
    super.dispose();
  }
}

/// Width for one card in the viewer's online hand.
///
/// Each card's footprint is its width plus 10px (2px container padding on
/// each side + 3px gesture padding on each side). Shrinking cards to fit —
/// instead of clamping to a 48px minimum — keeps 5+ card hands (Basra miss,
/// خُد receiver) from overflowing narrow phones. Visible for tests.
double onlineHandCardWidth(double availableWidth, int handCount) {
  if (handCount <= 0) return 76;
  final perCard = (availableWidth - handCount * 10) / handCount;
  return perCard.clamp(20.0, 76.0).toDouble();
}

class _OnlineGameView extends StatefulWidget {
  const _OnlineGameView(
      {required this.client, required this.room, required this.onBackToLobby});
  final OnlineClient client;
  final Map<String, dynamic> room;
  final VoidCallback onBackToLobby;
  @override
  State<_OnlineGameView> createState() => _OnlineGameViewState();
}

class _OnlineGameViewState extends State<_OnlineGameView> {
  StreamSubscription<Map<String, dynamic>>? subscription;
  Map<String, dynamic>? privateCard;
  List<Map<String, dynamic>> previewCards = [];
  final Set<int> selected = {};
  int? handSelection;
  int? takeGiveOwnSlot;
  final Set<int> kaabInspectedSlots = {};
  String? selectedKaabMode;
  bool basraSelectMode = false;
  int? basraSelectedSlot;
  bool actionPending = false;
  int actionSequence = 0;
  (int seat, int slot)? firstBlind;
  int? lookSeat;
  Timer? hideTimer, ticker;
  int seconds = 0;
  @override
  void initState() {
    super.initState();
    subscription = widget.client.messages.listen(_message);
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => seconds = _secondsLeft);
    });
    _updateTimer();
  }

  Map<String, dynamic> get r => widget.room;
  int get _secondsLeft {
    final deadline = DateTime.tryParse(r['deadline']?.toString() ?? '');
    return deadline == null
        ? 0
        : deadline.difference(DateTime.now().toUtc()).inSeconds.clamp(0, 99999);
  }

  void _updateTimer() {
    seconds = _secondsLeft;
  }

  void _message(Map<String, dynamic> m) {
    if (!mounted) return;
    if (m['type'] == 'private.peek') {
      previewCards = (m['cards'] as List? ?? const [])
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
      _hideAfter(m['durationMs'] is int ? m['durationMs'] as int : 3000);
    }
    if (m['type'] == 'private.power_reveal') {
      unawaited(ScrewAudio.instance.play('reveal'));
      actionPending = false;
      privateCard = Map<String, dynamic>.from(m['card'] as Map);
      _hideAfter(m['durationMs'] is int ? m['durationMs'] as int : 3000);
    }
    if (m['type'] == 'room.state' && m['code'] == r['code']) {
      if ((m['status'] == 'round_results' || m['status'] == 'match_results') &&
          m['status'] != r['status']) {
        unawaited(ScrewAudio.instance.play('round'));
      }
      _updateTimer();
      actionPending = false;
      if (m['status'] != r['status']) {
        if (m['status'] == 'initial_peek') {
          unawaited(ScrewAudio.instance.play('deal'));
        }
        hideTimer?.cancel();
        privateCard = null;
        previewCards.clear();
        selected.clear();
        handSelection = null;
        takeGiveOwnSlot = null;
        kaabInspectedSlots.clear();
        selectedKaabMode = null;
        basraSelectMode = false;
        basraSelectedSlot = null;
        firstBlind = null;
        lookSeat = null;
      }
    }
    if (m['type'] == 'error') {
      actionPending = false;
      _toast(_friendlyOnlineError(m['error']?.toString() ?? 'unknown'));
    }
    if (m['type'] == 'room.invite') {
      _toast('Invite received: ${m['code']}');
    }
    setState(() {});
  }

  void _hideAfter(int millis) {
    hideTimer?.cancel();
    hideTimer = Timer(Duration(milliseconds: millis), () {
      if (mounted)
        setState(() {
          previewCards.clear();
          privateCard = null;
        });
    });
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _friendlyOnlineError(String code) => switch (code) {
        'not_your_turn' => 'Not your turn yet.',
        'invalid_drawn_action' ||
        'discard_card_must_be_swapped' =>
          'Choose one of your cards to swap, or discard the drawn card.',
        'invalid_slot' || 'invalid_target' => 'Choose a valid card and target.',
        _ => code.replaceAll('_', ' '),
      };

  void _send(String action, [Map<String, Object?> extra = const {}]) {
    if (actionPending) return;
    final cue = switch (action) {
      'draw' || 'take_discard' => 'draw',
      'discard' || 'swap' || 'basra' => 'discard',
      'khud_transfer' || 'take_give' || 'confirm_look' => 'transfer',
      'peek' || 'spy' || 'kaab_peek' || 'look_target' => 'reveal',
      _ => null,
    };
    if (cue != null) unawaited(ScrewAudio.instance.play(cue));
    actionPending = true;
    try {
      widget.client.send({
        'type': 'game.action',
        'code': r['code'],
        'action': action,
        'actionId':
            '${DateTime.now().microsecondsSinceEpoch}-${actionSequence++}',
        ...extra
      });
    } on Object catch (e) {
      actionPending = false;
      _toast(e.toString());
    }
  }

  bool get myTurn => r['currentSeat'] == r['yourSeat'];
  int get mySeat => r['yourSeat'] as int? ?? -1;
  String get status => r['status']?.toString() ?? '';
  List<dynamic> get known => (r['yourKnownCards'] as List? ?? const []);
  List<dynamic> get players => (r['players'] as List? ?? const []);
  List<dynamic> get opponents => (r['opponents'] as List? ?? const []);

  /// Public activity history from server-broadcast events (seat + action
  /// only; never card identities or private reveals).
  void _showOnlineHistory(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final events = (r['events'] as List? ?? const []).cast<Map>();
    final people = players;
    String seatName(int seat) => seat >= 0 && seat < people.length
        ? (people[seat]['name']?.toString() ?? '')
        : '';
    String actionText(String action) => switch (action) {
          'draw' => l.eventDraw,
          'take_discard' => l.eventTakeDiscard,
          'discard' => l.eventDiscard,
          'swap' => l.eventSwap,
          'screw' => l.eventScrew,
          'round' => l.eventRound,
          _ => l.eventPower,
        };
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
                  child: events.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(l.empty,
                              style: const TextStyle(color: screwIvory)))
                      : ListView(shrinkWrap: true, children: [
                          for (final e in events)
                            ListTile(
                                dense: true,
                                leading: const Icon(Icons.circle,
                                    size: 8, color: screwGold),
                                title: Text(
                                    seatName((e['seat'] as num?)?.toInt() ?? -1),
                                    style: const TextStyle(color: screwIvory)),
                                subtitle: Text(
                                    actionText(e['action']?.toString() ?? ''),
                                    style:
                                        const TextStyle(color: screwMuted)))
                        ])),
              const SizedBox(height: 10),
            ])));
  }

  @override
  Widget build(BuildContext context) {
    if (status == 'round_results' || status == 'match_results')
      return _resultView(status == 'match_results');
    final l = AppLocalizations.of(context)!;
    return _OnlineScaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(children: [
                  Row(children: [
                    IconButton(
                        onPressed: widget.onBackToLobby,
                        icon: const Icon(Icons.close, color: screwGold)),
                    Text(l.roomBadge('${r['code']}'),
                        style: const TextStyle(
                            color: screwGold, letterSpacing: 2)),
                    const Spacer(),
                    Text(l.roundBadge((r['round'] as int?) ?? 0,
                            (r['rounds'] as int?) ?? 0),
                        style: const TextStyle(color: screwMuted)),
                    const SizedBox(width: 10),
                    IconButton(
                        tooltip: l.activityTitle,
                        onPressed: () => _showOnlineHistory(context),
                        icon: const Icon(Icons.history, color: screwGold)),
                    IconButton(
                        tooltip: l.soundEffects,
                        onPressed: () => _showOnlineSoundSettings(context),
                        icon: ListenableBuilder(
                            listenable: ScrewAudio.instance,
                            builder: (context, _) => Icon(
                                ScrewAudio.instance.muted
                                    ? Icons.volume_off
                                    : Icons.volume_up,
                                color: screwGold))),
                    Text(l.secondsBadge(seconds),
                        style: TextStyle(
                            color: seconds < 10
                                ? Colors.redAccent
                                : screwGoldLight))
                  ]),
                  _OnlineTurnStrip(room: r),
                  Expanded(child: _table()),
                  if (status == 'initial_peek' && r['yourPeekComplete'] != true)
                    _bottomButton(
                        _isArabic
                            ? 'شوف الكارتين المختارين'
                            : 'Inspect selected two cards',
                        selected.length == 2 && !actionPending, () {
                      if (actionPending) return;
                      actionPending = true;
                      widget.client.send({
                        'type': 'game.peek',
                        'code': r['code'],
                        'slots': selected.toList()
                      });
                    }),
                  if (status == 'power_kaab_mode' && myTurn)
                    Row(children: [
                      Expanded(
                        child: _bottomButton(
                            l.kaabModeEveryPlayer,
                            !actionPending,
                            () {
                              selectedKaabMode = 'everyPlayer';
                              _send('kaab_mode', {'mode': 'everyPlayer'});
                            }),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _bottomButton(
                            l.kaabModeOwnTwo,
                            !actionPending,
                            () {
                              selectedKaabMode = 'ownTwo';
                              _send('kaab_mode', {'mode': 'ownTwo'});
                            }),
                      )
                    ]),
                  if (status == 'initial_peek' && r['yourPeekComplete'] == true)
                    _Notice(
                        text: _isArabic
                            ? 'تمت النظرة السرية. انتظر باقي اللاعبين.'
                            : 'Your private peek is done. Waiting for the other players.'),
                  if (status == 'playing' && myTurn)
                    Row(children: [
                      Expanded(
                          child: _bottomButton(l.callScrew, !actionPending,
                              () => _send('screw'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: _bottomButton(
                        _isArabic ? 'بصرة' : 'BASRA',
                        !actionPending &&
                            basraSelectedSlot != null &&
                            r['discardTop'] != null,
                        () => _send('basra', {'slot': basraSelectedSlot!}),
                      )),
                      TextButton(
                        onPressed: r['discardTop'] == null && !basraSelectMode
                            ? null
                            : () => setState(() {
                                  basraSelectMode = !basraSelectMode;
                                  basraSelectedSlot = null;
                                }),
                        child: Text(basraSelectMode
                            ? l.cancel
                            : (_isArabic ? 'اختار كارت' : 'Select card')),
                      ),
                    ]),
                  if (status == 'drawn' && myTurn)
                    Column(children: [
                      _Notice(
                          text: _isArabic
                              ? (r['canDiscardPending'] == true
                                  ? 'اختار مكان الكارت في ورقك للتبديل، أو ارمي الكارت المسحوب.'
                                  : 'اختار مكانًا من ورقك لتبديل كارت الرمية المكشوفة.')
                              : (r['canDiscardPending'] == true
                                  ? 'Select one of your four card positions to exchange, or discard the drawn card.'
                                  : 'Select the exact position to replace with the visible discard.')),
                      Row(children: [
                        if (r['canDiscardPending'] == true)
                          Expanded(
                              child: _bottomButton(l.discardDrawn,
                                  !actionPending, () => _send('discard'))),
                        if (r['canDiscardPending'] == true)
                          const SizedBox(width: 8),
                        Expanded(
                            child: _bottomButton(
                                l.swap,
                                handSelection != null && !actionPending,
                                () => _send('swap', {'slot': handSelection!}))),
                      ]),
                    ]),
                ]))));
  }

  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  Widget _table() {
    final discard =
        Map<String, dynamic>.from((r['discardTop'] as Map?) ?? const {});
    final pending =
        Map<String, dynamic>.from((r['pendingCard'] as Map?) ?? const {});
    final count = players.length;
    return LayoutBuilder(builder: (context, bounds) {
      final handCount = (r['yourCardCount'] as int?) ?? 4;
      final cardWidth = onlineHandCardWidth(bounds.maxWidth, handCount);
      final cardHeight = cardWidth * 1.42;
      return Stack(clipBehavior: Clip.none, children: [
        for (var seat = 0; seat < count; seat++)
          if (seat != mySeat)
            Align(
              alignment: _seatAlignment(seat, count),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: _onlineSeat(seat,
                    compact: count > 2,
                    quarterTurns: _seatQuarterTurns(seat, count)),
              ),
            ),
        Positioned(
          top: bounds.maxHeight * .34,
          left: 0,
          right: 0,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _pileTap(
              label: _isArabic ? 'اسحب كارت مخفي' : 'Draw hidden card',
              subtitle: '${r['drawCount'] ?? 0}',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _OnlineCard(
                  key: ValueKey(
                      'draw-${r['drawCount']}-${pending['id'] ?? 'back'}'),
                  data: pending.isEmpty ? null : pending,
                  back: pending.isEmpty,
                  width: 78,
                  height: 112,
                ),
              ),
              enabled: status == 'playing' && myTurn && !actionPending,
              onTap: () => _send('draw'),
            ),
            const SizedBox(width: 22),
            _pileTap(
              label: _isArabic ? 'الكارت المكشوف' : 'Face-up discard',
              subtitle: _isArabic ? 'اسحب للتبديل' : 'Take and exchange',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(scale: animation, child: child)),
                child: _OnlineCard(
                    key: ValueKey('discard-${discard['id'] ?? 'empty'}'),
                    data: discard,
                    width: 78,
                    height: 112),
              ),
              enabled: status == 'playing' && myTurn && !actionPending,
              onTap: () => _send('take_discard'),
            ),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (status == 'playing' && myTurn)
              _Notice(
                  text: _isArabic
                      ? 'دورك: اسحب كارت من الكومة أو اختار الكارت المكشوف.'
                      : 'Your turn: draw a hidden card or take the face-up discard.'),
            if (status == 'playing' && !myTurn)
              _Notice(
                  text: _isArabic
                      ? 'في انتظار دور اللاعب النشط…'
                      : 'Waiting for the active player…'),
            if (status == 'drawn' && myTurn && pending.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(_isArabic ? 'الكارت المسحوب:' : 'Drawn card:',
                      style: const TextStyle(
                          color: screwGoldLight, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  _OnlineCard(data: pending, width: 48, height: 68),
                  if (pending['power'] != null)
                    Flexible(
                        child: Text(
                            _powerExplain(
                                pending['power'].toString(), _isArabic),
                            style: const TextStyle(
                                color: screwIvory, fontSize: 12),
                            maxLines: 2)),
                ]),
              ),
            if (status == 'initial_peek')
              _Notice(
                  text: _isArabic
                      ? 'اختار كارتين من الأربعة وشوفهم سرًا، وبعدها افتكر مكانهم.'
                      : 'Choose exactly two cards to inspect privately. Remember their positions.'),
            if (status.startsWith('power_') && myTurn)
              _Notice(
                  text: status == 'power_kaab_dayr'
                      ? '${_powerPrompt(status, _isArabic)} · ${AppLocalizations.of(context)!.kaabProgress(kaabInspectedSlots.length, r['kaabMode'] == 'ownTwo' ? 2 : players.length)}'
                      : _powerPrompt(status, _isArabic)),
            if (status == 'power_look_decision' && myTurn)
              _Notice(
                  text: _isArabic
                      ? 'التبديل إلزامي: اختار مكانًا من ورقك.'
                      : 'The swap is mandatory. Select one of your hand positions.'),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var slot = 0;
                  slot < ((r['yourCardCount'] as int?) ?? 4);
                  slot++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _tapOwn(slot),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color:
                              handSelection == slot || selected.contains(slot)
                                  ? screwGoldLight
                                  : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Stack(children: [
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child:
                                ScaleTransition(scale: animation, child: child),
                          ),
                          child: _OnlineCard(
                            key: ValueKey('hidden-$slot'),
                            back: true,
                            width: cardWidth,
                            height: cardHeight,
                            selected: handSelection == slot ||
                                selected.contains(slot) ||
                                (status == 'power_kaab_dayr' &&
                                    kaabInspectedSlots
                                        .contains(mySeat * 100 + slot)),
                          ),
                        ),
                        if (privateCard != null &&
                            privateCard!['target'] == mySeat &&
                            privateCard!['slot'] == slot)
                          Positioned.fill(
                            child: _OnlineCard(
                              data: Map<String, dynamic>.from(
                                  privateCard!['card'] as Map),
                              width: cardWidth,
                              height: cardHeight,
                            ),
                          ),
                        for (final reveal
                            in previewCards.where((x) => x['slot'] == slot))
                          Positioned.fill(
                            child: _OnlineCard(
                              data: Map<String, dynamic>.from(
                                  reveal['card'] as Map),
                              width: cardWidth,
                              height: cardHeight,
                            ),
                          ),
                      ]),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 3),
            Text(
                _isArabic
                    ? 'ورقك — اختار المكان بنفسك'
                    : 'Your hand · tap the exact position',
                style: const TextStyle(color: screwMuted, fontSize: 11)),
          ]),
        ),
      ]);
    });
  }

  // Directional so the seating order mirrors in Arabic RTL instead of
  // keeping physical left/right seats for every locale.
  AlignmentGeometry _seatAlignment(int seat, int count) {
    final relative = (seat - mySeat + count) % count;
    if (count == 2) return Alignment.topCenter;
    if (count == 3)
      return relative == 1
          ? const AlignmentDirectional(1, -.75)
          : const AlignmentDirectional(-1, -.75);
    return switch (relative) {
      1 => AlignmentDirectional.centerStart,
      2 => Alignment.topCenter,
      _ => AlignmentDirectional.centerEnd,
    };
  }

  /// Inward-facing card orientation per seat (mirrors the local table):
  /// top seats 2 (upside-down to the viewer below), directional start/end
  /// seats point their card tops toward the table center.
  int _seatQuarterTurns(int seat, int count) {
    final relative = (seat - mySeat + count) % count;
    if (count == 2 || count == 3) return 2;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return switch (relative) {
      1 => rtl ? 3 : 1,
      2 => 2,
      _ => rtl ? 1 : 3,
    };
  }

  Widget _pileTap(
          {required String label,
          required String subtitle,
          required Widget child,
          required bool enabled,
          required VoidCallback onTap}) =>
      Semantics(
          button: true,
          enabled: enabled,
          label: '$label. $subtitle',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? onTap : null,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                child,
                const SizedBox(height: 5),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: enabled ? screwIvory : screwMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
                Text(subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: screwMuted, fontSize: 10)),
              ]),
            ),
          ));

  String? _eventIdForPosition(int seat, int slot) {
    final events = (r['events'] as List? ?? const []).whereType<Map>();
    for (final event in events) {
      final action = event['action'];
      bool matches(int? target, int? position) =>
          target == seat && position == slot;
      if (action == 'swap' &&
          matches(event['seat'] as int?, event['slot'] as int?))
        return event['eventId']?.toString();
      if (action == 'blind_swap' &&
          (matches(event['targetA'] as int?, event['slotA'] as int?) ||
              matches(event['targetB'] as int?, event['slotB'] as int?)))
        return event['eventId']?.toString();
      if (action == 'take_give' &&
          ((event['seat'] == seat && event['slotA'] == slot) ||
              matches(event['targetB'] as int?, event['slotB'] as int?)))
        return event['eventId']?.toString();
      if (action == 'look_swap' &&
          ((event['seat'] == seat && event['slotA'] == slot) ||
              matches(event['targetB'] as int?, event['slotB'] as int?)))
        return event['eventId']?.toString();
      if (action == 'khud_transfer' &&
          ((event['seat'] == seat && event['fromSlot'] == slot) ||
              matches(event['target'] as int?, event['toSlot'] as int?)))
        return event['eventId']?.toString();
      if (action == 'basra_miss' && event['seat'] == seat && slot == 0)
        return event['eventId']?.toString();
      if ((action == 'basra_success' || action == 'basra_command') &&
          event['seat'] == seat &&
          slot >= ((event['slot'] as int?) ?? 0))
        return event['eventId']?.toString();
    }
    return null;
  }

  Map<String, dynamic>? _temporaryCardAt(int seat, int slot) {
    final reveal = privateCard;
    if (reveal == null || reveal['target'] != seat || reveal['slot'] != slot) {
      return null;
    }
    final card = reveal['card'];
    return card is Map ? Map<String, dynamic>.from(card) : null;
  }

  Widget _onlineSeat(int seat, {bool compact = false, int quarterTurns = 0}) {
    final person = Map<String, dynamic>.from(players[seat] as Map);
    final connected = person['connected'] == true;
    final active = seat == r['currentSeat'];
    return Container(
      constraints: BoxConstraints(maxWidth: compact ? 100 : 160),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: screwNavy.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: active ? screwGold : screwGoldDark, width: active ? 2 : 1),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle,
              size: 8,
              color: connected ? Colors.greenAccent : Colors.redAccent),
          const SizedBox(width: 5),
          Flexible(
              child: Text(person['name']?.toString() ?? 'Player',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: active ? screwGoldLight : screwIvory,
                      fontSize: 12,
                      fontWeight:
                          active ? FontWeight.bold : FontWeight.normal))),
        ]),
        if (active)
          Text(_isArabic ? 'دوره الآن' : 'ACTIVE TURN',
              style: const TextStyle(
                  color: screwGold, fontSize: 9, letterSpacing: .5)),
        Wrap(alignment: WrapAlignment.center, children: [
          for (var i = 0; i < ((person['cardCount'] as int?) ?? 4); i++)
            Semantics(
              button: true,
              label: AppLocalizations.of(context)!.playerCardSemantics(i + 1),
              child: GestureDetector(
                onTap: () => _tapOpponent(seat, i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: Container(
                    decoration: (status == 'power_spy' ||
                            status == 'power_look_target' ||
                            status == 'power_blind')
                        ? BoxDecoration(
                            border: Border.all(color: screwGoldLight, width: 1),
                            borderRadius: BorderRadius.circular(4))
                        : null,
                    child: TweenAnimationBuilder<double>(
                      key: ValueKey(
                          _eventIdForPosition(seat, i) ?? 'idle-$seat-$i'),
                      tween: Tween<double>(
                          begin: _eventIdForPosition(seat, i) == null ? 1 : .78,
                          end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: RotatedBox(
                          quarterTurns: quarterTurns,
                          child: _OnlineCard(
                          data: _temporaryCardAt(seat, i),
                          back: _temporaryCardAt(seat, i) == null,
                          width: compact ? 16 : 22,
                          height: compact ? 23 : 31,
                          selected:
                              kaabInspectedSlots.contains(seat * 100 + i))),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ]),
    );
  }

  String _powerPrompt(String phase, bool ar) => switch (phase) {
        'power_peek' => ar
            ? 'اختار كارتًا من ورقك لتشوفه سرًا.'
            : 'Tap one of your cards to inspect it privately.',
        'power_spy' => ar
            ? 'اختار لاعبًا وكارتًا من ورقه لتشوفه سرًا.'
            : 'Choose an opponent, then tap one of their cards to inspect privately.',
        'power_khud' => ar
            ? 'اختار كارتًا من يدك ثم لاعبًا آخر. ستنتقل الورقة مخفية دون استبدال.'
            : 'Choose one of your cards, then another player. It transfers hidden; you do not draw a replacement.',
        'power_look_target' => ar
            ? 'اختار كارتًا من لاعب آخر لتشوفه.'
            : 'Choose an opponent card to inspect.',
        'power_look_decision' => ar
            ? 'التبديل إلزامي: اختار مكانًا في ورقك.'
            : 'The exchange is mandatory. Choose one of your positions.',
        'power_take_give' => ar
            ? 'اختار كارتًا من ورقك أولًا، ثم كارتًا من لاعب آخر. لا تكشف البطاقات.'
            : 'Choose one of your cards, then an opponent card. Both stay hidden.',
        'power_kaab_mode' => ar
            ? 'اختار نمطًا واحدًا فقط لكعب داير.'
            : 'Choose exactly one KAAB DAYR mode.',
        'power_kaab_dayr' => r['kaabMode'] == 'everyPlayer'
            ? (ar
                ? 'اختار كارتًا واحدًا من كل لاعب، بما فيهم أنت.'
                : 'Inspect one card from every seated player, including you.')
            : (ar
                ? 'اختار كارتين من يدك.'
                : 'Inspect two cards from your own hand.'),
        'power_basra' => ar
            ? 'اختار كارتًا من يدك للتخلص منه.'
            : 'Choose one card from your hand to remove.',
        _ => ar ? 'نفّذ قدرة الكارت.' : 'Complete the special card action.',
      };

  String _powerExplain(String power, bool ar) => switch (power) {
        'peek' => ar
            ? 'نظرة: شوف كارتًا من ورقك.'
            : 'PEEK: privately inspect one of your cards.',
        'spy' => ar
            ? 'تجسس: شوف كارتًا من لاعب آخر.'
            : 'SPY: privately inspect an opponent card.',
        'khud' => ar
            ? 'خُد: انقل كارتًا من يدك إلى لاعب آخر دون أن يراه.'
            : 'خُد: transfer one of your cards to another player without revealing it.',
        'lookAndSwap' => ar
            ? 'شوف كارتًا من لاعب ثم بدّله إجباريًا بكارت من يدك.'
            : 'LOOK & SWAP: inspect one opponent card, then swap it with one of yours.' ,
        'takeAndGive' => ar
            ? 'خد وهات: بدّل كارتًا من يدك بكارت لاعب آخر دون كشفهما.'
            : 'TAKE & GIVE: blindly exchange one of your cards with another player’s.',
        'kaabDayr' => ar
            ? 'كعب داير: اختر نمطًا واحدًا، كل اللاعبين أو ورقتان من يدك.'
            : 'KAAB DAYR: choose every player or two of your own cards.',
        'basra' => ar
            ? 'بصرة: أزل كارتًا من يدك.'
            : 'BASRA: remove one selected card from your hand.',
        _ => ar ? 'قدرة خاصة' : 'Special action',
      };

  void _tapOwn(int slot) {
    if (status == 'initial_peek') {
      if (r['yourPeekComplete'] == true) return;
      setState(() {
        selected.contains(slot)
            ? selected.remove(slot)
            : selected.length < 2
                ? selected.add(slot)
                : null;
      });
      return;
    }
    if (status == 'drawn' && myTurn) {
      setState(() => handSelection = slot);
      return;
    }
    if (status == 'power_peek' && myTurn) {
      _send('peek', {'slot': slot});
      return;
    }
    if (status == 'power_look_decision' && myTurn) {
      _send('confirm_look', {'slot': slot});
      return;
    }
    if (status == 'power_blind' && myTurn) _selectBlind(mySeat, slot);
    if (status == 'power_take_give' && myTurn) {
      setState(() => takeGiveOwnSlot = slot);
    }
    if (status == 'playing' && myTurn && basraSelectMode) {
      setState(() => basraSelectedSlot = slot);
      return;
    }
    if (status == 'power_kaab_dayr' && myTurn) {
      final key = mySeat * 100 + slot;
      if (!kaabInspectedSlots.contains(key)) {
        _send('kaab_peek', {'target': mySeat, 'slot': slot});
        kaabInspectedSlots.add(key);
      }
    }
    if (status == 'power_khud' && myTurn) {
      setState(() => handSelection = slot);
      return;
    }
    if (status == 'power_basra' && myTurn) _send('basra', {'slot': slot});
  }

  void _tapOpponent(int seat, int slot) {
    if (status == 'power_spy' && myTurn) {
      _send('spy', {'target': seat, 'slot': slot});
      return;
    }
    if (status == 'power_look_target' && myTurn) {
      _send('look_target', {'target': seat, 'slot': slot});
      return;
    }
    if (status == 'power_blind' && myTurn) _selectBlind(seat, slot);
    if (status == 'power_take_give' && myTurn && takeGiveOwnSlot != null) {
      _send('take_give',
          {'ownSlot': takeGiveOwnSlot, 'target': seat, 'slot': slot});
    }
    if (status == 'power_khud' && myTurn && handSelection != null) {
      _send('khud_transfer', {'slot': handSelection, 'target': seat});
    }
    if (status == 'power_kaab_dayr' &&
        myTurn &&
        r['kaabMode'] == 'everyPlayer') {
      final key = seat * 100 + slot;
      if (!kaabInspectedSlots.contains(key)) {
        _send('kaab_peek', {'target': seat, 'slot': slot});
        kaabInspectedSlots.add(key);
      }
    }
  }

  void _selectBlind(int seat, int slot) {
    if (firstBlind == null) {
      setState(() => firstBlind = (seat, slot));
      return;
    }
    final first = firstBlind!;
    if (first.$1 == seat) {
      _toast('Choose a card belonging to a different player.');
      return;
    }
    _send('blind_swap', {
      'targetA': first.$1,
      'slotA': first.$2,
      'targetB': seat,
      'slotB': slot
    });
    setState(() => firstBlind = null);
  }

  Widget _resultView(bool finalMatch) {
    final l = AppLocalizations.of(context)!;
    final hands = (r['roundHands'] as List? ?? const []).cast<List>();
    final raw = (r['rawScores'] as List? ?? const []);
    return _OnlineScaffold(
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Text(finalMatch ? l.matchFinished : l.roundFinished,
                      style: const TextStyle(
                          color: screwGold,
                          fontFamily: 'PlayfairDisplay',
                          fontSize: 24)),
                  Expanded(
                      child: ListView(children: [
                    for (var p = 0; p < players.length; p++)
                      Column(children: [
                        Text(
                            '${(players[p] as Map)['name']} · ${raw.length > p ? raw[p] : ''}${(r['roundAwards'] as List?)?.length == players.length ? ' → ${(r['roundAwards'] as List)[p]}' : ''} · total ${(r['matchScores'] as List)[p]}',
                            style: const TextStyle(color: screwIvory)),
                        if (hands.length > p)
                          Wrap(children: [
                            for (final card in hands[p])
                              _OnlineCard(
                                  data: Map<String, dynamic>.from(card as Map),
                                  width: 44,
                                  height: 62)
                          ])
                      ])
                  ])),
                  if ((players.firstWhereOrNull((p) =>
                              (p as Map)['id'] == widget.client.identity?['id'])
                          as Map?)?['host'] ==
                      true)
                    _bottomButton(
                        finalMatch ? 'Return to lobby' : 'Continue',
                        true,
                        () => widget.client.send(
                            {'type': 'room.continue', 'code': r['code']})),
                ]))));
  }

  Widget _bottomButton(String label, bool enabled, VoidCallback onTap) =>
      SizedBox(
          height: 43,
          child: ElevatedButton(
              onPressed: enabled ? onTap : null,
              style: ElevatedButton.styleFrom(
                  backgroundColor: screwGold, foregroundColor: screwNavy),
              child:
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)));
  @override
  void dispose() {
    unawaited(subscription?.cancel());
    hideTimer?.cancel();
    ticker?.cancel();
    super.dispose();
  }
}

class _IdentityChip extends StatelessWidget {
  const _IdentityChip({required this.identity, required this.onEdit});
  final Map<String, dynamic> identity;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.all(10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
          color: screwNavy,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: screwGoldDark)),
      child: Row(children: [
        const Icon(Icons.person, color: screwGold, size: 18),
        const SizedBox(width: 7),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              identity['displayName']?.toString() ??
                  AppLocalizations.of(context)!.guestName,
              style: const TextStyle(
                  color: screwIvory, fontWeight: FontWeight.w600)),
          Text(AppLocalizations.of(context)!.friendCodeLabel(
              '${identity['friendCode']}'),
              style: const TextStyle(color: screwMuted, fontSize: 10))
        ])),
        IconButton(
            onPressed: onEdit,
            icon: const Icon(Icons.edit, size: 17, color: screwGold))
      ]));
}

class _OnlineCard extends StatelessWidget {
  const _OnlineCard(
      {super.key,
      this.data,
      this.back = false,
      this.width = 54,
      this.height = 78,
      this.selected = false});
  final Map<String, dynamic>? data;
  final bool back, selected;
  final double width, height;
  @override
  Widget build(BuildContext context) {
    if (back || data == null)
      return Container(
        width: width,
        height: height,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
              color: selected ? screwGoldLight : screwGold,
              width: selected ? 2 : 1),
          boxShadow: selected
              ? const [BoxShadow(color: Color(0x66FFB547), blurRadius: 8)]
              : const [BoxShadow(color: Color(0x66020C08), blurRadius: 7, offset: Offset(1, 3))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Image.asset('assets/cards/png/card_back.png',
              fit: BoxFit.fill,
              errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFF450F1C),
                    alignment: Alignment.center,
                    child: const Text('SCREW',
                        style: TextStyle(color: screwGold, fontSize: 7)),
                  )),
        ),
      );
    final kind = data!['kind']?.toString();
    final value = switch (kind) {
      'minusOne' => '-1',
      'screwDriver' => '0',
      'plusTwenty' => '+20',
      'redScrew' => '25',
      'command' => switch (data!['commandName']) {
          'khud' => 'خُد',
          'lookAndSwap' => 'LOOK & SWAP',
          'takeAndGive' => 'TAKE & GIVE',
          'kaabDayr' => '360°',
          'basra' => 'BASRA',
          _ => 'ACT',
        },
      'wild' => 'WILD',
      'penalty' => '+15',
      _ => data!['value'].toString(),
    };
    final power = data!['power']?.toString();
    final symbol = switch (power) {
      'peek' => Icons.visibility_outlined,
      'spy' => Icons.manage_search,
      'khud' => Icons.send_outlined,
      'lookAndSwap' => Icons.find_replace,
      'takeAndGive' => Icons.swap_horiz,
      'kaabDayr' => Icons.groups_2_outlined,
      'basra' => Icons.delete_sweep_outlined,
      _ => Icons.auto_awesome
    };
    final label = switch (power) {
      'peek' => 'PEEK',
      'spy' => 'SPY',
      'khud' => 'خُد',
      'lookAndSwap' => 'LOOK & SWAP',
      'takeAndGive' => 'TAKE & GIVE',
      'kaabDayr' => 'KAAB DAYR',
      'basra' => 'BASRA',
      _ => ''
    };
    final drawnFace = Container(
        width: width,
        height: height,
        margin: const EdgeInsets.all(1),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: cardIvory,
            border: Border.all(color: screwGold),
            borderRadius: BorderRadius.circular(7)),
        child: Stack(children: [
          Align(
              alignment: Alignment.topLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: Text(value,
                    maxLines: 1,
                    style: TextStyle(
                        color: kind == 'penalty' ? Colors.red : screwNavy,
                        fontWeight: FontWeight.w900,
                        fontSize: width * .22)),
              )),
          Center(
              child: power == null
                  ? Icon(symbol, color: screwNavy, size: width * .42)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(symbol, color: screwNavy, size: width * .34),
                      if (width > 42)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(label,
                              maxLines: 1,
                              style: TextStyle(
                                  color: screwNavy,
                                  fontWeight: FontWeight.w800,
                                  fontSize: width * .11)),
                        )
                    ])),
          if (kind != 'command')
            Align(
                alignment: Alignment.bottomRight,
                child: Text(value,
                    style: const TextStyle(
                        color: screwNavy,
                        fontWeight: FontWeight.w800,
                        fontSize: 9)))
        ]));
    // Stitch fronts are authoritative when supplied for this identity;
    // the drawn face remains only as fallback (e.g. khud).
    final art = cardArtAsset(kind ?? '',
        (data!['value'] as num?)?.toInt() ?? 0,
        data!['commandName']?.toString());
    if (art == null) return drawnFace;
    return Container(
        width: width,
        height: height,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
            color: cardIvory,
            border: Border.all(
                color: selected ? const Color(0xFFFFB547) : screwGold,
                width: selected ? 2 : 1),
            borderRadius: BorderRadius.circular(7)),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(art,
                width: width,
                height: height,
                fit: BoxFit.fill,
                errorBuilder: (_, __, ___) => drawnFace)));
  }
}

class _OnlineTurnStrip extends StatelessWidget {
  const _OnlineTurnStrip({required this.room});
  final Map<String, dynamic> room;
  @override
  Widget build(BuildContext context) {
    final seat = room['currentSeat'];
    final people = (room['players'] as List? ?? const []).cast<Map>();
    final person =
        seat is int && seat >= 0 && seat < people.length ? people[seat] : null;
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
            color: screwNavy, borderRadius: BorderRadius.circular(8)),
        child: Text(
            'Seat ${seat is int ? seat + 1 : '—'} active · ${person?['name'] ?? ''}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: screwGoldLight, fontSize: 11)));
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(
      {required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
      height: 45,
      child: ElevatedButton.icon(
          onPressed: onTap,
          icon: Icon(icon),
          label: Text(label),
          style: ElevatedButton.styleFrom(
              backgroundColor: screwGold, foregroundColor: screwNavy)));
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
          color: screwNavy,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: screwGoldDark)),
      child:
          Text(text, style: const TextStyle(color: screwMuted, fontSize: 11)));
}

Future<void> _showOnlineSoundSettings(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context)!;
      final audio = ScrewAudio.instance;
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
                  Slider(
                    value: audio.volume,
                    min: 0,
                    max: 1,
                    onChanged: (value) => audio.volume = value,
                  ),
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(l.close,
                          style: const TextStyle(color: screwGoldLight)))
                ],
              ));
    });

class _OnlineScaffold extends StatelessWidget {
  const _OnlineScaffold({required this.child});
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

InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: screwMuted),
    counterStyle: const TextStyle(color: screwMuted),
    filled: true,
    fillColor: screwNavy,
    border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: screwGoldDark)));

extension<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final value in this) {
      if (test(value)) return value;
    }
    return null;
  }
}

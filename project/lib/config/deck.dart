enum CardKind {
  numeral,
  minusOne,
  screwDriver,
  plusTwenty,
  redScrew,
  command,
  wild,
  penalty
}

enum Emblem { sunBurst, crescentMoon, laurelLeaf, crownDiamond, none }

enum CardColor { green, red, neutral }

/// The physical box confirms identities and point values, but not all copy
/// counts. `deckComposition` below is a clearly marked provisional distribution
/// totaling 60; do not call it an authentic inventory until every quantity is
/// confirmed from the box insert/card list.
class GameCard {
  const GameCard({
    required this.id,
    required this.kind,
    required this.value,
    required this.emblem,
    this.cardColor = CardColor.neutral,
    this.commandName,
  });
  final String id;
  final CardKind kind;
  final int value;
  final Emblem emblem;
  final CardColor cardColor;
  final String? commandName;
  bool get hasPower =>
      kind == CardKind.command ||
      (kind == CardKind.numeral && value >= 7 && value <= 10);
  @override
  bool operator ==(Object other) => other is GameCard && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

const List<Emblem> emblems = [
  Emblem.sunBurst,
  Emblem.crescentMoon,
  Emblem.laurelLeaf,
  Emblem.crownDiamond
];

/// Verified identities/values/powers and unverified multiplicities kept
/// separate intentionally. Quantity sum currently 60 is a placeholder layout.
const Map<String, int> unverifiedCardQuantities = {
  'numeral-1': 4,
  'numeral-2': 4,
  'numeral-3': 5,
  'numeral-4': 5,
  'numeral-5': 5,
  'numeral-6': 5,
  'numeral-7': 5,
  'numeral-8': 5,
  'numeral-9': 4,
  'numeral-10': 4,
  'minus-one': 1,
  'screw-driver': 1,
  'plus-twenty': 1,
  'red-screw': 1,
  'take-and-give': 3,
  'kaab-dayr': 3,
  'basra': 2,
  'khud': 1,
  'look-and-swap': 1,
};

/// Temporary, unverified round score assigned to command cards because no
/// physical score/face value was confirmed for them.
const int unverifiedCommandScore = 10;
const int configuredDeckSize = 60;

List<GameCard> get deck => List.unmodifiable([
      for (var value = 1; value <= 10; value++)
        for (var copy = 1;
            copy <= (unverifiedCardQuantities['numeral-$value'] ?? 0);
            copy++)
          GameCard(
            id: 'number-$value-$copy',
            kind: CardKind.numeral,
            value: value,
            emblem: emblems[(value + copy) % emblems.length],
            cardColor: CardColor.neutral,
          ),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['minus-one'] ?? 0);
          copy++)
        GameCard(
            id: 'minus-one-$copy',
            kind: CardKind.minusOne,
            value: -1,
            emblem: Emblem.none,
            cardColor: CardColor.green),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['screw-driver'] ?? 0);
          copy++)
        GameCard(
            id: 'screw-driver-$copy',
            kind: CardKind.screwDriver,
            value: 0,
            emblem: Emblem.none,
            cardColor: CardColor.green),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['plus-twenty'] ?? 0);
          copy++)
        GameCard(
            id: 'plus-twenty-$copy',
            kind: CardKind.plusTwenty,
            value: 20,
            emblem: Emblem.none,
            cardColor: CardColor.red),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['red-screw'] ?? 0);
          copy++)
        GameCard(
            id: 'red-screw-$copy',
            kind: CardKind.redScrew,
            value: 25,
            emblem: Emblem.none,
            cardColor: CardColor.red),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['take-and-give'] ?? 0);
          copy++)
        GameCard(
            id: 'command-take-give-$copy',
            kind: CardKind.command,
            value: unverifiedCommandScore,
            emblem: Emblem.none,
            commandName: 'takeAndGive'),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['kaab-dayr'] ?? 0);
          copy++)
        GameCard(
            id: 'command-kaab-dayr-$copy',
            kind: CardKind.command,
            value: unverifiedCommandScore,
            emblem: Emblem.none,
            commandName: 'kaabDayr'),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['basra'] ?? 0);
          copy++)
        GameCard(
            id: 'command-basra-$copy',
            kind: CardKind.command,
            value: unverifiedCommandScore,
            emblem: Emblem.none,
            commandName: 'basra'),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['khud'] ?? 0);
          copy++)
        GameCard(
            id: 'command-khud-$copy',
            kind: CardKind.command,
            value: unverifiedCommandScore,
            emblem: Emblem.none,
            commandName: 'khud'),
      for (var copy = 1;
          copy <= (unverifiedCardQuantities['look-and-swap'] ?? 0);
          copy++)
        GameCard(
            id: 'command-look-and-swap-$copy',
            kind: CardKind.command,
            value: unverifiedCommandScore,
            emblem: Emblem.none,
            commandName: 'lookAndSwap'),
    ]);

/// Maps a card identity to its Stitch front artwork under
/// `assets/cards/png/` (560x800 PNGs from the luxury card-game kit).
/// Returns null when the kit supplies no individual front for the identity
/// (khud, wild, penalty, unknown values); callers then fall back to the
/// drawn face for that card only. Numerals 7/8 are the peek cards and
/// 9/10 the spy cards, matching [powerFor].
String? cardArtAsset(String kind, int value, String? commandName) {
  return switch (kind) {
    'numeral' => switch (value) {
        1 => 'assets/cards/png/number_1.png',
        2 => 'assets/cards/png/number_2.png',
        3 => 'assets/cards/png/number_3.png',
        4 => 'assets/cards/png/number_4.png',
        5 => 'assets/cards/png/number_5.png',
        6 => 'assets/cards/png/number_6.png',
        7 => 'assets/cards/png/peek_7.png',
        8 => 'assets/cards/png/peek_8.png',
        9 => 'assets/cards/png/spy_9.png',
        10 => 'assets/cards/png/spy_10.png',
        _ => null,
      },
    'minusOne' => 'assets/cards/png/score_minus_1.png',
    'screwDriver' => 'assets/cards/png/screw_driver_0.png',
    'plusTwenty' => 'assets/cards/png/score_plus_20.png',
    'redScrew' => 'assets/cards/png/red_screw_25.png',
    'command' => switch (commandName) {
        'takeAndGive' => 'assets/cards/png/take_and_give.png',
        'kaabDayr' => 'assets/cards/png/kaab_dayr.png',
        'basra' => 'assets/cards/png/basra.png',
        'lookAndSwap' => 'assets/cards/png/look_and_swap.png',
        // khud: no individual Stitch front was supplied in the kit.
        _ => null,
      },
    _ => null,
  };
}

/// [cardArtAsset] for a typed [GameCard] (local engine/controller cards).
String? cardArtFor(GameCard card) =>
    cardArtAsset(card.kind.name, card.value, card.commandName);

/// The one universal card back used by every screen/widget in the app.
const String kCardBackAsset = 'assets/cards/png/card_back.png';

/// Every card image the app can display, for precaching at startup so the
/// first table render never waits on per-card asset decode. The decoded
/// images are then reused from Flutter's image cache at full quality.
const List<String> allCardArtAssets = [
  kCardBackAsset,
  'assets/cards/png/number_1.png',
  'assets/cards/png/number_2.png',
  'assets/cards/png/number_3.png',
  'assets/cards/png/number_4.png',
  'assets/cards/png/number_5.png',
  'assets/cards/png/number_6.png',
  'assets/cards/png/peek_7.png',
  'assets/cards/png/peek_8.png',
  'assets/cards/png/spy_9.png',
  'assets/cards/png/spy_10.png',
  'assets/cards/png/take_and_give.png',
  'assets/cards/png/kaab_dayr.png',
  'assets/cards/png/basra.png',
  'assets/cards/png/look_and_swap.png',
  'assets/cards/png/score_minus_1.png',
  'assets/cards/png/screw_driver_0.png',
  'assets/cards/png/score_plus_20.png',
  'assets/cards/png/red_screw_25.png',
];

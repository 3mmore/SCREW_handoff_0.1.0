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

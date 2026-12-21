import 'deck.dart';

enum Power { peek, spy, lookAndSwap, takeAndGive, kaabDayr, basra, khud }

Power? powerFor(GameCard card) {
  if (card.kind == CardKind.numeral) {
    return switch (card.value) {
      7 || 8 => Power.peek,
      9 || 10 => Power.spy,
      _ => null,
    };
  }
  if (card.kind != CardKind.command) return null;
  return switch (card.commandName) {
    'khud' => Power.khud,
    'lookAndSwap' => Power.lookAndSwap,
    'takeAndGive' => Power.takeAndGive,
    'kaabDayr' => Power.kaabDayr,
    'basra' => Power.basra,
    _ => null,
  };
}

import '../config/deck.dart';

class OpponentView {
  const OpponentView({required this.playerId, required this.cardCount, required this.positions});
  final String playerId;
  final int cardCount;
  final List<int> positions;
}

class PlayerView {
  const PlayerView({required this.playerId, required this.ownKnownCards, required this.discardTop,
    required this.deckCount, required this.opponents, required this.scores,
    required this.currentPlayerId, required this.roundNumber});
  final String playerId;
  final List<GameCard?> ownKnownCards;
  final GameCard? discardTop;
  final int deckCount;
  final List<OpponentView> opponents;
  final List<int> scores;
  final String currentPlayerId;
  final int roundNumber;
}

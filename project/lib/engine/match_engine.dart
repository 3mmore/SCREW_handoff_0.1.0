import '../config/rules.dart';
import 'game_engine.dart';

class MatchStanding {
  const MatchStanding(
      {required this.playerId, required this.score, required this.rank});
  final String playerId;
  final int score;
  final int rank;
}

/// Match-level scorekeeper. Lower cumulative points rank higher; ties share rank.
class MatchEngine {
  MatchEngine(
      {required int seed, required this.playerIds, int rounds = defaultRounds})
      : rounds = _validateRounds(rounds),
        scores = List<int>.filled(playerIds.length, 0),
        game = GameEngine(seed: seed, playerIds: playerIds),
        _seed = seed;
  final int rounds;
  final List<String> playerIds;

  Map<String, Object?> toJson() => {
        'rounds': rounds,
        'playerIds': playerIds,
        'scores': scores,
        'completedRounds': _completedRounds,
        'seed': _seed,
        'game': game.toJson(),
      };

  factory MatchEngine.fromJson(Map<String, dynamic> json) {
    final match = MatchEngine(
      seed: json['seed'] as int,
      playerIds: (json['playerIds'] as List).cast<String>(),
      rounds: json['rounds'] as int,
    );
    final restoredScores = (json['scores'] as List).cast<int>();
    if (restoredScores.length != match.scores.length) {
      throw FormatException('Match snapshot player score count mismatch');
    }
    for (var i = 0; i < restoredScores.length; i++) {
      match.scores[i] = restoredScores[i];
    }
    match._completedRounds = json['completedRounds'] as int;
    match._seed = json['seed'] as int;
    match.game =
        GameEngine.fromJson(Map<String, dynamic>.from(json['game'] as Map));
    return match;
  }
  final List<int> scores;
  GameEngine game;
  int _seed;
  int _completedRounds = 0;
  int get completedRounds => _completedRounds;
  bool get complete => _completedRounds >= rounds;

  static int _validateRounds(int value) {
    if (!roundChoices.contains(value))
      throw ArgumentError.value(value, 'rounds', 'Must be 3, 5, 7, or 10');
    return value;
  }

  void recordRound() {
    if (!game.roundComplete) throw StateError('Round is not complete');
    if (complete) throw StateError('Match is already complete');
    final awards = game.scoreRound();
    for (var i = 0; i < scores.length; i++) {
      scores[i] += awards[i];
    }
    _completedRounds++;
    if (!complete) {
      _seed = (_seed * 1664525 + 1013904223) & 0x7fffffff;
      game.startNextRound();
    }
  }

  List<MatchStanding> get ranking {
    if (!complete) throw StateError('Match is not complete');
    final order = List<int>.generate(playerIds.length, (i) => i)
      ..sort((a, b) => scores[a].compareTo(scores[b]));
    var rank = 0;
    int? prior;
    return [
      for (var pos = 0; pos < order.length; pos++)
        (() {
          final i = order[pos];
          if (prior != scores[i]) rank = pos + 1;
          prior = scores[i];
          return MatchStanding(
              playerId: playerIds[i], score: scores[i], rank: rank);
        })()
    ];
  }

  int get seedForNextRound => _seed;
}

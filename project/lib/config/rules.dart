const List<int> roundChoices = [3, 5, 7, 10];
const int defaultRounds = 5;
const Duration peekDuration = Duration(seconds: 3);
const Duration botThinkMin = Duration(milliseconds: 600);
const Duration botThinkMax = Duration(milliseconds: 1200);
const Duration reconnectGrace = Duration(seconds: 60);
enum TurnTimer { off, seconds30, seconds60 }

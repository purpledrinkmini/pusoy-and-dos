import 'card_model.dart';

enum GameType {
  pusoyDos(
    title: 'Pusoy Dos',
    subtitle: 'Shed all 13 cards first • Customizable hand & suit rules',
  ),
  pusoy(
    title: 'Pusoy',
    subtitle: '13-Card Chinese Poker • Front (3), Mid (5), Back (5)',
  );

  const GameType({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

enum PlayMode {
  vsCpu(title: '1P vs CPU', subtitle: 'Solo match against smart AI'),
  passAndPlay(
    title: 'Pass & Play',
    subtitle: 'Up to 4 players on one device with privacy screen',
  );

  const PlayMode({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}

/// Configurable rule toggles for Pusoy Dos.
class PusoyDosRules {
  const PusoyDosRules({
    this.allowThreeOfAKind = false,
    this.reverseSuitOrder = false,
    this.highlightLowCards = true,
  });

  /// When true, 3-card Three of a Kind (Trips) is playable alongside Single, Pair, Two Pair, and 5-Card hands.
  final bool allowThreeOfAKind;

  /// When false (default): Spades (♠) > Hearts (♥) > Clubs (♣) > Diamonds (♦).
  /// When true (reversed): Diamonds (♦) > Clubs (♣) > Hearts (♥) > Spades (♠).
  final bool reverseSuitOrder;

  /// When true, prominently highlights players who have 3 cards or fewer remaining.
  final bool highlightLowCards;

  int suitStrength(Suit suit) =>
      reverseSuitOrder ? (3 - suit.strength) : suit.strength;

  List<Suit> get suitsHighestToLowest => reverseSuitOrder
      ? Suit.highestToLowest.reversed.toList()
      : Suit.highestToLowest;

  int cardPower(PlayingCard card) =>
      card.rank.pusoyDosValue * 4 + suitStrength(card.suit);

  PlayingCard get lowestPossibleCard => PlayingCard(
        rank: Rank.three,
        suit: reverseSuitOrder ? Suit.spades : Suit.diamonds,
      );

  PlayingCard get highestPossibleCard => PlayingCard(
        rank: Rank.two,
        suit: reverseSuitOrder ? Suit.diamonds : Suit.spades,
      );

  int compareCardsByRank(PlayingCard a, PlayingCard b) =>
      cardPower(a).compareTo(cardPower(b));

  int compareCardsBySuit(PlayingCard a, PlayingCard b) {
    final suitCmp = suitStrength(b.suit).compareTo(suitStrength(a.suit));
    if (suitCmp != 0) return suitCmp;
    return a.rank.pusoyDosValue.compareTo(b.rank.pusoyDosValue);
  }

  String get playableHandsSummary => allowThreeOfAKind
      ? 'Single, Pair, 3-of-a-Kind, 2-Pair, or 5-Card'
      : 'Single, Pair, 2-Pair, or 5-Card';

  PusoyDosRules copyWith({
    bool? allowThreeOfAKind,
    bool? reverseSuitOrder,
    bool? highlightLowCards,
  }) {
    return PusoyDosRules(
      allowThreeOfAKind: allowThreeOfAKind ?? this.allowThreeOfAKind,
      reverseSuitOrder: reverseSuitOrder ?? this.reverseSuitOrder,
      highlightLowCards: highlightLowCards ?? this.highlightLowCards,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PusoyDosRules &&
          allowThreeOfAKind == other.allowThreeOfAKind &&
          reverseSuitOrder == other.reverseSuitOrder &&
          highlightLowCards == other.highlightLowCards;

  @override
  int get hashCode =>
      Object.hash(allowThreeOfAKind, reverseSuitOrder, highlightLowCards);
}

class PlayerConfig {
  const PlayerConfig({
    required this.id,
    required this.name,
    required this.isCpu,
  });

  final int id;
  final String name;
  final bool isCpu;

  PlayerConfig copyWith({String? name, bool? isCpu}) => PlayerConfig(
        id: id,
        name: name ?? this.name,
        isCpu: isCpu ?? this.isCpu,
      );
}

class GameConfig {
  const GameConfig({
    required this.gameType,
    required this.playMode,
    required this.players,
    this.fourColorDeck = true,
    this.pusoyDosRules = const PusoyDosRules(),
    this.pusoyTotalRounds = 3,
  });

  final GameType gameType;
  final PlayMode playMode;
  final List<PlayerConfig> players;
  final bool fourColorDeck;
  final PusoyDosRules pusoyDosRules;

  /// Number of Pusoy rounds per match before restarting scores (0 = Endless).
  final int pusoyTotalRounds;

  int get humanCount => players.where((p) => !p.isCpu).length;
  bool get needsPrivacyShield => humanCount > 1;
}

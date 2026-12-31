import 'dart:math';

/// Suit ranking from highest to lowest:
/// Spades (♠) > Hearts (♥) > Clubs (♣) > Diamonds (♦)
enum Suit {
  diamonds(strength: 0, symbol: '♦', name: 'Diamonds', isRedClassic: true),
  clubs(strength: 1, symbol: '♣', name: 'Clubs', isRedClassic: false),
  hearts(strength: 2, symbol: '♥', name: 'Hearts', isRedClassic: true),
  spades(strength: 3, symbol: '♠', name: 'Spades', isRedClassic: false);

  const Suit({
    required this.strength,
    required this.symbol,
    required this.name,
    required this.isRedClassic,
  });

  /// Numeric strength: Diamonds=0, Clubs=1, Hearts=2, Spades=3.
  final int strength;
  final String symbol;
  final String name;
  final bool isRedClassic;

  /// Top-to-bottom ordered suits: Spades, Hearts, Clubs, Diamonds.
  static const List<Suit> highestToLowest = [
    Suit.spades,
    Suit.hearts,
    Suit.clubs,
    Suit.diamonds,
  ];
}

enum Rank {
  two(label: '2', pusoyDosValue: 12, pusoyValue: 0, name: '2'),
  three(label: '3', pusoyDosValue: 0, pusoyValue: 1, name: '3'),
  four(label: '4', pusoyDosValue: 1, pusoyValue: 2, name: '4'),
  five(label: '5', pusoyDosValue: 2, pusoyValue: 3, name: '5'),
  six(label: '6', pusoyDosValue: 3, pusoyValue: 4, name: '6'),
  seven(label: '7', pusoyDosValue: 4, pusoyValue: 5, name: '7'),
  eight(label: '8', pusoyDosValue: 5, pusoyValue: 6, name: '8'),
  nine(label: '9', pusoyDosValue: 6, pusoyValue: 7, name: '9'),
  ten(label: '10', pusoyDosValue: 7, pusoyValue: 8, name: '10'),
  jack(label: 'J', pusoyDosValue: 8, pusoyValue: 9, name: 'J'),
  queen(label: 'Q', pusoyDosValue: 9, pusoyValue: 10, name: 'Q'),
  king(label: 'K', pusoyDosValue: 10, pusoyValue: 11, name: 'K'),
  ace(label: 'A', pusoyDosValue: 11, pusoyValue: 12, name: 'A');

  const Rank({
    required this.label,
    required this.pusoyDosValue,
    required this.pusoyValue,
    required this.name,
  });

  final String label;

  /// Pusoy Dos ordering: 3 (0) < 4 < ... < K (10) < A (11) < 2 (12).
  final int pusoyDosValue;

  /// Standard Poker / Pusoy ordering: 2 (0) < 3 < ... < K (11) < A (12).
  final int pusoyValue;

  final String name;

  String get pluralLabel => label == '6' ? '6s' : '${label}s';
}

class PlayingCard {
  const PlayingCard({required this.rank, required this.suit});

  final Rank rank;
  final Suit suit;

  String get id => '${rank.label}${suit.symbol}';
  String get shortLabel => '${rank.label}${suit.symbol}';

  /// Unique power index for Pusoy Dos: 0 (3♦) up to 51 (2♠).
  int get pusoyDosPower => rank.pusoyDosValue * 4 + suit.strength;

  /// Unique power index for Pusoy (Chinese Poker): 0 (2♦) up to 51 (A♠).
  int get pusoyPower => rank.pusoyValue * 4 + suit.strength;

  static int comparePusoyDos(PlayingCard a, PlayingCard b) =>
      a.pusoyDosPower.compareTo(b.pusoyDosPower);

  static int comparePusoy(PlayingCard a, PlayingCard b) =>
      a.pusoyPower.compareTo(b.pusoyPower);

  static int compareBySuitThenPusoyDos(PlayingCard a, PlayingCard b) {
    final suitCmp = b.suit.strength.compareTo(a.suit.strength);
    if (suitCmp != 0) return suitCmp;
    return a.rank.pusoyDosValue.compareTo(b.rank.pusoyDosValue);
  }

  static int compareBySuitThenPusoy(PlayingCard a, PlayingCard b) {
    final suitCmp = b.suit.strength.compareTo(a.suit.strength);
    if (suitCmp != 0) return suitCmp;
    return a.rank.pusoyValue.compareTo(b.rank.pusoyValue);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayingCard && rank == other.rank && suit == other.suit;

  @override
  int get hashCode => Object.hash(rank, suit);

  @override
  String toString() => shortLabel;
}

class Deck {
  static List<PlayingCard> standard52() {
    final cards = <PlayingCard>[];
    for (final suit in Suit.values) {
      for (final rank in Rank.values) {
        cards.add(PlayingCard(rank: rank, suit: suit));
      }
    }
    return cards;
  }

  static List<PlayingCard> shuffled([Random? rng]) {
    final cards = standard52();
    cards.shuffle(rng ?? Random());
    return cards;
  }
}

/// Lexicographic comparison for integer comparison keys.
int compareKeys(List<int> a, List<int> b) {
  final len = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < len; i++) {
    if (a[i] != b[i]) return a[i].compareTo(b[i]);
  }
  return a.length.compareTo(b.length);
}

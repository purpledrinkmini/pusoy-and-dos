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
    this.allowTwoPair = true,
    this.reverseSuitOrder = false,
    this.highlightLowCards = true,
  });

  /// When true, 3-card Three of a Kind (Trips) is playable.
  final bool allowThreeOfAKind;

  /// When true, 4-card Two Pair (two distinct pairs) is playable.
  final bool allowTwoPair;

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

  String get playableHandsSummary {
    final parts = <String>['Single', 'Pair'];
    if (allowThreeOfAKind) parts.add('3-of-a-Kind');
    if (allowTwoPair) parts.add('2-Pair');
    parts.add('5-Card');
    if (parts.length == 2) return parts.join(' or ');
    return '${parts.sublist(0, parts.length - 1).join(', ')}, or ${parts.last}';
  }

  String get playableHandsBullet {
    final parts = <String>['Single', 'Pair'];
    if (allowThreeOfAKind) parts.add('3-Kind');
    if (allowTwoPair) parts.add('2-Pair');
    parts.add('5-Card');
    return parts.join(' • ');
  }

  PusoyDosRules copyWith({
    bool? allowThreeOfAKind,
    bool? allowTwoPair,
    bool? reverseSuitOrder,
    bool? highlightLowCards,
  }) {
    return PusoyDosRules(
      allowThreeOfAKind: allowThreeOfAKind ?? this.allowThreeOfAKind,
      allowTwoPair: allowTwoPair ?? this.allowTwoPair,
      reverseSuitOrder: reverseSuitOrder ?? this.reverseSuitOrder,
      highlightLowCards: highlightLowCards ?? this.highlightLowCards,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PusoyDosRules &&
          allowThreeOfAKind == other.allowThreeOfAKind &&
          allowTwoPair == other.allowTwoPair &&
          reverseSuitOrder == other.reverseSuitOrder &&
          highlightLowCards == other.highlightLowCards;

  @override
  int get hashCode => Object.hash(
        allowThreeOfAKind,
        allowTwoPair,
        reverseSuitOrder,
        highlightLowCards,
      );
}

/// Configurable rule toggles for Pusoy (13-Card Chinese Poker).
class PusoyRules {
  const PusoyRules({
    this.enableScoopBonus = true,
    this.enableNaturals = true,
    this.enableRoyalties = true,
  });

  /// +3 bonus for winning all 3 rows vs an opponent (and -3 extra on Foul).
  final bool enableScoopBonus;

  /// Special 13-card Naturals (Dragon +13, Six Pairs +3, Three Flushes +3).
  final bool enableNaturals;

  /// Special row hand bonuses (Front Trips, Mid Full House/Quads/SF, Back Quads/SF).
  final bool enableRoyalties;

  bool get anyBonusEnabled =>
      enableScoopBonus || enableNaturals || enableRoyalties;

  bool get allBonusesEnabled =>
      enableScoopBonus && enableNaturals && enableRoyalties;

  String get shortSummary {
    if (!anyBonusEnabled) return 'Bonuses: OFF (Pure 1 pt/row)';
    if (allBonusesEnabled) return 'Bonuses: ON (Scoops • Naturals • Royalties)';
    final active = <String>[
      if (enableScoopBonus) 'Scoops',
      if (enableNaturals) 'Naturals',
      if (enableRoyalties) 'Royalties',
    ];
    return 'Bonuses: ${active.join(' • ')}';
  }

  PusoyRules copyWith({
    bool? enableScoopBonus,
    bool? enableNaturals,
    bool? enableRoyalties,
  }) {
    return PusoyRules(
      enableScoopBonus: enableScoopBonus ?? this.enableScoopBonus,
      enableNaturals: enableNaturals ?? this.enableNaturals,
      enableRoyalties: enableRoyalties ?? this.enableRoyalties,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PusoyRules &&
          enableScoopBonus == other.enableScoopBonus &&
          enableNaturals == other.enableNaturals &&
          enableRoyalties == other.enableRoyalties;

  @override
  int get hashCode =>
      Object.hash(enableScoopBonus, enableNaturals, enableRoyalties);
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
    this.pusoyRules = const PusoyRules(),
    this.pusoyTotalRounds = 3,
  });

  final GameType gameType;
  final PlayMode playMode;
  final List<PlayerConfig> players;
  final bool fourColorDeck;
  final PusoyDosRules pusoyDosRules;
  final PusoyRules pusoyRules;

  /// Number of Pusoy rounds per match before restarting scores (0 = Endless).
  final int pusoyTotalRounds;

  int get humanCount => players.where((p) => !p.isCpu).length;
  bool get needsPrivacyShield => humanCount > 1;
}

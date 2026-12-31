import '../models/card_model.dart';
import '../models/game_config.dart';

/// Playable hand types in Pusoy Dos.
/// Three of a Kind (3-card) and Two Pair (4-card) are controlled by [PusoyDosRules].
enum PusoyDosHandType {
  single(cardCount: 1, displayName: 'SINGLE'),
  pair(cardCount: 2, displayName: 'PAIR'),
  threeOfAKind(cardCount: 3, displayName: 'THREE OF A KIND'),
  twoPair(cardCount: 4, displayName: 'TWO PAIR'),
  fiveCard(cardCount: 5, displayName: '5-CARD HAND');

  const PusoyDosHandType({
    required this.cardCount,
    required this.displayName,
  });

  final int cardCount;
  final String displayName;
}

enum FiveCardCategory {
  straight(tier: 0, label: 'STRAIGHT'),
  flush(tier: 1, label: 'FLUSH'),
  fullHouse(tier: 2, label: 'FULL HOUSE'),
  fourOfAKind(tier: 3, label: 'FOUR OF A KIND'),
  straightFlush(tier: 4, label: 'STRAIGHT FLUSH');

  const FiveCardCategory({required this.tier, required this.label});

  final int tier;
  final String label;
}

class PusoyDosHand {
  const PusoyDosHand({
    required this.type,
    required this.cards,
    required this.comparisonKey,
    required this.title,
    required this.subtitle,
    this.fiveCardCategory,
  });

  final PusoyDosHandType type;
  final FiveCardCategory? fiveCardCategory;
  final List<PlayingCard> cards;
  final List<int> comparisonKey;
  final String title;
  final String subtitle;

  bool beats(PusoyDosHand other) {
    if (type != other.type) return false;
    return compareKeys(comparisonKey, other.comparisonKey) > 0;
  }

  int compareTo(PusoyDosHand other) {
    if (type != other.type) {
      return type.cardCount.compareTo(other.type.cardCount);
    }
    return compareKeys(comparisonKey, other.comparisonKey);
  }
}

class SelectionValidation {
  const SelectionValidation({
    required this.isValid,
    required this.message,
    this.hand,
  });

  final bool isValid;
  final String message;
  final PusoyDosHand? hand;
}

class PusoyDosEvaluator {
  /// Evaluates whether [cards] forms a legal Pusoy Dos hand under [rules].
  /// - Single (1), Pair (2), optional Three of a Kind (3), optional Two Pair (4):
  ///   use Pusoy Dos rank order (2 > A > K > ... > 3).
  /// - 5-Card Hands (5): 2s revert to standard poker value (A > K > ... > 3 > 2),
  ///   and Flushes rank by highest card descending (not suit order).
  static PusoyDosHand? evaluate(
    List<PlayingCard> cards, {
    PusoyDosRules rules = const PusoyDosRules(),
  }) {
    if (cards.isEmpty) return null;

    // Ensure no duplicate cards
    if (cards.toSet().length != cards.length) return null;

    switch (cards.length) {
      case 1:
        return _evaluateSingle(cards.first, rules);
      case 2:
        return _evaluatePair(cards, rules);
      case 3:
        if (!rules.allowThreeOfAKind) return null;
        return _evaluateThreeOfAKind(cards, rules);
      case 4:
        if (!rules.allowTwoPair) return null;
        return _evaluateTwoPair(cards, rules);
      case 5:
        return _evaluateFiveCard(cards, rules);
      default:
        return null;
    }
  }

  static SelectionValidation validateSelection({
    required List<PlayingCard> selected,
    required PusoyDosHand? tableHand,
    required PlayingCard? requiredCard,
    PusoyDosRules rules = const PusoyDosRules(),
  }) {
    if (selected.isEmpty) {
      if (requiredCard != null) {
        return SelectionValidation(
          isValid: false,
          message: 'Opening turn: include ${requiredCard.shortLabel} in your play',
        );
      }
      if (tableHand == null) {
        return SelectionValidation(
          isValid: false,
          message: 'Free Lead: select ${rules.playableHandsSummary}',
        );
      }
      return SelectionValidation(
        isValid: false,
        message: 'Select a ${tableHand.type.displayName} to beat ${tableHand.subtitle}',
      );
    }

    if (selected.length == 3 && !rules.allowThreeOfAKind) {
      return SelectionValidation(
        isValid: false,
        message: '3-card hands disabled in Rules (${rules.playableHandsSummary} only)',
      );
    }

    if (selected.length == 4 && !rules.allowTwoPair) {
      return SelectionValidation(
        isValid: false,
        message: 'Two Pair hands disabled in Rules (${rules.playableHandsSummary} only)',
      );
    }

    final hand = evaluate(selected, rules: rules);
    if (hand == null) {
      if (selected.length == 2) {
        return const SelectionValidation(
          isValid: false,
          message: '2 cards must be a matching Pair',
        );
      }
      if (selected.length == 3) {
        return const SelectionValidation(
          isValid: false,
          message: '3 cards must be Three of a Kind (same rank)',
        );
      }
      if (selected.length == 4) {
        return const SelectionValidation(
          isValid: false,
          message: '4 cards must be Two distinct Pairs (Quads need 5 cards)',
        );
      }
      if (selected.length == 5) {
        return const SelectionValidation(
          isValid: false,
          message: 'Invalid 5-card hand (Straight, Flush, Full House, Quads, or SF)',
        );
      }
      return SelectionValidation(
        isValid: false,
        message: 'Only ${rules.playableHandsSummary} hands are playable',
      );
    }

    if (requiredCard != null && !selected.contains(requiredCard)) {
      return SelectionValidation(
        isValid: false,
        message: 'Opening play must contain ${requiredCard.shortLabel}',
        hand: hand,
      );
    }

    if (tableHand != null) {
      if (hand.type != tableHand.type) {
        return SelectionValidation(
          isValid: false,
          message: 'Must play a ${tableHand.type.displayName} (not ${hand.title})',
          hand: hand,
        );
      }
      if (!hand.beats(tableHand)) {
        return SelectionValidation(
          isValid: false,
          message: '${hand.subtitle} does not beat ${tableHand.subtitle}',
          hand: hand,
        );
      }
      return SelectionValidation(
        isValid: true,
        message: '${hand.title}: ${hand.subtitle} — BEATS TABLE!',
        hand: hand,
      );
    }

    return SelectionValidation(
      isValid: true,
      message: 'Ready to play ${hand.title}: ${hand.subtitle}',
      hand: hand,
    );
  }

  static PusoyDosHand _evaluateSingle(PlayingCard card, PusoyDosRules rules) {
    return PusoyDosHand(
      type: PusoyDosHandType.single,
      cards: [card],
      comparisonKey: [card.rank.pusoyDosValue, rules.suitStrength(card.suit)],
      title: 'SINGLE',
      subtitle: card.shortLabel,
    );
  }

  static PusoyDosHand? _evaluatePair(
    List<PlayingCard> cards,
    PusoyDosRules rules,
  ) {
    if (cards[0].rank != cards[1].rank) return null;
    final sorted = List<PlayingCard>.from(cards)
      ..sort((a, b) =>
          rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
    final highCard = sorted.first;
    return PusoyDosHand(
      type: PusoyDosHandType.pair,
      cards: sorted,
      comparisonKey: [
        highCard.rank.pusoyDosValue,
        rules.suitStrength(highCard.suit),
      ],
      title: 'PAIR',
      subtitle: 'Pair of ${highCard.rank.pluralLabel} (${highCard.shortLabel} high)',
    );
  }

  static PusoyDosHand? _evaluateThreeOfAKind(
    List<PlayingCard> cards,
    PusoyDosRules rules,
  ) {
    if (cards[0].rank != cards[1].rank || cards[1].rank != cards[2].rank) {
      return null;
    }
    final sorted = List<PlayingCard>.from(cards)
      ..sort((a, b) =>
          rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
    final highCard = sorted.first;
    return PusoyDosHand(
      type: PusoyDosHandType.threeOfAKind,
      cards: sorted,
      comparisonKey: [
        highCard.rank.pusoyDosValue,
        rules.suitStrength(highCard.suit),
      ],
      title: 'THREE OF A KIND',
      subtitle: 'Triple ${highCard.rank.pluralLabel}',
    );
  }

  static PusoyDosHand? _evaluateTwoPair(
    List<PlayingCard> cards,
    PusoyDosRules rules,
  ) {
    final grouped = <Rank, List<PlayingCard>>{};
    for (final c in cards) {
      grouped.putIfAbsent(c.rank, () => []).add(c);
    }
    // Must be strictly TWO distinct pairs (not 4-of-a-kind)
    if (grouped.length != 2) return null;
    if (grouped.values.any((list) => list.length != 2)) return null;

    final ranks = grouped.keys.toList()
      ..sort((a, b) => b.pusoyDosValue.compareTo(a.pusoyDosValue));
    final highRank = ranks[0];
    final lowRank = ranks[1];

    final highPair = grouped[highRank]!
      ..sort((a, b) =>
          rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
    final lowPair = grouped[lowRank]!
      ..sort((a, b) =>
          rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));

    final orderedCards = [...highPair, ...lowPair];
    final topCard = highPair.first;

    return PusoyDosHand(
      type: PusoyDosHandType.twoPair,
      cards: orderedCards,
      comparisonKey: [
        highRank.pusoyDosValue,
        lowRank.pusoyDosValue,
        rules.suitStrength(topCard.suit),
      ],
      title: 'TWO PAIR',
      subtitle:
          '${highRank.pluralLabel} & ${lowRank.pluralLabel} (${topCard.shortLabel} high)',
    );
  }

  /// Evaluates 5-card hands using standard poker rank order (A > K > ... > 3 > 2),
  /// where 2s lose their Pusoy Dos bonus power, and Flushes compare highest card first.
  static PusoyDosHand? _evaluateFiveCard(
    List<PlayingCard> cards,
    PusoyDosRules rules,
  ) {
    final grouped = <Rank, List<PlayingCard>>{};
    for (final c in cards) {
      grouped.putIfAbsent(c.rank, () => []).add(c);
    }

    final isFlush = cards.every((c) => c.suit == cards.first.suit);
    final straightHigh = _standardStraightHigh(cards);
    final isStraight = straightHigh != null;

    // 1. Straight Flush (Tier 4) — standard poker straight order (10-J-Q-K-A top, A-2-3-4-5 lowest)
    if (isStraight && isFlush) {
      final sorted = _sortStraightDisplay(cards);
      final topCard = sorted.last;
      final isRoyal = straightHigh == Rank.ace.pusoyValue;
      return PusoyDosHand(
        type: PusoyDosHandType.fiveCard,
        fiveCardCategory: FiveCardCategory.straightFlush,
        cards: sorted,
        comparisonKey: [
          FiveCardCategory.straightFlush.tier,
          straightHigh,
          rules.suitStrength(topCard.suit),
        ],
        title: 'STRAIGHT FLUSH',
        subtitle: isRoyal
            ? 'Royal Flush (${topCard.suit.symbol})'
            : '${topCard.suit.name} ${sorted.first.rank.label}–${sorted.last.rank.label}',
      );
    }

    // 2. Four of a Kind + 1 kicker (Tier 3) — standard poker rank (A high, 2 low)
    if (grouped.length == 2) {
      final entries = grouped.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length));
      if (entries[0].value.length == 4) {
        final quadRank = entries[0].key;
        final quadCards = entries[0].value
          ..sort((a, b) =>
              rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
        final kicker = entries[1].value.first;
        return PusoyDosHand(
          type: PusoyDosHandType.fiveCard,
          fiveCardCategory: FiveCardCategory.fourOfAKind,
          cards: [...quadCards, kicker],
          comparisonKey: [
            FiveCardCategory.fourOfAKind.tier,
            quadRank.pusoyValue,
          ],
          title: 'FOUR OF A KIND',
          subtitle: 'Quad ${quadRank.pluralLabel} + ${kicker.shortLabel}',
        );
      }

      // 3. Full House (Tier 2) — standard poker rank (A high, 2 low)
      if (entries[0].value.length == 3 && entries[1].value.length == 2) {
        final tripRank = entries[0].key;
        final pairRank = entries[1].key;
        final tripCards = entries[0].value
          ..sort((a, b) =>
              rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
        final pairCards = entries[1].value
          ..sort((a, b) =>
              rules.suitStrength(b.suit).compareTo(rules.suitStrength(a.suit)));
        return PusoyDosHand(
          type: PusoyDosHandType.fiveCard,
          fiveCardCategory: FiveCardCategory.fullHouse,
          cards: [...tripCards, ...pairCards],
          comparisonKey: [
            FiveCardCategory.fullHouse.tier,
            tripRank.pusoyValue,
            pairRank.pusoyValue,
          ],
          title: 'FULL HOUSE',
          subtitle: '${tripRank.pluralLabel} full of ${pairRank.pluralLabel}',
        );
      }
    }

    // 4. Flush (Tier 1) — highest card rank first (standard poker: A high, 2 low),
    //    then remaining cards descending; suit order only breaks an exact 5-rank tie!
    if (isFlush) {
      final sorted = List<PlayingCard>.from(cards)
        ..sort((a, b) => b.rank.pusoyValue.compareTo(a.rank.pusoyValue));
      return PusoyDosHand(
        type: PusoyDosHandType.fiveCard,
        fiveCardCategory: FiveCardCategory.flush,
        cards: sorted,
        comparisonKey: [
          FiveCardCategory.flush.tier,
          ...sorted.map((c) => c.rank.pusoyValue),
          rules.suitStrength(sorted.first.suit),
        ],
        title: 'FLUSH',
        subtitle:
            '${sorted.first.shortLabel} high (${sorted.first.suit.name} ${sorted.first.suit.symbol})',
      );
    }

    // 5. Straight (Tier 0) — standard poker straight order (10-J-Q-K-A top, 2-3-4-5-6 is 6-high, A-2-3-4-5 is 5-high)
    if (isStraight) {
      final sorted = _sortStraightDisplay(cards);
      final topCard = sorted.last;
      return PusoyDosHand(
        type: PusoyDosHandType.fiveCard,
        fiveCardCategory: FiveCardCategory.straight,
        cards: sorted,
        comparisonKey: [
          FiveCardCategory.straight.tier,
          straightHigh,
          rules.suitStrength(topCard.suit),
        ],
        title: 'STRAIGHT',
        subtitle:
            '${sorted.first.rank.label}–${sorted.last.rank.label} (${topCard.shortLabel} high)',
      );
    }

    return null;
  }

  /// Returns the standard poker high rank `pusoyValue` of a 5-card straight, or null if not a straight.
  /// - A-2-3-4-5 -> 5-high (`Rank.five.pusoyValue` = 3)
  /// - 2-3-4-5-6 -> 6-high (`Rank.six.pusoyValue` = 4)
  /// - ...
  /// - 10-J-Q-K-A -> A-high (`Rank.ace.pusoyValue` = 12)
  static int? _standardStraightHigh(List<PlayingCard> cards) {
    if (cards.length != 5) return null;
    final pokerVals = cards.map((c) => c.rank.pusoyValue).toSet();
    if (pokerVals.length != 5) return null;

    final sorted = pokerVals.toList()..sort();
    // Standard consecutive run: 2-3-4-5-6 (0..4) up to 10-J-Q-K-A (8..12)
    if (sorted[4] - sorted[0] == 4) return sorted[4];

    // Wheel straight: A-2-3-4-5 -> poker values {0, 1, 2, 3, 12} -> 5-high
    if (sorted[0] == 0 &&
        sorted[1] == 1 &&
        sorted[2] == 2 &&
        sorted[3] == 3 &&
        sorted[4] == 12) {
      return Rank.five.pusoyValue;
    }

    return null;
  }

  static List<PlayingCard> _sortStraightDisplay(List<PlayingCard> cards) {
    final sorted = List<PlayingCard>.from(cards)
      ..sort((a, b) => a.rank.pusoyValue.compareTo(b.rank.pusoyValue));
    // Display A-2-3-4-5 starting with A so sorted.last is the 5 (high card of wheel)
    if (sorted.first.rank == Rank.two && sorted.last.rank == Rank.ace) {
      final ace = sorted.removeLast();
      sorted.insert(0, ace);
    }
    return sorted;
  }

  /// Generates all valid hands matching [rules] from [hand] that optionally
  /// include [requiredCard] and optionally beat [tableHand].
  static List<PusoyDosHand> generateLegalPlays({
    required List<PlayingCard> hand,
    PusoyDosHand? tableHand,
    PlayingCard? requiredCard,
    PusoyDosRules rules = const PusoyDosRules(),
  }) {
    final results = <PusoyDosHand>[];
    final targetType = tableHand?.type;

    if (targetType == null || targetType == PusoyDosHandType.single) {
      for (final c in hand) {
        if (requiredCard != null && c != requiredCard) continue;
        final eval = _evaluateSingle(c, rules);
        if (tableHand == null || eval.beats(tableHand)) {
          results.add(eval);
        }
      }
    }

    if (targetType == null || targetType == PusoyDosHandType.pair) {
      final byRank = _groupByRank(hand);
      for (final group in byRank.values) {
        if (group.length < 2) continue;
        for (var i = 0; i < group.length; i++) {
          for (var j = i + 1; j < group.length; j++) {
            final pair = [group[i], group[j]];
            if (requiredCard != null && !pair.contains(requiredCard)) continue;
            final eval = _evaluatePair(pair, rules);
            if (eval != null && (tableHand == null || eval.beats(tableHand))) {
              results.add(eval);
            }
          }
        }
      }
    }

    if (rules.allowThreeOfAKind &&
        (targetType == null || targetType == PusoyDosHandType.threeOfAKind)) {
      final byRank = _groupByRank(hand);
      for (final group in byRank.values) {
        if (group.length < 3) continue;
        for (var i = 0; i < group.length; i++) {
          for (var j = i + 1; j < group.length; j++) {
            for (var k = j + 1; k < group.length; k++) {
              final trip = [group[i], group[j], group[k]];
              if (requiredCard != null && !trip.contains(requiredCard)) {
                continue;
              }
              final eval = _evaluateThreeOfAKind(trip, rules);
              if (eval != null &&
                  (tableHand == null || eval.beats(tableHand))) {
                results.add(eval);
              }
            }
          }
        }
      }
    }

    if (rules.allowTwoPair &&
        (targetType == null || targetType == PusoyDosHandType.twoPair)) {
      final byRank = _groupByRank(hand);
      final pairsByRank = <List<List<PlayingCard>>>[];
      for (final group in byRank.values) {
        if (group.length < 2) continue;
        final rankPairs = <List<PlayingCard>>[];
        for (var i = 0; i < group.length; i++) {
          for (var j = i + 1; j < group.length; j++) {
            rankPairs.add([group[i], group[j]]);
          }
        }
        pairsByRank.add(rankPairs);
      }
      for (var r1 = 0; r1 < pairsByRank.length; r1++) {
        for (var r2 = r1 + 1; r2 < pairsByRank.length; r2++) {
          for (final p1 in pairsByRank[r1]) {
            for (final p2 in pairsByRank[r2]) {
              final combo = [...p1, ...p2];
              if (requiredCard != null && !combo.contains(requiredCard)) {
                continue;
              }
              final eval = _evaluateTwoPair(combo, rules);
              if (eval != null &&
                  (tableHand == null || eval.beats(tableHand))) {
                results.add(eval);
              }
            }
          }
        }
      }
    }

    if (targetType == null || targetType == PusoyDosHandType.fiveCard) {
      if (hand.length >= 5) {
        final fiveHands = _generateFiveCardHands(hand, requiredCard, rules);
        for (final eval in fiveHands) {
          if (tableHand == null || eval.beats(tableHand)) {
            results.add(eval);
          }
        }
      }
    }

    results.sort((a, b) => a.compareTo(b));
    return results;
  }

  static Map<Rank, List<PlayingCard>> _groupByRank(List<PlayingCard> hand) {
    final map = <Rank, List<PlayingCard>>{};
    for (final c in hand) {
      map.putIfAbsent(c.rank, () => []).add(c);
    }
    return map;
  }

  static List<PusoyDosHand> _generateFiveCardHands(
    List<PlayingCard> hand,
    PlayingCard? requiredCard,
    PusoyDosRules rules,
  ) {
    final results = <PusoyDosHand>[];
    final n = hand.length;
    for (var a = 0; a < n - 4; a++) {
      for (var b = a + 1; b < n - 3; b++) {
        for (var c = b + 1; c < n - 2; c++) {
          for (var d = c + 1; d < n - 1; d++) {
            for (var e = d + 1; e < n; e++) {
              final combo = [hand[a], hand[b], hand[c], hand[d], hand[e]];
              if (requiredCard != null && !combo.contains(requiredCard)) {
                continue;
              }
              final eval = _evaluateFiveCard(combo, rules);
              if (eval != null) {
                results.add(eval);
              }
            }
          }
        }
      }
    }
    return results;
  }
}

class PusoyDosAI {
  /// Chooses the best legal move for a CPU player, or returns `null` to PASS.
  static PusoyDosHand? chooseMove({
    required List<PlayingCard> hand,
    required PusoyDosHand? tableHand,
    required PlayingCard? requiredCard,
    required int minOpponentCards,
    PusoyDosRules rules = const PusoyDosRules(),
  }) {
    final legal = PusoyDosEvaluator.generateLegalPlays(
      hand: hand,
      tableHand: tableHand,
      requiredCard: requiredCard,
      rules: rules,
    );
    if (legal.isEmpty) return null;

    // If any single play empties our hand immediately, always take it!
    for (final play in legal) {
      if (play.cards.length == hand.length) return play;
    }

    // Free Lead / Opening turn (must play, cannot pass)
    if (tableHand == null) {
      final fiveCards = legal
          .where((h) => h.type == PusoyDosHandType.fiveCard)
          .toList();
      if (fiveCards.isNotEmpty) {
        final nonTwo = fiveCards
            .where((h) => !h.cards.any((c) => c.rank == Rank.two))
            .toList();
        return nonTwo.isNotEmpty ? nonTwo.first : fiveCards.first;
      }

      if (rules.allowTwoPair) {
        final twoPairs = legal
            .where((h) => h.type == PusoyDosHandType.twoPair)
            .toList();
        if (twoPairs.isNotEmpty) {
          final nonTwo = twoPairs
              .where((h) => !h.cards.any((c) => c.rank == Rank.two))
              .toList();
          if (nonTwo.isNotEmpty) return nonTwo.first;
        }
      }

      if (rules.allowThreeOfAKind) {
        final trips = legal
            .where((h) => h.type == PusoyDosHandType.threeOfAKind)
            .toList();
        if (trips.isNotEmpty) {
          final lowTrips = trips
              .where((h) => h.cards.first.rank.pusoyDosValue <= 9)
              .toList();
          if (lowTrips.isNotEmpty) return lowTrips.first;
        }
      }

      final pairs =
          legal.where((h) => h.type == PusoyDosHandType.pair).toList();
      if (pairs.isNotEmpty) {
        final lowPairs =
            pairs.where((h) => h.cards.first.rank.pusoyDosValue <= 9).toList();
        if (lowPairs.isNotEmpty) return lowPairs.first;
      }

      final singles =
          legal.where((h) => h.type == PusoyDosHandType.single).toList();
      if (singles.isNotEmpty) {
        if (minOpponentCards <= 1) return singles.last;
        return singles.first;
      }

      return legal.first;
    }

    // Responding to an existing table hand
    final urgent = minOpponentCards <= 3 || hand.length <= 4;

    if (urgent) {
      if (minOpponentCards == 1 && tableHand.type == PusoyDosHandType.single) {
        return legal.last;
      }
      return legal.first;
    }

    final candidate = legal.first;
    final usesTwo = candidate.cards.any((c) => c.rank == Rank.two);
    if (usesTwo && hand.length >= 7 && tableHand.type == PusoyDosHandType.single) {
      if (tableHand.cards.first.rank.pusoyDosValue < Rank.king.pusoyDosValue) {
        return null; // Strategic pass
      }
    }

    return candidate;
  }

  /// Finds a suggested move for the human player's Hint button.
  static List<PlayingCard>? suggestHint({
    required List<PlayingCard> hand,
    required PusoyDosHand? tableHand,
    required PlayingCard? requiredCard,
    PusoyDosRules rules = const PusoyDosRules(),
  }) {
    final move = chooseMove(
      hand: hand,
      tableHand: tableHand,
      requiredCard: requiredCard,
      minOpponentCards: 1,
      rules: rules,
    );
    return move?.cards;
  }
}

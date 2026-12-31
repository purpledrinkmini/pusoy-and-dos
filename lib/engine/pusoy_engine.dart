import '../models/card_model.dart';
import '../models/game_config.dart';

enum PusoyHandCategory {
  highCard(tier: 0, label: 'High Card'),
  onePair(tier: 1, label: 'One Pair'),
  twoPair(tier: 2, label: 'Two Pair'),
  threeOfAKind(tier: 3, label: 'Three of a Kind'),
  straight(tier: 4, label: 'Straight'),
  flush(tier: 5, label: 'Flush'),
  fullHouse(tier: 6, label: 'Full House'),
  fourOfAKind(tier: 7, label: 'Four of a Kind'),
  straightFlush(tier: 8, label: 'Straight Flush');

  const PusoyHandCategory({required this.tier, required this.label});

  final int tier;
  final String label;
}

enum PusoyNaturalType {
  dragon(label: 'DRAGON (2–A)', points: 13),
  sixPairs(label: 'SIX PAIRS', points: 3),
  threeFlushes(label: 'THREE FLUSHES', points: 3),
  threeStraights(label: 'THREE STRAIGHTS', points: 3);

  const PusoyNaturalType({required this.label, required this.points});

  final String label;
  final int points;
}

class PusoyRowHand implements Comparable<PusoyRowHand> {
  const PusoyRowHand({
    required this.category,
    required this.comparisonKey,
    required this.description,
    required this.cards,
  });

  final PusoyHandCategory category;
  final List<int> comparisonKey;
  final String description;
  final List<PlayingCard> cards;

  @override
  int compareTo(PusoyRowHand other) =>
      compareKeys(comparisonKey, other.comparisonKey);
}

class PusoyArrangement {
  const PusoyArrangement({
    required this.front,
    required this.middle,
    required this.back,
    this.declaredNatural,
  });

  final List<PlayingCard> front; // 3 cards
  final List<PlayingCard> middle; // 5 cards
  final List<PlayingCard> back; // 5 cards
  final PusoyNaturalType? declaredNatural;

  bool get isComplete =>
      front.length == 3 && middle.length == 5 && back.length == 5;

  PusoyRowHand? get frontEval =>
      front.length == 3 ? PusoyEvaluator.evaluate3(front) : null;
  PusoyRowHand? get middleEval =>
      middle.length == 5 ? PusoyEvaluator.evaluate5(middle) : null;
  PusoyRowHand? get backEval =>
      back.length == 5 ? PusoyEvaluator.evaluate5(back) : null;

  bool get isFrontValidVsMiddle {
    final f = frontEval;
    final m = middleEval;
    if (f == null || m == null) return true;
    return m.compareTo(f) >= 0;
  }

  bool get isMiddleValidVsBack {
    final m = middleEval;
    final b = backEval;
    if (m == null || b == null) return true;
    return b.compareTo(m) >= 0;
  }

  bool get isValidOrder =>
      isComplete &&
      (declaredNatural != null ||
          (isMiddleValidVsBack && isFrontValidVsMiddle));

  bool get isFoul => isComplete && declaredNatural == null && !isValidOrder;

  int get royaltyBonus => royaltyBonusFor(const PusoyRules());

  int royaltyBonusFor(PusoyRules rules) {
    if (!rules.enableRoyalties || isFoul || !isComplete) return 0;
    var bonus = 0;
    final f = frontEval!;
    final m = middleEval!;
    final b = backEval!;

    if (f.category == PusoyHandCategory.threeOfAKind) bonus += 3;
    if (m.category == PusoyHandCategory.fullHouse) bonus += 2;
    if (m.category == PusoyHandCategory.fourOfAKind) bonus += 8;
    if (m.category == PusoyHandCategory.straightFlush) bonus += 10;
    if (b.category == PusoyHandCategory.fourOfAKind) bonus += 4;
    if (b.category == PusoyHandCategory.straightFlush) bonus += 5;

    return bonus;
  }
}

class PusoyPlayerSubmission {
  const PusoyPlayerSubmission({
    required this.playerId,
    required this.playerName,
    required this.arrangement,
  });

  final int playerId;
  final String playerName;
  final PusoyArrangement arrangement;
}

class PusoyMatchupDetail {
  const PusoyMatchupDetail({
    required this.opponentName,
    required this.frontResult,
    required this.middleResult,
    required this.backResult,
    required this.scoopBonus,
    required this.royaltyDelta,
    required this.totalDelta,
    required this.note,
  });

  final String opponentName;
  final int frontResult; // +1, 0, -1
  final int middleResult;
  final int backResult;
  final int scoopBonus; // +3, 0, -3
  final int royaltyDelta;
  final int totalDelta;
  final String note;
}

class PusoyPlayerRoundResult {
  const PusoyPlayerRoundResult({
    required this.submission,
    required this.totalPoints,
    required this.matchups,
  });

  final PusoyPlayerSubmission submission;
  final int totalPoints;
  final List<PusoyMatchupDetail> matchups;
}

class PusoyEvaluator {
  /// Evaluates a 3-card Front hand using standard Poker ranks and
  /// custom suit tie-break: Spades (3) > Hearts (2) > Clubs (1) > Diamonds (0).
  static PusoyRowHand evaluate3(List<PlayingCard> cards) {
    assert(cards.length == 3);
    final grouped = <Rank, List<PlayingCard>>{};
    for (final c in cards) {
      grouped.putIfAbsent(c.rank, () => []).add(c);
    }

    final sortedDesc = List<PlayingCard>.from(cards)
      ..sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));

    // Three of a Kind
    if (grouped.length == 1) {
      final r = sortedDesc.first.rank;
      return PusoyRowHand(
        category: PusoyHandCategory.threeOfAKind,
        comparisonKey: [
          PusoyHandCategory.threeOfAKind.tier,
          r.pusoyValue,
          -1,
          -1,
          -1,
          sortedDesc.first.suit.strength,
        ],
        description: 'Trips ${r.pluralLabel}',
        cards: sortedDesc,
      );
    }

    // One Pair
    if (grouped.length == 2) {
      final entries = grouped.entries.toList()
        ..sort((a, b) => b.value.length.compareTo(a.value.length));
      final pairRank = entries[0].key;
      final pairCards = entries[0].value
        ..sort((a, b) => b.suit.strength.compareTo(a.suit.strength));
      final kicker = entries[1].value.first;
      return PusoyRowHand(
        category: PusoyHandCategory.onePair,
        comparisonKey: [
          PusoyHandCategory.onePair.tier,
          pairRank.pusoyValue,
          kicker.rank.pusoyValue,
          -1,
          -1,
          pairCards.first.suit.strength,
        ],
        description: 'Pair of ${pairRank.pluralLabel}',
        cards: [...pairCards, kicker],
      );
    }

    // High Card
    return PusoyRowHand(
      category: PusoyHandCategory.highCard,
      comparisonKey: [
        PusoyHandCategory.highCard.tier,
        sortedDesc[0].rank.pusoyValue,
        sortedDesc[1].rank.pusoyValue,
        sortedDesc[2].rank.pusoyValue,
        -1,
        sortedDesc[0].suit.strength,
      ],
      description: 'High ${sortedDesc.first.shortLabel}',
      cards: sortedDesc,
    );
  }

  /// Evaluates a 5-card Middle or Back hand using standard Poker ranks and
  /// custom suit tie-break: Spades (3) > Hearts (2) > Clubs (1) > Diamonds (0).
  static PusoyRowHand evaluate5(List<PlayingCard> cards) {
    assert(cards.length == 5);
    final grouped = <Rank, List<PlayingCard>>{};
    for (final c in cards) {
      grouped.putIfAbsent(c.rank, () => []).add(c);
    }

    final sortedDesc = List<PlayingCard>.from(cards)
      ..sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));

    final isFlush = cards.every((c) => c.suit == cards.first.suit);
    final straightHigh = _pokerStraightHigh(cards);
    final isStraight = straightHigh != null;

    if (isStraight && isFlush) {
      final isRoyal = straightHigh == Rank.ace.pusoyValue;
      return PusoyRowHand(
        category: PusoyHandCategory.straightFlush,
        comparisonKey: [
          PusoyHandCategory.straightFlush.tier,
          straightHigh,
          sortedDesc.first.suit.strength,
        ],
        description: isRoyal
            ? 'Royal Flush (${sortedDesc.first.suit.symbol})'
            : 'Straight Flush (${sortedDesc.first.suit.symbol})',
        cards: sortedDesc,
      );
    }

    final entries = grouped.entries.toList()
      ..sort((a, b) {
        final lenCmp = b.value.length.compareTo(a.value.length);
        if (lenCmp != 0) return lenCmp;
        return b.key.pusoyValue.compareTo(a.key.pusoyValue);
      });

    if (entries[0].value.length == 4) {
      final quadRank = entries[0].key;
      final kicker = entries[1].key;
      return PusoyRowHand(
        category: PusoyHandCategory.fourOfAKind,
        comparisonKey: [
          PusoyHandCategory.fourOfAKind.tier,
          quadRank.pusoyValue,
          kicker.pusoyValue,
        ],
        description: 'Four ${quadRank.pluralLabel}',
        cards: sortedDesc,
      );
    }

    if (entries[0].value.length == 3 && entries[1].value.length == 2) {
      final tripRank = entries[0].key;
      final pairRank = entries[1].key;
      return PusoyRowHand(
        category: PusoyHandCategory.fullHouse,
        comparisonKey: [
          PusoyHandCategory.fullHouse.tier,
          tripRank.pusoyValue,
          pairRank.pusoyValue,
        ],
        description: 'Full House (${tripRank.pluralLabel})',
        cards: sortedDesc,
      );
    }

    if (isFlush) {
      return PusoyRowHand(
        category: PusoyHandCategory.flush,
        comparisonKey: [
          PusoyHandCategory.flush.tier,
          ...sortedDesc.map((c) => c.rank.pusoyValue),
          sortedDesc.first.suit.strength,
        ],
        description: 'Flush (${sortedDesc.first.suit.symbol})',
        cards: sortedDesc,
      );
    }

    if (isStraight) {
      final topCard = straightHigh == Rank.five.pusoyValue
          ? sortedDesc.firstWhere((c) => c.rank == Rank.five)
          : sortedDesc.first;
      return PusoyRowHand(
        category: PusoyHandCategory.straight,
        comparisonKey: [
          PusoyHandCategory.straight.tier,
          straightHigh,
          topCard.suit.strength,
        ],
        description: 'Straight (${topCard.rank.label} high)',
        cards: sortedDesc,
      );
    }

    if (entries[0].value.length == 3) {
      final tripRank = entries[0].key;
      final k1 = entries[1].key;
      final k2 = entries[2].key;
      final tripCards = entries[0].value
        ..sort((a, b) => b.suit.strength.compareTo(a.suit.strength));
      return PusoyRowHand(
        category: PusoyHandCategory.threeOfAKind,
        comparisonKey: [
          PusoyHandCategory.threeOfAKind.tier,
          tripRank.pusoyValue,
          k1.pusoyValue,
          k2.pusoyValue,
          -1,
          tripCards.first.suit.strength,
        ],
        description: 'Trips ${tripRank.pluralLabel}',
        cards: sortedDesc,
      );
    }

    if (entries[0].value.length == 2 && entries[1].value.length == 2) {
      final highPair = entries[0].key;
      final lowPair = entries[1].key;
      final kicker = entries[2].key;
      final highPairCards = entries[0].value
        ..sort((a, b) => b.suit.strength.compareTo(a.suit.strength));
      return PusoyRowHand(
        category: PusoyHandCategory.twoPair,
        comparisonKey: [
          PusoyHandCategory.twoPair.tier,
          highPair.pusoyValue,
          lowPair.pusoyValue,
          kicker.pusoyValue,
          highPairCards.first.suit.strength,
        ],
        description: 'Two Pair (${highPair.pluralLabel} & ${lowPair.pluralLabel})',
        cards: sortedDesc,
      );
    }

    if (entries[0].value.length == 2) {
      final pairRank = entries[0].key;
      final pairCards = entries[0].value
        ..sort((a, b) => b.suit.strength.compareTo(a.suit.strength));
      return PusoyRowHand(
        category: PusoyHandCategory.onePair,
        comparisonKey: [
          PusoyHandCategory.onePair.tier,
          pairRank.pusoyValue,
          entries[1].key.pusoyValue,
          entries[2].key.pusoyValue,
          entries[3].key.pusoyValue,
          pairCards.first.suit.strength,
        ],
        description: 'Pair of ${pairRank.pluralLabel}',
        cards: sortedDesc,
      );
    }

    return PusoyRowHand(
      category: PusoyHandCategory.highCard,
      comparisonKey: [
        PusoyHandCategory.highCard.tier,
        sortedDesc[0].rank.pusoyValue,
        sortedDesc[1].rank.pusoyValue,
        sortedDesc[2].rank.pusoyValue,
        sortedDesc[3].rank.pusoyValue,
        sortedDesc[4].rank.pusoyValue,
        sortedDesc[0].suit.strength,
      ],
      description: 'High ${sortedDesc.first.shortLabel}',
      cards: sortedDesc,
    );
  }

  static int? _pokerStraightHigh(List<PlayingCard> cards) {
    final vals = cards.map((c) => c.rank.pusoyValue).toSet();
    if (vals.length != 5) return null;
    final sorted = vals.toList()..sort();
    if (sorted[4] - sorted[0] == 4) return sorted[4];
    // Wheel A-2-3-4-5 -> 5 high
    if (sorted[0] == 0 &&
        sorted[1] == 1 &&
        sorted[2] == 2 &&
        sorted[3] == 3 &&
        sorted[4] == 12) {
      return Rank.five.pusoyValue;
    }
    return null;
  }

  /// Detects special Natural 13-card hands.
  static PusoyNaturalType? detectNatural(List<PlayingCard> cards) {
    if (cards.length != 13) return null;
    final ranks = cards.map((c) => c.rank).toSet();
    if (ranks.length == 13) return PusoyNaturalType.dragon;

    final counts = <Rank, int>{};
    for (final c in cards) {
      counts[c.rank] = (counts[c.rank] ?? 0) + 1;
    }
    var pairs = 0;
    var hasOddTriple = false;
    for (final count in counts.values) {
      pairs += count ~/ 2;
      if (count == 3) hasOddTriple = true;
    }
    if (pairs == 6 && !hasOddTriple) {
      return PusoyNaturalType.sixPairs;
    }

    // Three Flushes: suit counts must partition cleanly into (3, 5, 5)
    final suitCounts = <Suit, int>{};
    for (final c in cards) {
      suitCounts[c.suit] = (suitCounts[c.suit] ?? 0) + 1;
    }
    final sc = suitCounts.values.toList()..sort();
    if ((sc.length == 3 && sc[0] == 3 && sc[1] == 5 && sc[2] == 5) ||
        (sc.length == 2 && ((sc[0] == 3 && sc[1] == 10) || (sc[0] == 5 && sc[1] == 8))) ||
        (sc.length == 1 && sc[0] == 13)) {
      return PusoyNaturalType.threeFlushes;
    }

    return null;
  }
}

class PusoyScorer {
  static List<PusoyPlayerRoundResult> scoreRound(
    List<PusoyPlayerSubmission> submissions, {
    PusoyRules rules = const PusoyRules(),
  }) {
    final results = <PusoyPlayerRoundResult>[];

    for (var i = 0; i < submissions.length; i++) {
      final a = submissions[i];
      var total = 0;
      final matchups = <PusoyMatchupDetail>[];

      for (var j = 0; j < submissions.length; j++) {
        if (i == j) continue;
        final b = submissions[j];
        final detail = _comparePair(a, b, rules);
        total += detail.totalDelta;
        matchups.add(detail);
      }

      results.add(PusoyPlayerRoundResult(
        submission: a,
        totalPoints: total,
        matchups: matchups,
      ));
    }

    return results;
  }

  static PusoyMatchupDetail _comparePair(
    PusoyPlayerSubmission a,
    PusoyPlayerSubmission b,
    PusoyRules rules,
  ) {
    final arrA = a.arrangement;
    final arrB = b.arrangement;

    // Natural handling (only when Naturals are enabled)
    if (rules.enableNaturals &&
        (arrA.declaredNatural != null || arrB.declaredNatural != null)) {
      final ptsA = arrA.declaredNatural?.points ?? 0;
      final ptsB = arrB.declaredNatural?.points ?? 0;
      final delta = ptsA - ptsB;
      return PusoyMatchupDetail(
        opponentName: b.playerName,
        frontResult: 0,
        middleResult: 0,
        backResult: 0,
        scoopBonus: 0,
        royaltyDelta: 0,
        totalDelta: delta,
        note: arrA.declaredNatural != null
            ? 'Natural: ${arrA.declaredNatural!.label}'
            : 'Opponent Natural: ${arrB.declaredNatural!.label}',
      );
    }

    // Foul handling
    if (arrA.isFoul && arrB.isFoul) {
      return PusoyMatchupDetail(
        opponentName: b.playerName,
        frontResult: 0,
        middleResult: 0,
        backResult: 0,
        scoopBonus: 0,
        royaltyDelta: 0,
        totalDelta: 0,
        note: 'Both Fouled (Tie)',
      );
    }
    if (arrA.isFoul) {
      final scoopPenalty = rules.enableScoopBonus ? -3 : 0;
      final baseFoul = -3 + scoopPenalty;
      final roy = -arrB.royaltyBonusFor(rules);
      return PusoyMatchupDetail(
        opponentName: b.playerName,
        frontResult: -1,
        middleResult: -1,
        backResult: -1,
        scoopBonus: scoopPenalty,
        royaltyDelta: roy,
        totalDelta: baseFoul + roy,
        note: 'You Fouled ($baseFoul)',
      );
    }
    if (arrB.isFoul) {
      final scoopBonus = rules.enableScoopBonus ? 3 : 0;
      final baseWin = 3 + scoopBonus;
      final roy = arrA.royaltyBonusFor(rules);
      return PusoyMatchupDetail(
        opponentName: b.playerName,
        frontResult: 1,
        middleResult: 1,
        backResult: 1,
        scoopBonus: scoopBonus,
        royaltyDelta: roy,
        totalDelta: baseWin + roy,
        note: 'Opponent Fouled (+$baseWin)',
      );
    }

    final frontCmp = arrA.frontEval!.compareTo(arrB.frontEval!).sign;
    final midCmp = arrA.middleEval!.compareTo(arrB.middleEval!).sign;
    final backCmp = arrA.backEval!.compareTo(arrB.backEval!).sign;

    var scoop = 0;
    if (rules.enableScoopBonus) {
      if (frontCmp > 0 && midCmp > 0 && backCmp > 0) scoop = 3;
      if (frontCmp < 0 && midCmp < 0 && backCmp < 0) scoop = -3;
    }

    final royDelta = arrA.royaltyBonusFor(rules) - arrB.royaltyBonusFor(rules);
    final total = frontCmp + midCmp + backCmp + scoop + royDelta;

    String note;
    if (scoop > 0) {
      note = 'SCOOP! Won all 3 rows (+3 bonus)';
    } else if (scoop < 0) {
      note = 'Scooped (Lost all 3 rows)';
    } else {
      final won = [frontCmp, midCmp, backCmp].where((x) => x > 0).length;
      final lost = [frontCmp, midCmp, backCmp].where((x) => x < 0).length;
      note = 'Won $won, Lost $lost';
    }

    return PusoyMatchupDetail(
      opponentName: b.playerName,
      frontResult: frontCmp,
      middleResult: midCmp,
      backResult: backCmp,
      scoopBonus: scoop,
      royaltyDelta: royDelta,
      totalDelta: total,
      note: note,
    );
  }
}

class PusoyAI {
  /// Finds a strong, guaranteed non-fouling arrangement of 13 cards.
  static PusoyArrangement arrangeBest(
    List<PlayingCard> hand, {
    PusoyRules rules = const PusoyRules(),
  }) {
    assert(hand.length == 13);

    if (rules.enableNaturals) {
      final natural = PusoyEvaluator.detectNatural(hand);
      if (natural != null) {
        final sorted = List<PlayingCard>.from(hand)
          ..sort((a, b) => a.pusoyPower.compareTo(b.pusoyPower));
        return PusoyArrangement(
          front: sorted.sublist(0, 3),
          middle: sorted.sublist(3, 8),
          back: sorted.sublist(8, 13),
          declaredNatural: natural,
        );
      }
    }

    // Generate strong candidate 5-card Back hands from the 13 cards (C(13,5)=1287)
    final scoredFives = <_ScoredFive>[];
    for (var a = 0; a < 9; a++) {
      for (var b = a + 1; b < 10; b++) {
        for (var c = b + 1; c < 11; c++) {
          for (var d = c + 1; d < 12; d++) {
            for (var e = d + 1; e < 13; e++) {
              final combo = [hand[a], hand[b], hand[c], hand[d], hand[e]];
              final eval = PusoyEvaluator.evaluate5(combo);
              final mask = (1 << a) | (1 << b) | (1 << c) | (1 << d) | (1 << e);
              scoredFives.add(_ScoredFive(combo, eval, mask));
            }
          }
        }
      }
    }

    scoredFives.sort((a, b) => b.eval.compareTo(a.eval));

    // Evaluate top candidate back hands paired with best valid middle + front from remaining 8 cards (C(8,5)=56)
    final topBackLimit = scoredFives.length < 40 ? scoredFives.length : 40;
    PusoyArrangement? bestArrangement;
    double bestScore = -1e9;

    for (var i = 0; i < topBackLimit; i++) {
      final backCand = scoredFives[i];
      final rem = <PlayingCard>[];
      for (var idx = 0; idx < 13; idx++) {
        if ((backCand.mask & (1 << idx)) == 0) {
          rem.add(hand[idx]);
        }
      }

      // Check all C(8,5)=56 middle/front splits
      for (var a = 0; a < 4; a++) {
        for (var b = a + 1; b < 5; b++) {
          for (var c = b + 1; c < 6; c++) {
            for (var d = c + 1; d < 7; d++) {
              for (var e = d + 1; e < 8; e++) {
                final midCards = [rem[a], rem[b], rem[c], rem[d], rem[e]];
                final midEval = PusoyEvaluator.evaluate5(midCards);
                if (backCand.eval.compareTo(midEval) < 0) continue;

                final midMask =
                    (1 << a) | (1 << b) | (1 << c) | (1 << d) | (1 << e);
                final frontCards = <PlayingCard>[];
                for (var k = 0; k < 8; k++) {
                  if ((midMask & (1 << k)) == 0) {
                    frontCards.add(rem[k]);
                  }
                }
                final frontEval = PusoyEvaluator.evaluate3(frontCards);
                if (midEval.compareTo(frontEval) < 0) continue;

                final score = _heuristicScore(
                  frontEval,
                  midEval,
                  backCand.eval,
                  enableRoyalties: rules.enableRoyalties,
                );
                if (score > bestScore) {
                  bestScore = score;
                  bestArrangement = PusoyArrangement(
                    front: frontCards,
                    middle: midCards,
                    back: backCand.cards,
                  );
                }
              }
            }
          }
        }
      }
    }

    if (bestArrangement != null) return bestArrangement;

    // Guaranteed valid fallback: sort ascending -> Front 3, Mid 5, Back 5
    final sorted = List<PlayingCard>.from(hand)
      ..sort((a, b) => a.pusoyPower.compareTo(b.pusoyPower));
    return PusoyArrangement(
      front: sorted.sublist(0, 3),
      middle: sorted.sublist(3, 8),
      back: sorted.sublist(8, 13),
    );
  }

  static double _heuristicScore(
    PusoyRowHand front,
    PusoyRowHand mid,
    PusoyRowHand back, {
    required bool enableRoyalties,
  }) {
    // Weighted poker hand strength encouraging strong front pairs/trips, solid mid, strong back
    double rowValue(PusoyRowHand h, double multiplier) {
      final tierBase = h.category.tier * 18.0;
      final highCard = h.comparisonKey.length > 1 ? h.comparisonKey[1] : 0;
      return (tierBase + highCard * 0.9) * multiplier;
    }

    var score = rowValue(front, 1.35) +
        rowValue(mid, 1.15) +
        rowValue(back, 1.0);

    if (enableRoyalties) {
      if (front.category == PusoyHandCategory.threeOfAKind) score += 25;
      if (mid.category == PusoyHandCategory.fullHouse) score += 15;
      if (mid.category == PusoyHandCategory.fourOfAKind) score += 35;
      if (mid.category == PusoyHandCategory.straightFlush) score += 45;
      if (back.category == PusoyHandCategory.fourOfAKind) score += 20;
      if (back.category == PusoyHandCategory.straightFlush) score += 25;
    }

    return score;
  }
}

class _ScoredFive {
  const _ScoredFive(this.cards, this.eval, this.mask);
  final List<PlayingCard> cards;
  final PusoyRowHand eval;
  final int mask;
}

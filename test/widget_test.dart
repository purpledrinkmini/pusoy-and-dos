import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pusoy_arena/engine/pusoy_dos_engine.dart';
import 'package:pusoy_arena/engine/pusoy_engine.dart';
import 'package:pusoy_arena/main.dart';
import 'package:pusoy_arena/models/card_model.dart';
import 'package:pusoy_arena/models/game_config.dart';
import 'package:pusoy_arena/screens/pusoy_dos_screen.dart';
import 'package:pusoy_arena/screens/pusoy_screen.dart';

PlayingCard c(Rank r, Suit s) => PlayingCard(rank: r, suit: s);

void main() {
  group('Suit Ranking: Spades > Hearts > Clubs > Diamonds', () {
    test('top-to-bottom suit order is exact', () {
      expect(Suit.highestToLowest, [
        Suit.spades,
        Suit.hearts,
        Suit.clubs,
        Suit.diamonds,
      ]);
      expect(Suit.spades.strength, greaterThan(Suit.hearts.strength));
      expect(Suit.hearts.strength, greaterThan(Suit.clubs.strength));
      expect(Suit.clubs.strength, greaterThan(Suit.diamonds.strength));
    });

    test('Pusoy Dos single card power respects rank and suit hierarchy', () {
      final threeD = c(Rank.three, Suit.diamonds);
      final threeC = c(Rank.three, Suit.clubs);
      final threeH = c(Rank.three, Suit.hearts);
      final threeS = c(Rank.three, Suit.spades);
      final aceS = c(Rank.ace, Suit.spades);
      final twoD = c(Rank.two, Suit.diamonds);
      final twoS = c(Rank.two, Suit.spades);

      expect(threeD.pusoyDosPower, 0);
      expect(twoS.pusoyDosPower, 51);
      expect(threeC.pusoyDosPower, greaterThan(threeD.pusoyDosPower));
      expect(threeH.pusoyDosPower, greaterThan(threeC.pusoyDosPower));
      expect(threeS.pusoyDosPower, greaterThan(threeH.pusoyDosPower));
      expect(twoD.pusoyDosPower, greaterThan(aceS.pusoyDosPower));
    });
  });

  group('Pusoy Dos Playable Hands (Single, Pair, Two Pair, 5-Card ONLY)', () {
    test('Single beats Single by rank then suit', () {
      final h1 = PusoyDosEvaluator.evaluate([c(Rank.seven, Suit.clubs)])!;
      final h2 = PusoyDosEvaluator.evaluate([c(Rank.seven, Suit.hearts)])!;
      final h3 = PusoyDosEvaluator.evaluate([c(Rank.seven, Suit.spades)])!;
      final h4 = PusoyDosEvaluator.evaluate([c(Rank.two, Suit.diamonds)])!;

      expect(h1.type, PusoyDosHandType.single);
      expect(h2.beats(h1), isTrue);
      expect(h3.beats(h2), isTrue);
      expect(h4.beats(h3), isTrue);
      expect(h1.beats(h2), isFalse);
    });

    test('Pair beats Pair by rank then top suit', () {
      final pLow = PusoyDosEvaluator.evaluate([
        c(Rank.king, Suit.hearts),
        c(Rank.king, Suit.clubs),
      ])!;
      final pHigh = PusoyDosEvaluator.evaluate([
        c(Rank.king, Suit.spades),
        c(Rank.king, Suit.diamonds),
      ])!;

      expect(pLow.type, PusoyDosHandType.pair);
      expect(pHigh.beats(pLow), isTrue);
      expect(pLow.beats(pHigh), isFalse);

      // Non-pair 2 cards rejected
      expect(
        PusoyDosEvaluator.evaluate([
          c(Rank.king, Suit.spades),
          c(Rank.queen, Suit.spades),
        ]),
        isNull,
      );
    });

    test('3-card hands (including Three of a Kind) are STRICTLY NOT playable', () {
      final trips = [
        c(Rank.ace, Suit.spades),
        c(Rank.ace, Suit.hearts),
        c(Rank.ace, Suit.clubs),
      ];
      expect(PusoyDosEvaluator.evaluate(trips), isNull);

      final validation = PusoyDosEvaluator.validateSelection(
        selected: trips,
        tableHand: null,
        requiredCard: null,
      );
      expect(validation.isValid, isFalse);
      expect(validation.message, contains('3-card'));
    });

    test('Two Pair is playable and compares high pair, low pair, then high pair suit', () {
      final tp1 = PusoyDosEvaluator.evaluate([
        c(Rank.jack, Suit.hearts),
        c(Rank.jack, Suit.clubs),
        c(Rank.five, Suit.spades),
        c(Rank.five, Suit.diamonds),
      ])!;
      final tp2 = PusoyDosEvaluator.evaluate([
        c(Rank.jack, Suit.spades),
        c(Rank.jack, Suit.diamonds),
        c(Rank.five, Suit.hearts),
        c(Rank.five, Suit.clubs),
      ])!;
      final tp3 = PusoyDosEvaluator.evaluate([
        c(Rank.two, Suit.clubs),
        c(Rank.two, Suit.diamonds),
        c(Rank.three, Suit.hearts),
        c(Rank.three, Suit.diamonds),
      ])!;

      expect(tp1.type, PusoyDosHandType.twoPair);
      expect(tp2.beats(tp1), isTrue);
      expect(tp3.beats(tp2), isTrue);

      // 4-of-a-kind without 5th kicker is NOT a valid Two Pair
      final quadsNoKicker = [
        c(Rank.nine, Suit.spades),
        c(Rank.nine, Suit.hearts),
        c(Rank.nine, Suit.clubs),
        c(Rank.nine, Suit.diamonds),
      ];
      expect(PusoyDosEvaluator.evaluate(quadsNoKicker), isNull);
    });

    test('5-Card hand hierarchy: Straight < Flush < Full House < Quads < Straight Flush', () {
      final straight = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.spades),
        c(Rank.four, Suit.hearts),
        c(Rank.five, Suit.clubs),
        c(Rank.six, Suit.diamonds),
        c(Rank.seven, Suit.spades),
      ])!;
      final flushDiamondHigh = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.diamonds),
        c(Rank.six, Suit.diamonds),
        c(Rank.nine, Suit.diamonds),
        c(Rank.jack, Suit.diamonds),
        c(Rank.two, Suit.diamonds),
      ])!;
      final flushSpadeLower = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.spades),
        c(Rank.four, Suit.spades),
        c(Rank.six, Suit.spades),
        c(Rank.eight, Suit.spades),
        c(Rank.ten, Suit.spades),
      ])!;
      final fullHouse = PusoyDosEvaluator.evaluate([
        c(Rank.four, Suit.spades),
        c(Rank.four, Suit.hearts),
        c(Rank.four, Suit.clubs),
        c(Rank.king, Suit.spades),
        c(Rank.king, Suit.diamonds),
      ])!;
      final quads = PusoyDosEvaluator.evaluate([
        c(Rank.eight, Suit.spades),
        c(Rank.eight, Suit.hearts),
        c(Rank.eight, Suit.clubs),
        c(Rank.eight, Suit.diamonds),
        c(Rank.three, Suit.clubs),
      ])!;
      final straightFlush = PusoyDosEvaluator.evaluate([
        c(Rank.ten, Suit.hearts),
        c(Rank.jack, Suit.hearts),
        c(Rank.queen, Suit.hearts),
        c(Rank.king, Suit.hearts),
        c(Rank.ace, Suit.hearts),
      ])!;

      expect(flushSpadeLower.beats(straight), isTrue);
      // Flushes compare highest card (J♦ > 10♠) regardless of suit order, and 2♦ is lowest card in flush!
      expect(flushDiamondHigh.beats(flushSpadeLower), isTrue);
      expect(flushSpadeLower.beats(flushDiamondHigh), isFalse);
      expect(fullHouse.beats(flushDiamondHigh), isTrue);
      expect(quads.beats(fullHouse), isTrue);
      expect(straightFlush.beats(quads), isTrue);

      // Cross-type cannot beat
      final singleTwoS = PusoyDosEvaluator.evaluate([c(Rank.two, Suit.spades)])!;
      expect(straightFlush.beats(singleTwoS), isFalse);
      expect(singleTwoS.beats(straightFlush), isFalse);
    });

    test('AI only generates Single, Pair, Two Pair, or 5-Card plays', () {
      final rng = Random(42);
      for (var trial = 0; trial < 20; trial++) {
        final deck = Deck.shuffled(rng);
        final hand = deck.sublist(0, 13);
        final plays = PusoyDosEvaluator.generateLegalPlays(hand: hand);
        expect(plays, isNotEmpty);
        for (final p in plays) {
          expect(
            [1, 2, 4, 5].contains(p.cards.length),
            isTrue,
            reason: 'Found illegal card count: ${p.cards.length}',
          );
        }
      }
    });
  });

  group('Pusoy (13-Card Chinese Poker) Engine', () {
    test('detects valid order and fouls correctly', () {
      final valid = PusoyArrangement(
        front: [
          c(Rank.five, Suit.spades),
          c(Rank.five, Suit.diamonds),
          c(Rank.nine, Suit.clubs),
        ],
        middle: [
          c(Rank.king, Suit.spades),
          c(Rank.king, Suit.hearts),
          c(Rank.seven, Suit.clubs),
          c(Rank.seven, Suit.diamonds),
          c(Rank.two, Suit.hearts),
        ],
        back: [
          c(Rank.ace, Suit.spades),
          c(Rank.ace, Suit.hearts),
          c(Rank.ace, Suit.clubs),
          c(Rank.ten, Suit.spades),
          c(Rank.ten, Suit.diamonds),
        ],
      );
      expect(valid.isValidOrder, isTrue);
      expect(valid.isFoul, isFalse);

      // Swap back and middle -> Foul!
      final fouled = PusoyArrangement(
        front: valid.front,
        middle: valid.back,
        back: valid.middle,
      );
      expect(fouled.isValidOrder, isFalse);
      expect(fouled.isFoul, isTrue);
    });

    test('PusoyAI.arrangeBest always creates a valid 13-card non-fouling arrangement', () {
      final rng = Random(99);
      for (var trial = 0; trial < 25; trial++) {
        final deck = Deck.shuffled(rng);
        final hand = deck.sublist(0, 13);
        final arr = PusoyAI.arrangeBest(hand);
        expect(arr.isComplete, isTrue);
        expect(arr.isFoul, isFalse);
        expect(arr.isValidOrder, isTrue);
      }
    });

    test('PusoyScorer awards Scoop +3 when winning all 3 rows', () {
      final strong = PusoyArrangement(
        front: [
          c(Rank.ace, Suit.spades),
          c(Rank.ace, Suit.hearts),
          c(Rank.king, Suit.clubs),
        ],
        middle: [
          c(Rank.ten, Suit.spades),
          c(Rank.jack, Suit.spades),
          c(Rank.queen, Suit.spades),
          c(Rank.king, Suit.spades),
          c(Rank.two, Suit.spades),
        ],
        back: [
          c(Rank.nine, Suit.spades),
          c(Rank.nine, Suit.hearts),
          c(Rank.nine, Suit.clubs),
          c(Rank.nine, Suit.diamonds),
          c(Rank.three, Suit.hearts),
        ],
      );
      final weak = PusoyArrangement(
        front: [
          c(Rank.two, Suit.diamonds),
          c(Rank.four, Suit.clubs),
          c(Rank.seven, Suit.hearts),
        ],
        middle: [
          c(Rank.three, Suit.spades),
          c(Rank.three, Suit.diamonds),
          c(Rank.six, Suit.clubs),
          c(Rank.eight, Suit.hearts),
          c(Rank.jack, Suit.diamonds),
        ],
        back: [
          c(Rank.five, Suit.spades),
          c(Rank.five, Suit.hearts),
          c(Rank.ten, Suit.clubs),
          c(Rank.ten, Suit.diamonds),
          c(Rank.queen, Suit.clubs),
        ],
      );

      final results = PusoyScorer.scoreRound([
        PusoyPlayerSubmission(
          playerId: 0,
          playerName: 'P1',
          arrangement: strong,
        ),
        PusoyPlayerSubmission(
          playerId: 1,
          playerName: 'P2',
          arrangement: weak,
        ),
      ]);

      // P1 wins 3 rows (+3) + Scoop (+3) + Back Quads Royalty (+4) = +10
      expect(results[0].totalPoints, 10);
      expect(results[1].totalPoints, -10);
    });
  });

  group('UI Smoke Tests', () {
    testWidgets('HomeScreen renders and switches modes cleanly', (tester) async {
      await tester.pumpWidget(const PusoyArenaApp());
      expect(find.text('PUSOY & DOS'), findsOneWidget);
      expect(find.text('PUSOY DOS'), findsOneWidget);
      expect(find.text('PUSOY'), findsOneWidget);
      expect(find.text('1P vs CPU'), findsOneWidget);
      expect(find.text('PASS & PLAY'), findsOneWidget);

      await tester.tap(find.text('PASS & PLAY'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('HUMAN'), findsWidgets);
    });

    testWidgets('PusoyDosScreen renders in Pass & Play, reveals, and shows Last Hand Thrown', (tester) async {
      const config = GameConfig(
        gameType: GameType.pusoyDos,
        playMode: PlayMode.passAndPlay,
        players: [
          PlayerConfig(id: 0, name: 'Alice', isCpu: false),
          PlayerConfig(id: 1, name: 'Bob', isCpu: false),
          PlayerConfig(id: 2, name: 'Cara', isCpu: false),
          PlayerConfig(id: 3, name: 'Dan', isCpu: false),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(home: PusoyDosScreen(config: config)),
      );
      await tester.pump();
      expect(find.text('PASS DEVICE TO'), findsOneWidget);

      // Reveal starter's cards
      await tester.tap(find.byType(ElevatedButton).first);
      await tester.pumpAndSettle();
      expect(find.text('OPEN TABLE'), findsOneWidget);
      expect(find.text('PLAY'), findsOneWidget);
      expect(find.text('PASS'), findsOneWidget);

      // Tap HINT to auto-select a valid opening hand containing 3♦, then PLAY
      await tester.tap(find.text('HINT'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PLAY'));
      await tester.pumpAndSettle();

      // Next player's privacy shield should appear showing LAST PLAY badge
      expect(find.text('PASS DEVICE TO'), findsOneWidget);
      expect(find.textContaining('LAST PLAY:'), findsOneWidget);

      // Reveal next player -> LAST HAND THROWN centerpiece must be prominently displayed!
      await tester.tap(find.byType(ElevatedButton).first);
      await tester.pumpAndSettle();
      expect(find.text('LAST HAND THROWN'), findsOneWidget);
      expect(find.textContaining('BEAT THIS:'), findsOneWidget);
    });

    testWidgets('PusoyScreen renders and Auto-Arrange works cleanly', (tester) async {
      const config = GameConfig(
        gameType: GameType.pusoy,
        playMode: PlayMode.vsCpu,
        players: [
          PlayerConfig(id: 0, name: 'You', isCpu: false),
          PlayerConfig(id: 1, name: 'CPU 1', isCpu: true),
          PlayerConfig(id: 2, name: 'CPU 2', isCpu: true),
          PlayerConfig(id: 3, name: 'CPU 3', isCpu: true),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(home: PusoyScreen(config: config)),
      );
      await tester.pumpAndSettle();
      expect(find.text('FRONT (3)'), findsOneWidget);
      expect(find.text('MIDDLE (5)'), findsOneWidget);
      expect(find.text('BACK (5)'), findsOneWidget);

      await tester.tap(find.text('AUTO'));
      await tester.pumpAndSettle();
      expect(find.text('LOCK IN HAND'), findsOneWidget);

      await tester.tap(find.text('LOCK IN HAND'));
      await tester.pumpAndSettle();
      expect(find.textContaining('PUSOY SHOWDOWN'), findsOneWidget);
    });

    testWidgets('PusoyDosRulesScreen toggles 3-card, 2-pair, reverse suit order, and <=3 alert', (tester) async {
      await tester.pumpWidget(const PusoyArenaApp());
      expect(find.text('PUSOY DOS RULES'), findsOneWidget);

      await tester.tap(find.text('PUSOY DOS RULES'));
      await tester.pumpAndSettle();
      expect(find.text('CUSTOM RULE TOGGLES'), findsOneWidget);

      // 4 toggles: 3-Card (OFF->ON), Two Pair (ON->OFF), Reverse Suit (OFF->ON), <=3 Alert (ON->OFF)
      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(4));
      await tester.tap(switches.at(0));
      await tester.pumpAndSettle();
      await tester.tap(switches.at(1));
      await tester.pumpAndSettle();
      await tester.tap(switches.at(2));
      await tester.pumpAndSettle();
      await tester.tap(switches.at(3));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('Lowest Card: 3♠'), findsOneWidget);
      expect(find.text('Highest Card: 2♦'), findsOneWidget);

      // Apply back to HomeScreen
      await tester.tap(find.text('APPLY'));
      await tester.pumpAndSettle();
      expect(find.textContaining('3-Card: ON'), findsOneWidget);
      expect(find.textContaining('2-Pair: OFF'), findsOneWidget);
      expect(find.textContaining('Reversed'), findsOneWidget);
      expect(find.textContaining('≤3 Alert: OFF'), findsOneWidget);
    });

    testWidgets('Pusoy round limit completes match and restarts cleanly', (tester) async {
      const config = GameConfig(
        gameType: GameType.pusoy,
        playMode: PlayMode.vsCpu,
        pusoyTotalRounds: 1,
        players: [
          PlayerConfig(id: 0, name: 'You', isCpu: false),
          PlayerConfig(id: 1, name: 'CPU 1', isCpu: true),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(home: PusoyScreen(config: config)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('ROUND 1 / 1'), findsOneWidget);

      await tester.tap(find.text('AUTO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('LOCK IN HAND'));
      await tester.pumpAndSettle();

      expect(find.textContaining('MATCH COMPLETE'), findsOneWidget);
      expect(find.text('RESTART MATCH'), findsOneWidget);

      await tester.tap(find.text('RESTART MATCH'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ROUND 1 / 1'), findsOneWidget);
    });

    testWidgets('HomeScreen shows Pusoy Rounds picker when Pusoy is selected', (tester) async {
      await tester.pumpWidget(const PusoyArenaApp());
      await tester.tap(find.text('PUSOY'));
      await tester.pumpAndSettle();
      expect(find.text('PUSOY ROUNDS BEFORE RESTART'), findsOneWidget);
      expect(find.text('5 Rds'), findsOneWidget);
      expect(find.text('∞ Endless'), findsOneWidget);
    });

    testWidgets('PusoyDosScreen MOVE mode activates and shows big remaining card count chips', (tester) async {
      const config = GameConfig(
        gameType: GameType.pusoyDos,
        playMode: PlayMode.vsCpu,
        players: [
          PlayerConfig(id: 0, name: 'You', isCpu: false),
          PlayerConfig(id: 1, name: 'CPU 1', isCpu: true),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(home: PusoyDosScreen(config: config)),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('LEFT'), findsWidgets);
      expect(find.text('CPU 1'), findsOneWidget);

      await tester.tap(find.text('MOVE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('MOVE MODE:'), findsOneWidget);

      await tester.tap(find.text('DONE'));
      await tester.pumpAndSettle();
      expect(find.textContaining('MOVE MODE:'), findsNothing);
    });
  });

  group('Pusoy Dos Custom Rule Toggles & 5-Card Standard Value', () {
    test('3-Card Hands (Three of a Kind) works when allowThreeOfAKind is true', () {
      const rulesOn = PusoyDosRules(allowThreeOfAKind: true);
      final trips7 = [
        c(Rank.seven, Suit.spades),
        c(Rank.seven, Suit.hearts),
        c(Rank.seven, Suit.clubs),
      ];
      final trips9 = [
        c(Rank.nine, Suit.hearts),
        c(Rank.nine, Suit.clubs),
        c(Rank.nine, Suit.diamonds),
      ];
      final mixed3 = [
        c(Rank.seven, Suit.spades),
        c(Rank.seven, Suit.hearts),
        c(Rank.eight, Suit.clubs),
      ];

      final h7 = PusoyDosEvaluator.evaluate(trips7, rules: rulesOn);
      final h9 = PusoyDosEvaluator.evaluate(trips9, rules: rulesOn);
      expect(h7, isNotNull);
      expect(h7!.type, PusoyDosHandType.threeOfAKind);
      expect(h9, isNotNull);
      expect(h9!.beats(h7), isTrue);
      expect(h7.beats(h9), isFalse);
      expect(PusoyDosEvaluator.evaluate(mixed3, rules: rulesOn), isNull);

      final legal = PusoyDosEvaluator.generateLegalPlays(
        hand: [...trips7, ...trips9],
        rules: rulesOn,
      );
      expect(
        legal.any((h) => h.type == PusoyDosHandType.threeOfAKind),
        isTrue,
      );
    });

    test('Two Pair toggle disables 4-card plays when allowTwoPair is false', () {
      const noTwoPair = PusoyDosRules(allowTwoPair: false);
      final twoPair = [
        c(Rank.king, Suit.spades),
        c(Rank.king, Suit.diamonds),
        c(Rank.five, Suit.hearts),
        c(Rank.five, Suit.clubs),
      ];

      expect(PusoyDosEvaluator.evaluate(twoPair, rules: noTwoPair), isNull);
      final validation = PusoyDosEvaluator.validateSelection(
        selected: twoPair,
        tableHand: null,
        requiredCard: null,
        rules: noTwoPair,
      );
      expect(validation.isValid, isFalse);
      expect(validation.message, contains('Two Pair hands disabled'));

      final legal = PusoyDosEvaluator.generateLegalPlays(
        hand: twoPair,
        rules: noTwoPair,
      );
      expect(
        legal.any((h) => h.type == PusoyDosHandType.twoPair),
        isFalse,
      );
    });

    test('2s lose power and revert to standard poker value in all 5-card hands', () {
      // Straights: 10-J-Q-K-A > 3-4-5-6-7 > 2-3-4-5-6 (6-high) > A-2-3-4-5 (5-high)
      final sWheel = PusoyDosEvaluator.evaluate([
        c(Rank.ace, Suit.spades),
        c(Rank.two, Suit.spades),
        c(Rank.three, Suit.hearts),
        c(Rank.four, Suit.clubs),
        c(Rank.five, Suit.diamonds),
      ])!;
      final sSixHigh = PusoyDosEvaluator.evaluate([
        c(Rank.two, Suit.spades),
        c(Rank.three, Suit.hearts),
        c(Rank.four, Suit.clubs),
        c(Rank.five, Suit.diamonds),
        c(Rank.six, Suit.clubs),
      ])!;
      final sSevenHigh = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.diamonds),
        c(Rank.four, Suit.clubs),
        c(Rank.five, Suit.hearts),
        c(Rank.six, Suit.diamonds),
        c(Rank.seven, Suit.diamonds),
      ])!;
      final sBroadway = PusoyDosEvaluator.evaluate([
        c(Rank.ten, Suit.diamonds),
        c(Rank.jack, Suit.clubs),
        c(Rank.queen, Suit.hearts),
        c(Rank.king, Suit.diamonds),
        c(Rank.ace, Suit.diamonds),
      ])!;

      expect(sSixHigh.beats(sWheel), isTrue);
      expect(sSevenHigh.beats(sSixHigh), isTrue);
      expect(sBroadway.beats(sSevenHigh), isTrue);

      // Full House: 3-3-3 beats 2-2-2 (2 is lowest in 5-card hands!)
      final fhTwos = PusoyDosEvaluator.evaluate([
        c(Rank.two, Suit.spades),
        c(Rank.two, Suit.hearts),
        c(Rank.two, Suit.clubs),
        c(Rank.ace, Suit.spades),
        c(Rank.ace, Suit.hearts),
      ])!;
      final fhThrees = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.spades),
        c(Rank.three, Suit.hearts),
        c(Rank.three, Suit.clubs),
        c(Rank.four, Suit.diamonds),
        c(Rank.four, Suit.clubs),
      ])!;
      expect(fhThrees.beats(fhTwos), isTrue);
      expect(fhTwos.beats(fhThrees), isFalse);

      // Quads: 3-3-3-3 beats 2-2-2-2 (2 is lowest in 5-card hands!)
      final quadsTwos = PusoyDosEvaluator.evaluate([
        c(Rank.two, Suit.spades),
        c(Rank.two, Suit.hearts),
        c(Rank.two, Suit.clubs),
        c(Rank.two, Suit.diamonds),
        c(Rank.ace, Suit.spades),
      ])!;
      final quadsThrees = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.spades),
        c(Rank.three, Suit.hearts),
        c(Rank.three, Suit.clubs),
        c(Rank.three, Suit.diamonds),
        c(Rank.four, Suit.diamonds),
      ])!;
      expect(quadsThrees.beats(quadsTwos), isTrue);
      expect(quadsTwos.beats(quadsThrees), isFalse);

      // Flushes: compare highest card descending (2 is lowest, A is highest), NOT suit order!
      final flushAceDiamond = PusoyDosEvaluator.evaluate([
        c(Rank.ace, Suit.diamonds),
        c(Rank.nine, Suit.diamonds),
        c(Rank.seven, Suit.diamonds),
        c(Rank.four, Suit.diamonds),
        c(Rank.three, Suit.diamonds),
      ])!;
      final flushKingSpadeWithTwo = PusoyDosEvaluator.evaluate([
        c(Rank.king, Suit.spades),
        c(Rank.queen, Suit.spades),
        c(Rank.ten, Suit.spades),
        c(Rank.eight, Suit.spades),
        c(Rank.two, Suit.spades),
      ])!;
      expect(flushAceDiamond.beats(flushKingSpadeWithTwo), isTrue);
      expect(flushKingSpadeWithTwo.beats(flushAceDiamond), isFalse);

      // Exact 5-rank tie in Flush breaks by suit order
      final flushAceSpade = PusoyDosEvaluator.evaluate([
        c(Rank.ace, Suit.spades),
        c(Rank.nine, Suit.spades),
        c(Rank.seven, Suit.spades),
        c(Rank.four, Suit.spades),
        c(Rank.three, Suit.spades),
      ])!;
      expect(flushAceSpade.beats(flushAceDiamond), isTrue);
    });

    test('Reverse Suit Order flips suits to Diamonds > Clubs > Hearts > Spades', () {
      const rev = PusoyDosRules(reverseSuitOrder: true);
      expect(rev.suitsHighestToLowest, [
        Suit.diamonds,
        Suit.clubs,
        Suit.hearts,
        Suit.spades,
      ]);
      expect(rev.lowestPossibleCard, c(Rank.three, Suit.spades));
      expect(rev.highestPossibleCard, c(Rank.two, Suit.diamonds));

      final threeS = PusoyDosEvaluator.evaluate([c(Rank.three, Suit.spades)], rules: rev)!;
      final threeH = PusoyDosEvaluator.evaluate([c(Rank.three, Suit.hearts)], rules: rev)!;
      final threeC = PusoyDosEvaluator.evaluate([c(Rank.three, Suit.clubs)], rules: rev)!;
      final threeD = PusoyDosEvaluator.evaluate([c(Rank.three, Suit.diamonds)], rules: rev)!;
      expect(threeH.beats(threeS), isTrue);
      expect(threeC.beats(threeH), isTrue);
      expect(threeD.beats(threeC), isTrue);

      // Pair tie-break flips so K♦ K♠ beats K♣ K♥
      final pDia = PusoyDosEvaluator.evaluate(
        [c(Rank.king, Suit.diamonds), c(Rank.king, Suit.spades)],
        rules: rev,
      )!;
      final pClub = PusoyDosEvaluator.evaluate(
        [c(Rank.king, Suit.clubs), c(Rank.king, Suit.hearts)],
        rules: rev,
      )!;
      expect(pDia.beats(pClub), isTrue);

      // Exact 5-rank Flush tie breaks by reversed suit order (♦ > ♠)
      final flushD = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.diamonds),
        c(Rank.five, Suit.diamonds),
        c(Rank.seven, Suit.diamonds),
        c(Rank.nine, Suit.diamonds),
        c(Rank.jack, Suit.diamonds),
      ], rules: rev)!;
      final flushS = PusoyDosEvaluator.evaluate([
        c(Rank.three, Suit.spades),
        c(Rank.five, Suit.spades),
        c(Rank.seven, Suit.spades),
        c(Rank.nine, Suit.spades),
        c(Rank.jack, Suit.spades),
      ], rules: rev)!;
      expect(flushD.beats(flushS), isTrue);
    });

    test('Pusoy Extra Scoring Bonuses OFF gives pure 1-pt-per-row scoring (no Scoops, Naturals, or Royalties)', () {
      const noBonuses = PusoyRules(
        enableScoopBonus: false,
        enableNaturals: false,
        enableRoyalties: false,
      );

      final strongWithQuads = PusoyArrangement(
        front: [
          c(Rank.ace, Suit.spades),
          c(Rank.ace, Suit.hearts),
          c(Rank.king, Suit.clubs),
        ],
        middle: [
          c(Rank.ten, Suit.spades),
          c(Rank.jack, Suit.spades),
          c(Rank.queen, Suit.spades),
          c(Rank.king, Suit.spades),
          c(Rank.two, Suit.spades),
        ],
        back: [
          c(Rank.nine, Suit.spades),
          c(Rank.nine, Suit.hearts),
          c(Rank.nine, Suit.clubs),
          c(Rank.nine, Suit.diamonds),
          c(Rank.three, Suit.hearts),
        ],
      );
      final weak = PusoyArrangement(
        front: [
          c(Rank.two, Suit.diamonds),
          c(Rank.four, Suit.clubs),
          c(Rank.seven, Suit.hearts),
        ],
        middle: [
          c(Rank.three, Suit.spades),
          c(Rank.three, Suit.diamonds),
          c(Rank.six, Suit.clubs),
          c(Rank.eight, Suit.hearts),
          c(Rank.jack, Suit.diamonds),
        ],
        back: [
          c(Rank.five, Suit.spades),
          c(Rank.five, Suit.hearts),
          c(Rank.ten, Suit.clubs),
          c(Rank.ten, Suit.diamonds),
          c(Rank.queen, Suit.clubs),
        ],
      );

      final results = PusoyScorer.scoreRound(
        [
          PusoyPlayerSubmission(
            playerId: 0,
            playerName: 'P1',
            arrangement: strongWithQuads,
          ),
          PusoyPlayerSubmission(
            playerId: 1,
            playerName: 'P2',
            arrangement: weak,
          ),
        ],
        rules: noBonuses,
      );

      // Wins all 3 rows = +3 only (no +3 Scoop, no +4 Back Quads Royalty)
      expect(results[0].totalPoints, 3);
      expect(results[1].totalPoints, -3);

      // Foul penalty without scoop bonus or royalties is -3 (not -6)
      final fouled = PusoyArrangement(
        front: weak.front,
        middle: weak.back,
        back: weak.middle,
      );
      final foulResults = PusoyScorer.scoreRound(
        [
          PusoyPlayerSubmission(
            playerId: 0,
            playerName: 'P1',
            arrangement: strongWithQuads,
          ),
          PusoyPlayerSubmission(
            playerId: 1,
            playerName: 'P2',
            arrangement: fouled,
          ),
        ],
        rules: noBonuses,
      );
      expect(foulResults[0].totalPoints, 3);
      expect(foulResults[1].totalPoints, -3);

      // Dragon hand does not declare Natural when enableNaturals is false
      final dragonHand = [
        for (final r in Rank.values) c(r, Suit.spades),
      ];
      final aiArr = PusoyAI.arrangeBest(dragonHand, rules: noBonuses);
      expect(aiArr.declaredNatural, isNull);
    });

    testWidgets('PusoyRulesScreen master switch turns off all extra bonuses back to HomeScreen', (tester) async {
      await tester.pumpWidget(const PusoyArenaApp());
      await tester.tap(find.text('PUSOY'));
      await tester.pumpAndSettle();
      expect(find.text('PUSOY RULES'), findsOneWidget);

      await tester.tap(find.text('PUSOY RULES'));
      await tester.pumpAndSettle();
      expect(find.text('EXTRA SCORING BONUSES'), findsOneWidget);

      // 4 switches: Master All Bonuses + Scoop + Naturals + Royalties
      final switches = find.byType(Switch);
      expect(switches, findsNWidgets(4));

      // Tap master switch (index 0) to turn ALL bonuses OFF
      await tester.tap(switches.at(0));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('ACTIVE SCORING: PURE 1 PT / ROW'), findsOneWidget);

      await tester.tap(find.text('APPLY'));
      await tester.pumpAndSettle();
      expect(find.text('Bonuses: OFF (Pure 1 pt/row)'), findsOneWidget);
    });
  });
}

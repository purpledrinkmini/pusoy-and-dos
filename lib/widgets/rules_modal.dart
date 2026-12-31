import 'package:material_ui/material_ui.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';
import 'playing_card_widget.dart';

void showRulesModal(
  BuildContext context, {
  required bool fourColor,
  PusoyDosRules pusoyDosRules = const PusoyDosRules(),
}) {
  final suits = pusoyDosRules.suitsHighestToLowest;
  final suitLines = [
    for (var i = 0; i < suits.length; i++)
      '${i + 1}. ${suits[i].name} (${suits[i].symbol})${i == 0 ? ' — Highest' : (i == suits.length - 1 ? ' — Lowest' : '')}',
  ].join('\n');

  final lowestCard = pusoyDosRules.lowestPossibleCard.shortLabel;
  final highestCard = pusoyDosRules.highestPossibleCard.shortLabel;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.82,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, controller) {
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: AppColors.borderBright,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: AppColors.gold),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'RULES & HAND RANKINGS',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.border, height: 1),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.all(20),
                  children: [
                    _sectionTitle(
                      pusoyDosRules.reverseSuitOrder
                          ? 'SUIT RANKING (REVERSED)'
                          : 'SUIT RANKING (TOP TO BOTTOM)',
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.gold, width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: SuitRankPill(
                              fourColor: fourColor,
                              reverseSuitOrder: pusoyDosRules.reverseSuitOrder,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            suitLines,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _sectionTitle('PUSOY DOS RULES'),
                    const SizedBox(height: 8),
                    _ruleCard(
                      title: 'Card Rank Order',
                      body:
                          'Single / Pair / 3-Kind / 2-Pair: 2 (Highest) > A > K > Q > J > 10 > 9 > 8 > 7 > 6 > 5 > 4 > 3 (Lowest).\n'
                          'In 5-Card Hands: 2s revert to standard poker value (A highest, 2 lowest).\n'
                          'Lowest card is $lowestCard; highest single card is $highestCard.\n'
                          'The player holding $lowestCard (or lowest dealt card) leads first and must include it.',
                    ),
                    const SizedBox(height: 10),
                    _ruleCard(
                      title: 'Playable Hands',
                      accent: AppColors.green,
                      body:
                          '• SINGLE (1 card)\n'
                          '• PAIR (2 cards of same rank)\n'
                          '${pusoyDosRules.allowThreeOfAKind ? '• THREE OF A KIND (3 cards of same rank — ENABLED)\n' : ''}'
                          '${pusoyDosRules.allowTwoPair ? '• TWO PAIR (4 cards: two distinct pairs — ENABLED)\n' : ''}'
                          '• 5-CARD HANDS (standard poker ranks, A high / 2 low):\n'
                          '    1. Straight (A-2-3-4-5 = 5-high, 2-3-4-5-6 = 6-high … 10-J-Q-K-A = A-high)\n'
                          '    2. Flush (ranked by highest card descending, NOT suit order)\n'
                          '    3. Full House (3 of a kind + pair)\n'
                          '    4. Four of a Kind + 1 kicker\n'
                          '    5. Straight Flush\n\n'
                          'Toggle 3-Card Hands, Two Pair, Reverse Suit Order, or ≤3 Card Alerts anytime on the Pusoy Dos Rules page.',
                    ),
                    const SizedBox(height: 10),
                    _ruleCard(
                      title: 'Moving Cards in Hand',
                      body:
                          'Long-press and drag any card in your hand to reorder it anywhere you want, or toggle MOVE mode in the action bar to tap-move cards effortlessly.',
                    ),
                    const SizedBox(height: 20),
                    _sectionTitle('PUSOY (13-CARD CHINESE POKER)'),
                    const SizedBox(height: 8),
                    _ruleCard(
                      title: '3-Row Arrangement',
                      accent: AppColors.cyan,
                      body:
                          'Arrange your 13 cards into:\n'
                          '• FRONT (Top): 3 cards\n'
                          '• MIDDLE: 5 cards\n'
                          '• BACK (Bottom): 5 cards\n\n'
                          'Rule: BACK ≥ MIDDLE ≥ FRONT (standard poker ranks A high, suit tie-break ♠ > ♥ > ♣ > ♦). Violating this order is a FOUL (-6 pts vs each valid player).',
                    ),
                    const SizedBox(height: 10),
                    _ruleCard(
                      title: 'Scoring, Scoops & Naturals',
                      body:
                          '• Each row won vs an opponent: +1 pt (lost: -1 pt)\n'
                          '• SCOOP (win all 3 rows vs an opponent): +3 bonus pts\n'
                          '• Royalties: Front Trips (+3), Mid Full House (+2), Mid Quads (+8), Mid SF (+10), Back Quads (+4), Back SF (+5)\n'
                          '• Naturals: Dragon (+13), Six Pairs (+3), Three Flushes (+3)',
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

Widget _sectionTitle(String text) {
  return Text(
    text,
    style: const TextStyle(
      color: AppColors.gold,
      fontSize: 13,
      fontWeight: FontWeight.w900,
      letterSpacing: 1.4,
    ),
  );
}

Widget _ruleCard({
  required String title,
  required String body,
  Color accent = AppColors.borderBright,
}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: accent, width: 1.3),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
      ],
    ),
  );
}

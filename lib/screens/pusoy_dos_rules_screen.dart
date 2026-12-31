import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';
import '../widgets/playing_card_widget.dart';

/// Dedicated Pusoy Dos Rules & Settings Page allowing toggles for:
/// 1. 3-Card Hand Playability (Three of a Kind / Trips)
/// 2. Reverse Suit Order (♦ > ♣ > ♥ > ♠ vs default ♠ > ♥ > ♣ > ♦)
class PusoyDosRulesScreen extends StatefulWidget {
  const PusoyDosRulesScreen({
    super.key,
    required this.initialRules,
    required this.fourColor,
    this.isInActiveMatch = false,
  });

  final PusoyDosRules initialRules;
  final bool fourColor;
  final bool isInActiveMatch;

  @override
  State<PusoyDosRulesScreen> createState() => _PusoyDosRulesScreenState();
}

class _PusoyDosRulesScreenState extends State<PusoyDosRulesScreen> {
  late PusoyDosRules _rules;

  @override
  void initState() {
    super.initState();
    _rules = widget.initialRules;
  }

  void _saveAndClose() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(_rules);
  }

  @override
  Widget build(BuildContext context) {
    final suits = _rules.suitsHighestToLowest;
    final lowest = _rules.lowestPossibleCard;
    final highest = _rules.highestPossibleCard;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_rules);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: _saveAndClose,
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: const Text(
            'PUSOY DOS RULES',
            style: TextStyle(
              color: AppColors.gold,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          actions: [
            TextButton(
              onPressed: _saveAndClose,
              child: const Text(
                'APPLY',
                style: TextStyle(
                  color: AppColors.green,
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1.5),
            child: Divider(color: AppColors.border, height: 1.5),
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  const Text(
                    'CUSTOM RULE TOGGLES',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Toggle 1: 3-Card Hand Playability (Three of a Kind)
                  _buildToggleCard(
                    icon: Icons.filter_3_rounded,
                    accent: AppColors.green,
                    title: '3-Card Hands (Three of a Kind)',
                    subtitle: _rules.allowThreeOfAKind
                        ? 'ENABLED — Triples (e.g. 7♠ 7♥ 7♣) are playable.'
                        : 'DISABLED — 3-card hands are not playable.',
                    value: _rules.allowThreeOfAKind,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(allowThreeOfAKind: v);
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  // Toggle 2: Two Pair Playability (4 Cards)
                  _buildToggleCard(
                    icon: Icons.filter_4_rounded,
                    accent: AppColors.gold,
                    title: 'Two Pair Hands (4 Cards)',
                    subtitle: _rules.allowTwoPair
                        ? 'ENABLED — Two distinct pairs (e.g. K♠ K♦ + 5♥ 5♣) are playable.'
                        : 'DISABLED — 4-card Two Pair hands are not playable.',
                    value: _rules.allowTwoPair,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(allowTwoPair: v);
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  // Toggle 2: Reverse Suit Order
                  _buildToggleCard(
                    icon: Icons.swap_vert_circle_rounded,
                    accent: AppColors.cyan,
                    title: 'Reverse Suit Order',
                    subtitle: _rules.reverseSuitOrder
                        ? 'REVERSED — Diamonds (♦) highest down to Spades (♠) lowest. Starter: 3♠, Top card: 2♦.'
                        : 'DEFAULT — Spades (♠) highest down to Diamonds (♦) lowest. Starter: 3♦, Top card: 2♠.',
                    value: _rules.reverseSuitOrder,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(reverseSuitOrder: v);
                      });
                    },
                  ),

                  const SizedBox(height: 12),

                  // Toggle 3: Highlight Players with 3 Cards or Less
                  _buildToggleCard(
                    icon: Icons.warning_amber_rounded,
                    accent: AppColors.red,
                    title: 'Highlight Low Cards (≤ 3 Cards)',
                    subtitle: _rules.highlightLowCards
                        ? 'ENABLED — Highlights any player in bright red alert when they have 3 cards or fewer left.'
                        : 'DISABLED — No red low-card warning highlight when players reach 3 cards or fewer.',
                    value: _rules.highlightLowCards,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(highlightLowCards: v);
                      });
                    },
                  ),

                  if (widget.isInActiveMatch) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cyanBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cyan),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline_rounded,
                              color: AppColors.cyan, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Rule changes apply immediately to the active game when you tap APPLY.',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // Live Active Suit Ranking Preview
                  const Text(
                    'ACTIVE SUIT RANKING (TOP TO BOTTOM)',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _rules.reverseSuitOrder
                            ? AppColors.cyan
                            : AppColors.gold,
                        width: 1.8,
                      ),
                    ),
                    child: Column(
                      children: [
                        SuitRankPill(
                          fourColor: widget.fourColor,
                          reverseSuitOrder: _rules.reverseSuitOrder,
                        ),
                        const SizedBox(height: 12),
                        for (var i = 0; i < suits.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: i == 0
                                        ? AppColors.gold
                                        : AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        color: i == 0
                                            ? Colors.black
                                            : AppColors.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  suits[i].symbol,
                                  style: TextStyle(
                                    color: AppColors.suitOnDark(
                                      suits[i],
                                      fourColor: widget.fourColor,
                                    ),
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  suits[i].name,
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Spacer(),
                                if (i == 0)
                                  const Text(
                                    'HIGHEST',
                                    style: TextStyle(
                                      color: AppColors.gold,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  )
                                else if (i == suits.length - 1)
                                  const Text(
                                    'LOWEST',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        const Divider(color: AppColors.border, height: 1),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Text(
                              'Lowest Card: ${lowest.shortLabel}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Highest Card: ${highest.shortLabel}',
                              style: const TextStyle(
                                color: AppColors.gold,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 22),

                  // Active Playable Hands Overview
                  const Text(
                    'PLAYABLE HANDS SUMMARY',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _handPill('SINGLE (1)', enabled: true),
                      _handPill('PAIR (2)', enabled: true),
                      _handPill(
                        '3-OF-A-KIND (3)',
                        enabled: _rules.allowThreeOfAKind,
                      ),
                      _handPill(
                        'TWO PAIR (4)',
                        enabled: _rules.allowTwoPair,
                      ),
                      _handPill('5-CARD HANDS (5)', enabled: true),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // Reference Details
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PUSOY DOS QUICK REFERENCE',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '• Single / Pair / 3-Kind / 2-Pair Rank: 2 (High) > A > K > Q > J > 10 > 9 > 8 > 7 > 6 > 5 > 4 > 3 (Low).\n'
                          '• 5-Card Hands Rank: 2s revert to standard poker value (A high, 2 low) — e.g. 10–A is the top straight, A–5 is 5-high, and 2–6 is 6-high.\n'
                          '• Flush Comparison: Ranked by highest card descending (A high, 2 low), NOT suit order (suit only breaks an exact 5-rank tie).\n'
                          '• Opening Play: Holder of ${lowest.shortLabel} (or lowest dealt card) leads first and must include it.\n'
                          '• Moving Cards in Hand: Long-press & drag any card to reorder your hand, or tap MOVE.',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  SizedBox(
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _saveAndClose,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 22),
                      label: const Text('SAVE & APPLY RULES'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggleCard({
    required IconData icon,
    required Color accent,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: value ? accent.withValues(alpha: 0.13) : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value ? accent : AppColors.borderBright,
          width: value ? 2.2 : 1.4,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: value ? accent : AppColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              color: value ? Colors.black : AppColors.textSecondary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeThumbColor: Colors.black,
            activeTrackColor: accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _handPill(String label, {required bool enabled}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: enabled ? AppColors.greenBg : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: enabled ? AppColors.green : AppColors.border,
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            enabled ? Icons.check_circle_rounded : Icons.block_rounded,
            size: 15,
            color: enabled ? AppColors.green : AppColors.textMuted,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: enabled ? AppColors.green : AppColors.textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w900,
              decoration: enabled ? null : TextDecoration.lineThrough,
            ),
          ),
        ],
      ),
    );
  }
}

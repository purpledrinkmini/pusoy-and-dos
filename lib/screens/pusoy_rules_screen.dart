import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';

/// Dedicated Pusoy (13-Card) Rules & Scoring Bonuses Settings Page.
class PusoyRulesScreen extends StatefulWidget {
  const PusoyRulesScreen({
    super.key,
    required this.initialRules,
    this.isInActiveMatch = false,
  });

  final PusoyRules initialRules;
  final bool isInActiveMatch;

  @override
  State<PusoyRulesScreen> createState() => _PusoyRulesScreenState();
}

class _PusoyRulesScreenState extends State<PusoyRulesScreen> {
  late PusoyRules _rules;

  @override
  void initState() {
    super.initState();
    _rules = widget.initialRules;
  }

  void _saveAndClose() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(_rules);
  }

  void _setAllBonuses(bool enabled) {
    HapticFeedback.selectionClick();
    setState(() {
      _rules = PusoyRules(
        enableScoopBonus: enabled,
        enableNaturals: enabled,
        enableRoyalties: enabled,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final pureMode = !_rules.anyBonusEnabled;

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
            'PUSOY RULES',
            style: TextStyle(
              color: AppColors.cyan,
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
                    'EXTRA SCORING BONUSES',
                    style: TextStyle(
                      color: AppColors.gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Master Toggle: Turn ALL Extra Scoring Bonuses ON/OFF in 1 tap
                  _buildToggleCard(
                    icon: Icons.auto_awesome_rounded,
                    accent: AppColors.gold,
                    title: 'Extra Scoring Bonuses (All)',
                    subtitle: pureMode
                        ? 'OFF — Pure 1-point-per-row scoring only (no Scoops, Naturals, or Royalties).'
                        : (_rules.allBonusesEnabled
                            ? 'ON — Scoops, Naturals, and Royalties are all active.'
                            : 'CUSTOM — Tap to turn all extra bonuses ON or OFF together.'),
                    value: _rules.anyBonusEnabled,
                    onChanged: _setAllBonuses,
                  ),

                  const SizedBox(height: 18),
                  const Text(
                    'INDIVIDUAL BONUS TOGGLES',
                    style: TextStyle(
                      color: AppColors.cyan,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Individual Toggle 1: Scoop Bonus
                  _buildToggleCard(
                    icon: Icons.bolt_rounded,
                    accent: AppColors.green,
                    title: 'Scoop Bonus (+3)',
                    subtitle: _rules.enableScoopBonus
                        ? 'ENABLED — Winning all 3 rows vs an opponent awards +3 bonus (Foul = -6).'
                        : 'DISABLED — Winning all 3 rows scores +3 (1 per row) with no extra bonus (Foul = -3).',
                    value: _rules.enableScoopBonus,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(enableScoopBonus: v);
                      });
                    },
                  ),

                  const SizedBox(height: 10),

                  // Individual Toggle 2: Natural Hands
                  _buildToggleCard(
                    icon: Icons.stars_rounded,
                    accent: AppColors.cyan,
                    title: 'Natural Hands',
                    subtitle: _rules.enableNaturals
                        ? 'ENABLED — Dragon (+13), Six Pairs (+3), and Three Flushes (+3) can be declared.'
                        : 'DISABLED — No instant Natural declarations; all 13 cards play row-by-row.',
                    value: _rules.enableNaturals,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(enableNaturals: v);
                      });
                    },
                  ),

                  const SizedBox(height: 10),

                  // Individual Toggle 3: Hand Royalties
                  _buildToggleCard(
                    icon: Icons.workspace_premium_rounded,
                    accent: AppColors.amber,
                    title: 'Hand Royalties',
                    subtitle: _rules.enableRoyalties
                        ? 'ENABLED — Front Trips (+3), Mid Full House (+2)/Quads (+8)/SF (+10), Back Quads (+4)/SF (+5).'
                        : 'DISABLED — No extra royalty points for Trips, Full Houses, Quads, or Straight Flushes.',
                    value: _rules.enableRoyalties,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _rules = _rules.copyWith(enableRoyalties: v);
                      });
                    },
                  ),

                  if (widget.isInActiveMatch) ...[
                    const SizedBox(height: 12),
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
                              'Changes apply immediately to this round\'s showdown when you tap APPLY.',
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

                  const SizedBox(height: 20),

                  // Active Scoring Summary Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: pureMode ? AppColors.green : AppColors.cyan,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pureMode
                              ? 'ACTIVE SCORING: PURE 1 PT / ROW'
                              : 'ACTIVE SCORING SUMMARY',
                          style: TextStyle(
                            color: pureMode ? AppColors.green : AppColors.cyan,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '• Win / Lose a Row: +1 pt / -1 pt (Tie: 0)\n'
                          '• Foul Penalty: ${_rules.enableScoopBonus ? '-6 pts (-3 rows + -3 scoop)' : '-3 pts (loses all 3 rows, no scoop penalty)'}\n'
                          '• Scoop Bonus: ${_rules.enableScoopBonus ? '+3 pts for winning all 3 rows' : 'OFF'}\n'
                          '• Naturals: ${_rules.enableNaturals ? 'ON (Dragon +13, 6 Pairs +3, 3 Flushes +3)' : 'OFF'}\n'
                          '• Royalties: ${_rules.enableRoyalties ? 'ON (Front Trips, Mid FH/Quads/SF, Back Quads/SF)' : 'OFF'}',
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
}

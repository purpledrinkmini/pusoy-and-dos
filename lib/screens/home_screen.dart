import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';
import '../widgets/playing_card_widget.dart';
import '../widgets/rules_modal.dart';
import 'pusoy_dos_rules_screen.dart';
import 'pusoy_dos_screen.dart';
import 'pusoy_rules_screen.dart';
import 'pusoy_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  GameType _gameType = GameType.pusoyDos;
  PlayMode _playMode = PlayMode.vsCpu;
  int _playerCount = 4;
  bool _fourColorDeck = true;
  PusoyDosRules _pusoyDosRules = const PusoyDosRules();
  PusoyRules _pusoyRules = const PusoyRules();
  int _pusoyTotalRounds = 3; // 0 = Endless

  final List<TextEditingController> _nameControllers = [
    TextEditingController(text: 'Player 1'),
    TextEditingController(text: 'Player 2'),
    TextEditingController(text: 'Player 3'),
    TextEditingController(text: 'Player 4'),
  ];

  // In Pass & Play, players can optionally mix Humans and CPUs (all Human by default)
  final List<bool> _passAndPlayCpuFlags = [false, false, false, false];

  @override
  void dispose() {
    for (final c in _nameControllers) {
      c.dispose();
    }
    super.dispose();
  }

  List<PlayerConfig> _buildPlayers() {
    final list = <PlayerConfig>[];
    if (_playMode == PlayMode.vsCpu) {
      list.add(const PlayerConfig(id: 0, name: 'You', isCpu: false));
      for (var i = 1; i < _playerCount; i++) {
        list.add(PlayerConfig(id: i, name: 'CPU $i', isCpu: true));
      }
    } else {
      for (var i = 0; i < _playerCount; i++) {
        final isCpu = i == 0 ? false : _passAndPlayCpuFlags[i];
        final rawName = _nameControllers[i].text.trim();
        final defaultName = isCpu ? 'CPU $i' : 'Player ${i + 1}';
        list.add(PlayerConfig(
          id: i,
          name: rawName.isEmpty ? defaultName : rawName,
          isCpu: isCpu,
        ));
      }
    }
    return list;
  }

  Future<void> _openPusoyDosRulesPage() async {
    HapticFeedback.selectionClick();
    final updated = await Navigator.of(context).push<PusoyDosRules>(
      MaterialPageRoute(
        builder: (_) => PusoyDosRulesScreen(
          initialRules: _pusoyDosRules,
          fourColor: _fourColorDeck,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _pusoyDosRules = updated);
    }
  }

  Future<void> _openPusoyRulesPage() async {
    HapticFeedback.selectionClick();
    final updated = await Navigator.of(context).push<PusoyRules>(
      MaterialPageRoute(
        builder: (_) => PusoyRulesScreen(
          initialRules: _pusoyRules,
        ),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _pusoyRules = updated);
    }
  }

  void _startMatch() {
    HapticFeedback.mediumImpact();
    final config = GameConfig(
      gameType: _gameType,
      playMode: _playMode,
      players: _buildPlayers(),
      fourColorDeck: _fourColorDeck,
      pusoyDosRules: _pusoyDosRules,
      pusoyRules: _pusoyRules,
      pusoyTotalRounds: _pusoyTotalRounds,
    );

    final Widget screen = _gameType == GameType.pusoyDos
        ? PusoyDosScreen(config: config)
        : PusoyScreen(config: config);

    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showReversedSuits =
        _gameType == GameType.pusoyDos && _pusoyDosRules.reverseSuitOrder;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              children: [
                // App Hero Header
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withValues(alpha: 0.35),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _pusoyDosRules.highestPossibleCard.shortLabel,
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PUSOY & DOS',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                              letterSpacing: 0.6,
                            ),
                          ),
                          Text(
                            'by purpledrinkmini • High-Contrast Card Arena',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: () => showRulesModal(
                        context,
                        fourColor: _fourColorDeck,
                        pusoyDosRules: _pusoyDosRules,
                      ),
                      style: IconButton.styleFrom(
                        side: const BorderSide(
                          color: AppColors.borderBright,
                          width: 1.5,
                        ),
                      ),
                      icon: const Icon(
                        Icons.menu_book_rounded,
                        color: AppColors.gold,
                      ),
                      tooltip: 'Quick Reference',
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Suit Ranking & 4-Color High-Contrast Banner
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: showReversedSuits
                          ? AppColors.cyan
                          : AppColors.borderBright,
                      width: 1.4,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            showReversedSuits
                                ? 'SUIT RANK (REVERSED)'
                                : 'SUIT RANKING',
                            style: TextStyle(
                              color: showReversedSuits
                                  ? AppColors.cyan
                                  : AppColors.gold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const Spacer(),
                          SuitRankPill(
                            fourColor: _fourColorDeck,
                            reverseSuitOrder: showReversedSuits,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          const Icon(
                            Icons.contrast_rounded,
                            color: AppColors.cyan,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              '4-Color High-Contrast Suits',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch(
                            value: _fourColorDeck,
                            activeThumbColor: Colors.black,
                            activeTrackColor: AppColors.cyan,
                            onChanged: (v) {
                              HapticFeedback.selectionClick();
                              setState(() => _fourColorDeck = v);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 1. Choose Game
                _sectionLabel('1. SELECT GAME'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _choiceCard(
                        selected: _gameType == GameType.pusoyDos,
                        accent: AppColors.gold,
                        badge: 'BIG TWO',
                        title: 'PUSOY DOS',
                        subtitle: _pusoyDosRules.playableHandsBullet,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _gameType = GameType.pusoyDos);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _choiceCard(
                        selected: _gameType == GameType.pusoy,
                        accent: AppColors.cyan,
                        badge: '13-CARD',
                        title: 'PUSOY',
                        subtitle: 'Front (3) • Mid (5) • Back (5)',
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _gameType = GameType.pusoy);
                        },
                      ),
                    ),
                  ],
                ),

                // Dedicated Pusoy Dos Rules Page Launcher OR Pusoy Rounds Picker
                const SizedBox(height: 12),
                if (_gameType == GameType.pusoyDos)
                  InkWell(
                    onTap: _openPusoyDosRulesPage,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: (_pusoyDosRules.allowThreeOfAKind ||
                                  !_pusoyDosRules.allowTwoPair ||
                                  _pusoyDosRules.reverseSuitOrder)
                              ? AppColors.cyan
                              : AppColors.gold,
                          width: 1.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: AppColors.gold,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'PUSOY DOS RULES',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '3-Card: ${_pusoyDosRules.allowThreeOfAKind ? 'ON' : 'OFF'} • 2-Pair: ${_pusoyDosRules.allowTwoPair ? 'ON' : 'OFF'} • Suits: ${_pusoyDosRules.reverseSuitOrder ? 'Reversed' : 'Default'} • ≤3 Alert: ${_pusoyDosRules.highlightLowCards ? 'ON' : 'OFF'}',
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.gold,
                            size: 24,
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  InkWell(
                    onTap: _openPusoyRulesPage,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _pusoyRules.allBonusesEnabled
                              ? AppColors.cyan
                              : AppColors.gold,
                          width: 1.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.cyan.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: AppColors.cyan,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'PUSOY RULES',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _pusoyRules.shortSummary,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.cyan,
                            size: 24,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderBright, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.repeat_rounded,
                              color: AppColors.cyan,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'PUSOY ROUNDS BEFORE RESTART',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            if (_pusoyTotalRounds > 0) ...[
                              IconButton(
                                onPressed: _pusoyTotalRounds > 1
                                    ? () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _pusoyTotalRounds -= 1);
                                      }
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                                color: AppColors.gold,
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Fewer rounds',
                              ),
                              Text(
                                '$_pusoyTotalRounds',
                                style: const TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              IconButton(
                                onPressed: _pusoyTotalRounds < 20
                                    ? () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _pusoyTotalRounds += 1);
                                      }
                                    : null,
                                icon: const Icon(Icons.add_circle_outline),
                                color: AppColors.gold,
                                visualDensity: VisualDensity.compact,
                                tooltip: 'More rounds',
                              ),
                            ] else
                              const Text(
                                'ENDLESS',
                                style: TextStyle(
                                  color: AppColors.cyan,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final r in [1, 3, 5, 10, 0])
                              ChoiceChip(
                                label: Text(
                                  r == 0 ? '∞ Endless' : '$r ${r == 1 ? 'Rd' : 'Rds'}',
                                  style: TextStyle(
                                    color: _pusoyTotalRounds == r
                                        ? Colors.black
                                        : AppColors.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                selected: _pusoyTotalRounds == r,
                                selectedColor: AppColors.cyan,
                                backgroundColor: AppColors.surfaceElevated,
                                side: BorderSide(
                                  color: _pusoyTotalRounds == r
                                      ? AppColors.cyan
                                      : AppColors.borderBright,
                                ),
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _pusoyTotalRounds = r);
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // 2. Play Mode
                _sectionLabel('2. PLAY MODE'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _choiceCard(
                        selected: _playMode == PlayMode.vsCpu,
                        accent: AppColors.green,
                        badge: 'SOLO',
                        title: '1P vs CPU',
                        subtitle: 'You vs smart AI opponents',
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _playMode = PlayMode.vsCpu);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _choiceCard(
                        selected: _playMode == PlayMode.passAndPlay,
                        accent: AppColors.gold,
                        badge: 'LOCAL',
                        title: 'PASS & PLAY',
                        subtitle: '2 to 4 players on 1 device',
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _playMode = PlayMode.passAndPlay);
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 3. Player Count & Roster
                _sectionLabel('3. PLAYERS (UP TO 4)'),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border, width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Total Seats:',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          for (final count in [2, 3, 4]) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: ChoiceChip(
                                label: Text(
                                  '$count P',
                                  style: TextStyle(
                                    color: _playerCount == count
                                        ? Colors.black
                                        : AppColors.textPrimary,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                selected: _playerCount == count,
                                selectedColor: AppColors.gold,
                                backgroundColor: AppColors.surfaceElevated,
                                side: BorderSide(
                                  color: _playerCount == count
                                      ? AppColors.gold
                                      : AppColors.borderBright,
                                ),
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _playerCount = count);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (_playMode == PlayMode.passAndPlay) ...[
                        const SizedBox(height: 12),
                        const Divider(color: AppColors.border, height: 1),
                        const SizedBox(height: 10),
                        for (var i = 0; i < _playerCount; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.borderBright,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${i + 1}',
                                      style: const TextStyle(
                                        color: AppColors.gold,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 40,
                                    child: TextField(
                                      controller: _nameControllers[i],
                                      enabled: i == 0 || !_passAndPlayCpuFlags[i],
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      decoration: InputDecoration(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        filled: true,
                                        fillColor: AppColors.bg,
                                        hintText: _passAndPlayCpuFlags[i]
                                            ? 'CPU $i'
                                            : 'Player ${i + 1}',
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          borderSide: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          borderSide: const BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (i == 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.greenBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: AppColors.green,
                                      ),
                                    ),
                                    child: const Text(
                                      'HUMAN',
                                      style: TextStyle(
                                        color: AppColors.green,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  )
                                else
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _passAndPlayCpuFlags[i] =
                                            !_passAndPlayCpuFlags[i];
                                        if (_passAndPlayCpuFlags[i]) {
                                          _nameControllers[i].text = 'CPU $i';
                                        } else {
                                          _nameControllers[i].text =
                                              'Player ${i + 1}';
                                        }
                                      });
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _passAndPlayCpuFlags[i]
                                            ? AppColors.cyanBg
                                            : AppColors.greenBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: _passAndPlayCpuFlags[i]
                                              ? AppColors.cyan
                                              : AppColors.green,
                                        ),
                                      ),
                                      child: Text(
                                        _passAndPlayCpuFlags[i]
                                            ? 'CPU'
                                            : 'HUMAN',
                                        style: TextStyle(
                                          color: _passAndPlayCpuFlags[i]
                                              ? AppColors.cyan
                                              : AppColors.green,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ] else ...[
                        const SizedBox(height: 8),
                        Text(
                          'You vs ${_playerCount - 1} Smart CPU opponent${_playerCount > 2 ? 's' : ''} (13 cards each)',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Start Match CTA
                SizedBox(
                  height: 58,
                  child: ElevatedButton.icon(
                    onPressed: _startMatch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.green,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 6,
                      shadowColor: AppColors.green.withValues(alpha: 0.45),
                      textStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 28),
                    label: Text(
                      'START ${_gameType.title.toUpperCase()}',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.gold,
        fontSize: 12,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
    );
  }

  Widget _choiceCard({
    required bool selected,
    required Color accent,
    required String badge,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.14) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? accent : AppColors.border,
            width: selected ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? accent : AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      color: selected ? Colors.black : AppColors.textSecondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: selected ? accent : AppColors.textMuted,
                  size: 20,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

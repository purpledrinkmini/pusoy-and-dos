import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../engine/pusoy_engine.dart';
import '../models/card_model.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';
import '../widgets/pass_device_overlay.dart';
import '../widgets/playing_card_widget.dart';
import 'pusoy_rules_screen.dart';

enum _PusoyRowTarget { front, middle, back }

class PusoyScreen extends StatefulWidget {
  const PusoyScreen({super.key, required this.config});

  final GameConfig config;

  @override
  State<PusoyScreen> createState() => _PusoyScreenState();
}

class _PusoyScreenState extends State<PusoyScreen> {
  late bool _fourColor;
  late PusoyRules _rules;
  int _roundNumber = 1;
  late List<int> _cumulativeScores;

  // Dealt 13-card hands per player
  late List<List<PlayingCard>> _dealtHands;
  final Map<int, PusoyArrangement> _submissions = {};

  // Active human player arranging right now
  late List<int> _humanQueue;
  int _humanQueuePos = 0;
  bool _showingPrivacyShield = false;
  bool _inShowdown = false;
  List<PusoyPlayerRoundResult> _roundResults = [];

  // Working arrangement for the active human player
  final List<PlayingCard> _front = [];
  final List<PlayingCard> _middle = [];
  final List<PlayingCard> _back = [];
  final List<PlayingCard> _tray = [];
  _PusoyRowTarget _activeTarget = _PusoyRowTarget.back;
  PusoyNaturalType? _detectedNatural;

  @override
  void initState() {
    super.initState();
    _fourColor = widget.config.fourColorDeck;
    _rules = widget.config.pusoyRules;
    _cumulativeScores = List<int>.filled(widget.config.players.length, 0);
    _startNewRound();
  }

  Future<void> _openRulesPage() async {
    HapticFeedback.selectionClick();
    final updated = await Navigator.of(context).push<PusoyRules>(
      MaterialPageRoute(
        builder: (_) => PusoyRulesScreen(
          initialRules: _rules,
          isInActiveMatch: true,
        ),
      ),
    );
    if (updated != null && updated != _rules && mounted) {
      setState(() {
        _rules = updated;
        for (var i = 0; i < widget.config.players.length; i++) {
          if (widget.config.players[i].isCpu) {
            _submissions[i] = PusoyAI.arrangeBest(_dealtHands[i], rules: _rules);
          }
        }
        if (_humanQueue.isNotEmpty && _humanQueuePos < _humanQueue.length) {
          final activeIdx = _humanQueue[_humanQueuePos];
          _detectedNatural = _rules.enableNaturals
              ? PusoyEvaluator.detectNatural(_dealtHands[activeIdx])
              : null;
        }
      });
    }
  }

  void _startNewRound() {
    final deck = Deck.shuffled(Random());
    final count = widget.config.players.length;
    _dealtHands = List.generate(count, (i) {
      final hand = deck.sublist(i * 13, (i + 1) * 13);
      hand.sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));
      return hand;
    });

    _submissions.clear();
    _roundResults = [];
    _inShowdown = false;

    // Pre-compute CPU arrangements immediately
    _humanQueue = [];
    for (var i = 0; i < count; i++) {
      if (widget.config.players[i].isCpu) {
        _submissions[i] = PusoyAI.arrangeBest(_dealtHands[i], rules: _rules);
      } else {
        _humanQueue.add(i);
      }
    }

    _humanQueuePos = 0;
    if (_humanQueue.isEmpty) {
      _finishShowdown();
    } else {
      _loadHumanWorkspace(_humanQueue[0]);
      setState(() {
        _showingPrivacyShield = widget.config.needsPrivacyShield;
      });
    }
  }

  void _loadHumanWorkspace(int playerIdx) {
    final cards = List<PlayingCard>.from(_dealtHands[playerIdx])
      ..sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));
    _front.clear();
    _middle.clear();
    _back.clear();
    _tray
      ..clear()
      ..addAll(cards);
    _activeTarget = _PusoyRowTarget.back;
    _detectedNatural =
        _rules.enableNaturals ? PusoyEvaluator.detectNatural(cards) : null;
  }

  PusoyArrangement get _currentArrangement => PusoyArrangement(
        front: List<PlayingCard>.from(_front),
        middle: List<PlayingCard>.from(_middle),
        back: List<PlayingCard>.from(_back),
      );

  void _tapTrayCard(PlayingCard card) {
    HapticFeedback.selectionClick();
    setState(() {
      // Place into active target row if space remains, otherwise next available row
      if (!_tryAddToRow(_activeTarget, card)) {
        for (final fallback in [
          _PusoyRowTarget.back,
          _PusoyRowTarget.middle,
          _PusoyRowTarget.front,
        ]) {
          if (_tryAddToRow(fallback, card)) {
            _activeTarget = fallback;
            break;
          }
        }
      }
      _autoAdvanceTarget();
    });
  }

  bool _tryAddToRow(_PusoyRowTarget row, PlayingCard card) {
    final targetList = _rowList(row);
    final limit = row == _PusoyRowTarget.front ? 3 : 5;
    if (targetList.length >= limit) return false;
    _tray.remove(card);
    targetList.add(card);
    targetList.sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));
    return true;
  }

  void _autoAdvanceTarget() {
    final limit = _activeTarget == _PusoyRowTarget.front ? 3 : 5;
    if (_rowList(_activeTarget).length < limit) return;
    if (_back.length < 5) {
      _activeTarget = _PusoyRowTarget.back;
    } else if (_middle.length < 5) {
      _activeTarget = _PusoyRowTarget.middle;
    } else if (_front.length < 3) {
      _activeTarget = _PusoyRowTarget.front;
    }
  }

  List<PlayingCard> _rowList(_PusoyRowTarget row) {
    switch (row) {
      case _PusoyRowTarget.front:
        return _front;
      case _PusoyRowTarget.middle:
        return _middle;
      case _PusoyRowTarget.back:
        return _back;
    }
  }

  void _removeCardFromRow(_PusoyRowTarget row, PlayingCard card) {
    HapticFeedback.selectionClick();
    setState(() {
      _rowList(row).remove(card);
      _tray.add(card);
      _tray.sort((a, b) => b.pusoyPower.compareTo(a.pusoyPower));
      _activeTarget = row;
    });
  }

  void _autoArrange() {
    HapticFeedback.mediumImpact();
    final pIdx = _humanQueue[_humanQueuePos];
    final best = PusoyAI.arrangeBest(_dealtHands[pIdx], rules: _rules);
    setState(() {
      _tray.clear();
      _front
        ..clear()
        ..addAll(best.front);
      _middle
        ..clear()
        ..addAll(best.middle);
      _back
        ..clear()
        ..addAll(best.back);
    });
  }

  void _swapMiddleAndBack() {
    HapticFeedback.selectionClick();
    setState(() {
      final temp = List<PlayingCard>.from(_middle);
      _middle
        ..clear()
        ..addAll(_back);
      _back
        ..clear()
        ..addAll(temp);
    });
  }

  void _resetWorkspace() {
    HapticFeedback.selectionClick();
    setState(() {
      _loadHumanWorkspace(_humanQueue[_humanQueuePos]);
    });
  }

  Future<void> _lockInArrangement({PusoyNaturalType? natural}) async {
    final pIdx = _humanQueue[_humanQueuePos];

    PusoyArrangement arr;
    if (natural != null && _rules.enableNaturals) {
      final sorted = List<PlayingCard>.from(_dealtHands[pIdx])
        ..sort((a, b) => a.pusoyPower.compareTo(b.pusoyPower));
      arr = PusoyArrangement(
        front: sorted.sublist(0, 3),
        middle: sorted.sublist(3, 8),
        back: sorted.sublist(8, 13),
        declaredNatural: natural,
      );
    } else {
      arr = _currentArrangement;
      if (!arr.isComplete) return;

      if (arr.isFoul) {
        final foulText = _rules.enableScoopBonus
            ? 'Your rows violate Back ≥ Middle ≥ Front. Submitting a foul loses all 3 rows + Scoop (-6 pts) to valid opponents. Submit anyway?'
            : 'Your rows violate Back ≥ Middle ≥ Front. Submitting a foul loses all 3 rows (-3 pts) to valid opponents. Submit anyway?';
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.red, width: 2),
            ),
            title: const Text(
              'FOUL HAND WARNING',
              style: TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w900,
              ),
            ),
            content: Text(
              foulText,
              style: const TextStyle(color: AppColors.textPrimary),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text(
                  'FIX HAND',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text(
                  'SUBMIT FOUL',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }
    }

    HapticFeedback.mediumImpact();
    _submissions[pIdx] = arr;

    if (_humanQueuePos + 1 < _humanQueue.length) {
      setState(() {
        _humanQueuePos += 1;
        _loadHumanWorkspace(_humanQueue[_humanQueuePos]);
        _showingPrivacyShield = widget.config.needsPrivacyShield;
      });
    } else {
      _finishShowdown();
    }
  }

  void _finishShowdown() {
    final subs = <PusoyPlayerSubmission>[];
    for (var i = 0; i < widget.config.players.length; i++) {
      subs.add(PusoyPlayerSubmission(
        playerId: i,
        playerName: widget.config.players[i].name,
        arrangement: _submissions[i]!,
      ));
    }

    final results = PusoyScorer.scoreRound(subs, rules: _rules);
    for (final r in results) {
      _cumulativeScores[r.submission.playerId] += r.totalPoints;
    }

    HapticFeedback.heavyImpact();
    setState(() {
      _roundResults = results;
      _inShowdown = true;
      _showingPrivacyShield = false;
    });
  }

  int get _totalRounds => widget.config.pusoyTotalRounds;
  bool get _isFinalRound => _totalRounds > 0 && _roundNumber >= _totalRounds;
  String get _roundLabel =>
      _totalRounds > 0 ? 'ROUND $_roundNumber / $_totalRounds' : 'ROUND $_roundNumber';

  @override
  Widget build(BuildContext context) {
    if (_inShowdown) {
      return _buildShowdownScreen();
    }

    final activeIdx = _humanQueue[_humanQueuePos];
    final activePlayer = widget.config.players[activeIdx];

    if (_showingPrivacyShield) {
      return Scaffold(
        body: SafeArea(
          child: PassDeviceOverlay(
            playerName: activePlayer.name,
            badgeText: 'PUSOY • $_roundLabel',
            subtitle:
                'Arrange your 13 cards into Front (3), Middle (5), and Back (5) privately.',
            onReveal: () {
              HapticFeedback.mediumImpact();
              setState(() => _showingPrivacyShield = false);
            },
          ),
        ),
      );
    }

    final arr = _currentArrangement;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(activePlayer.name),
            if (_detectedNatural != null) _buildNaturalBanner(_detectedNatural!),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                children: [
                  _buildRowBox(
                    target: _PusoyRowTarget.front,
                    title: 'FRONT (3)',
                    limit: 3,
                    cards: _front,
                    eval: arr.frontEval,
                    isFoulRow: !arr.isFrontValidVsMiddle,
                  ),
                  const SizedBox(height: 8),
                  _buildRowBox(
                    target: _PusoyRowTarget.middle,
                    title: 'MIDDLE (5)',
                    limit: 5,
                    cards: _middle,
                    eval: arr.middleEval,
                    isFoulRow:
                        !arr.isFrontValidVsMiddle || !arr.isMiddleValidVsBack,
                  ),
                  const SizedBox(height: 8),
                  _buildRowBox(
                    target: _PusoyRowTarget.back,
                    title: 'BACK (5)',
                    limit: 5,
                    cards: _back,
                    eval: arr.backEval,
                    isFoulRow: !arr.isMiddleValidVsBack,
                  ),
                  const SizedBox(height: 8),
                  _buildValidationBanner(arr),
                ],
              ),
            ),
            if (_tray.isNotEmpty) _buildTraySection(),
            _buildBottomControls(arr),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(String playerName) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1.2)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PUSOY • $playerName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.cyan,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '$_roundLabel • Back ≥ Mid ≥ Front',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SuitRankPill(fourColor: _fourColor, compact: true),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _fourColor = !_fourColor);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: _fourColor ? AppColors.cyanBg : AppColors.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _fourColor ? AppColors.cyan : AppColors.borderBright,
                ),
              ),
              child: Text(
                _fourColor ? '4C' : '2C',
                style: TextStyle(
                  color: _fourColor ? AppColors.cyan : AppColors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _openRulesPage,
            icon: const Icon(Icons.tune_rounded, color: AppColors.gold),
            visualDensity: VisualDensity.compact,
            tooltip: 'Pusoy Rules',
          ),
        ],
      ),
    );
  }

  Widget _buildNaturalBanner(PusoyNaturalType natural) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.gold, width: 2),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_awesome_rounded, color: AppColors.gold, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'NATURAL DETECTED: ${natural.label} (+${natural.points} pts)',
              style: const TextStyle(
                color: AppColors.gold,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => _lockInArrangement(natural: natural),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 32),
            ),
            child: const Text(
              'DECLARE',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRowBox({
    required _PusoyRowTarget target,
    required String title,
    required int limit,
    required List<PlayingCard> cards,
    required PusoyRowHand? eval,
    required bool isFoulRow,
  }) {
    final isActive = _activeTarget == target;
    final borderColor = isFoulRow
        ? AppColors.red
        : isActive
            ? AppColors.gold
            : AppColors.borderBright;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _activeTarget = target);
      },
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isFoulRow
              ? AppColors.redBg.withValues(alpha: 0.5)
              : (isActive
                  ? AppColors.gold.withValues(alpha: 0.08)
                  : AppColors.surface),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: isActive || isFoulRow ? 2.2 : 1.3,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isFoulRow
                        ? AppColors.red
                        : (isActive ? AppColors.gold : AppColors.surfaceElevated),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isFoulRow
                          ? Colors.white
                          : (isActive ? Colors.black : AppColors.textPrimary),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${cards.length}/$limit',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (eval != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isFoulRow ? AppColors.redBg : AppColors.cyanBg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isFoulRow ? AppColors.red : AppColors.cyan,
                      ),
                    ),
                    child: Text(
                      eval.description,
                      style: TextStyle(
                        color: isFoulRow
                            ? const Color(0xFFFCA5A5)
                            : AppColors.cyan,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  )
                else
                  Text(
                    isActive ? 'TAP CARDS BELOW TO PLACE' : 'Tap to target',
                    style: TextStyle(
                      color: isActive ? AppColors.gold : AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 78,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    for (var i = 0; i < limit; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      if (i < cards.length)
                        PlayingCardWidget(
                          card: cards[i],
                          size: CardVisualSize.row,
                          fourColor: _fourColor,
                          onTap: () => _removeCardFromRow(target, cards[i]),
                        )
                      else
                        Container(
                          width: 54,
                          height: 76,
                          decoration: BoxDecoration(
                            color: AppColors.bg,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: isActive
                                  ? AppColors.gold.withValues(alpha: 0.6)
                                  : AppColors.border,
                              width: 1.5,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.add_rounded,
                              color: AppColors.borderBright,
                              size: 20,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidationBanner(PusoyArrangement arr) {
    if (!arr.isComplete) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          'Place remaining ${_tray.length} card${_tray.length == 1 ? '' : 's'} (tap placed cards to remove)',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    if (arr.isFoul) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.redBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.red, width: 1.8),
        ),
        child: const Row(
          children: [
            Icon(Icons.error_rounded, color: AppColors.red, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'FOUL HAND! Back must beat or tie Middle, and Middle must beat or tie Front.',
                style: TextStyle(
                  color: Color(0xFFFCA5A5),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.greenBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.green, width: 1.8),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: AppColors.green, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              arr.royaltyBonusFor(_rules) > 0
                  ? 'VALID ARRANGEMENT! (+${arr.royaltyBonusFor(_rules)} Royalty Bonus)'
                  : 'VALID ARRANGEMENT! Ready to Lock In.',
              style: const TextStyle(
                color: AppColors.green,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _moveCardInTray(PlayingCard dragged, PlayingCard target) {
    if (dragged == target) return;
    final fromIdx = _tray.indexOf(dragged);
    final toIdx = _tray.indexOf(target);
    if (fromIdx == -1 || toIdx == -1 || fromIdx == toIdx) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tray.removeAt(fromIdx);
      _tray.insert(toIdx, dragged);
    });
  }

  Widget _buildTraySection() {
    final split = _tray.length > 7 ? (_tray.length / 2).ceil() : _tray.length;
    final row1 = _tray.sublist(0, split);
    final row2 = split < _tray.length ? _tray.sublist(split) : <PlayingCard>[];

    Widget buildReorderableTrayCard(PlayingCard card) {
      return DragTarget<PlayingCard>(
        onWillAcceptWithDetails: (details) => details.data != card,
        onAcceptWithDetails: (details) => _moveCardInTray(details.data, card),
        builder: (ctx, candidateData, rejectedData) {
          final isHover = candidateData.isNotEmpty;
          final child = AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            padding: isHover ? const EdgeInsets.only(left: 6) : EdgeInsets.zero,
            decoration: isHover
                ? const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: AppColors.cyan, width: 3.5),
                    ),
                  )
                : null,
            child: PlayingCardWidget(
              card: card,
              size: CardVisualSize.hand,
              fourColor: _fourColor,
              highlighted: isHover,
              onTap: () => _tapTrayCard(card),
            ),
          );
          return LongPressDraggable<PlayingCard>(
            data: card,
            delay: const Duration(milliseconds: 180),
            hapticFeedbackOnStart: true,
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(
                scale: 1.12,
                child: PlayingCardWidget(
                  card: card,
                  size: CardVisualSize.hand,
                  fourColor: _fourColor,
                  selected: true,
                ),
              ),
            ),
            childWhenDragging: Opacity(
              opacity: 0.25,
              child: PlayingCardWidget(
                card: card,
                size: CardVisualSize.hand,
                fourColor: _fourColor,
              ),
            ),
            child: child,
          );
        },
      );
    }

    Widget buildRow(List<PlayingCard> cards) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                buildReorderableTrayCard(cards[i]),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1.5)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildRow(row1),
          if (row2.isNotEmpty) buildRow(row2),
        ],
      ),
    );
  }

  Widget _buildBottomControls(PusoyArrangement arr) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      color: AppColors.bg,
      child: Row(
        children: [
          _smallButton(
            icon: Icons.auto_fix_high_rounded,
            label: 'AUTO',
            accent: AppColors.cyan,
            onPressed: _autoArrange,
          ),
          const SizedBox(width: 6),
          _smallButton(
            icon: Icons.swap_vert_rounded,
            label: 'SWAP',
            accent: AppColors.gold,
            onPressed:
                (_middle.isNotEmpty || _back.isNotEmpty) ? _swapMiddleAndBack : null,
          ),
          const SizedBox(width: 6),
          _smallButton(
            icon: Icons.refresh_rounded,
            label: 'RESET',
            onPressed: _tray.length < 13 ? _resetWorkspace : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: arr.isComplete ? () => _lockInArrangement() : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: arr.isFoul ? AppColors.red : AppColors.green,
                  foregroundColor: arr.isFoul ? Colors.white : Colors.black,
                  disabledBackgroundColor: AppColors.surfaceElevated,
                  disabledForegroundColor: AppColors.textMuted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  arr.isFoul ? Icons.warning_rounded : Icons.lock_rounded,
                  size: 19,
                ),
                label: Text(
                  arr.isFoul ? 'SUBMIT FOUL' : 'LOCK IN HAND',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color accent = AppColors.textPrimary,
  }) {
    return SizedBox(
      height: 48,
      width: 58,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: BorderSide(
            color: onPressed != null ? AppColors.borderBright : AppColors.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: AppColors.surface,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: onPressed != null ? accent : AppColors.textMuted,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: onPressed != null ? accent : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShowdownScreen() {
    final sortedResults = List<PusoyPlayerRoundResult>.from(_roundResults)
      ..sort((a, b) => _isFinalRound
          ? _cumulativeScores[b.submission.playerId]
              .compareTo(_cumulativeScores[a.submission.playerId])
          : b.totalPoints.compareTo(a.totalPoints));

    final bestTotal = _cumulativeScores.reduce((a, b) => a > b ? a : b);
    final champions = <String>[
      for (var i = 0; i < widget.config.players.length; i++)
        if (_cumulativeScores[i] == bestTotal) widget.config.players[i].name,
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  bottom: BorderSide(
                    color: _isFinalRound ? AppColors.green : AppColors.gold,
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.emoji_events_rounded,
                    color: _isFinalRound ? AppColors.green : AppColors.gold,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _isFinalRound
                          ? 'MATCH COMPLETE • $_roundLabel'
                          : 'PUSOY SHOWDOWN • $_roundLabel',
                      style: TextStyle(
                        color: _isFinalRound ? AppColors.green : AppColors.gold,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  SuitRankPill(fourColor: _fourColor, compact: true),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (_isFinalRound)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.greenBg.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.gold, width: 2.5),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.emoji_events_rounded,
                            color: AppColors.gold,
                            size: 40,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            champions.length == 1
                                ? 'CHAMPION: ${champions.first.toUpperCase()}'
                                : 'TIED CHAMPIONS: ${champions.join(' & ').toUpperCase()}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Completed all $_totalRounds ${_totalRounds == 1 ? 'round' : 'rounds'} • Winning Score: ${bestTotal >= 0 ? '+$bestTotal' : '$bestTotal'}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  for (final res in sortedResults) _buildShowdownPlayerCard(res),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        side: const BorderSide(color: AppColors.borderBright),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'LOBBY',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        setState(() {
                          if (_isFinalRound) {
                            _roundNumber = 1;
                            _cumulativeScores = List<int>.filled(
                              widget.config.players.length,
                              0,
                            );
                          } else {
                            _roundNumber += 1;
                          }
                        });
                        _startNewRound();
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        backgroundColor:
                            _isFinalRound ? AppColors.green : AppColors.gold,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(
                        _isFinalRound
                            ? Icons.replay_rounded
                            : Icons.arrow_forward_rounded,
                        size: 20,
                      ),
                      label: Text(
                        _isFinalRound
                            ? 'RESTART MATCH'
                            : (_totalRounds > 0
                                ? 'NEXT ROUND (${_roundNumber + 1}/$_totalRounds)'
                                : 'NEXT ROUND'),
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShowdownPlayerCard(PusoyPlayerRoundResult res) {
    final sub = res.submission;
    final arr = sub.arrangement;
    final total = _cumulativeScores[sub.playerId];
    final deltaStr = res.totalPoints >= 0
        ? '+${res.totalPoints}'
        : '${res.totalPoints}';
    final deltaColor = res.totalPoints > 0
        ? AppColors.green
        : (res.totalPoints < 0 ? AppColors.red : AppColors.textSecondary);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: arr.isFoul
              ? AppColors.red
              : (res.totalPoints > 0 ? AppColors.green : AppColors.borderBright),
          width: 1.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  sub.playerName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (arr.declaredNatural != null)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    arr.declaredNatural!.label,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                )
              else if (arr.isFoul)
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'FOUL',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              Text(
                deltaStr,
                style: TextStyle(
                  color: deltaColor,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  'Total: $total',
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _showdownRow('FRONT', arr.front, arr.frontEval?.description ?? ''),
          const SizedBox(height: 6),
          _showdownRow('MID', arr.middle, arr.middleEval?.description ?? ''),
          const SizedBox(height: 6),
          _showdownRow('BACK', arr.back, arr.backEval?.description ?? ''),
          const SizedBox(height: 8),
          const Divider(color: AppColors.border, height: 1),
          const SizedBox(height: 6),
          for (final m in res.matchups)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Text(
                    'vs ${m.opponentName}: ',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      m.note,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    m.totalDelta >= 0 ? '+${m.totalDelta}' : '${m.totalDelta}',
                    style: TextStyle(
                      color: m.totalDelta > 0
                          ? AppColors.green
                          : (m.totalDelta < 0
                              ? AppColors.red
                              : AppColors.textMuted),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _showdownRow(String label, List<PlayingCard> cards, String desc) {
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  PlayingCardWidget(
                    card: cards[i],
                    size: CardVisualSize.mini,
                    fourColor: _fourColor,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          desc,
          style: const TextStyle(
            color: AppColors.cyan,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

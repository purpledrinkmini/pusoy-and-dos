import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../engine/pusoy_dos_engine.dart';
import '../models/card_model.dart';
import '../models/game_config.dart';
import '../theme/app_theme.dart';
import '../widgets/pass_device_overlay.dart';
import '../widgets/playing_card_widget.dart';
import 'pusoy_dos_rules_screen.dart';

class _MoveLogEntry {
  const _MoveLogEntry({
    required this.playerName,
    required this.summary,
    required this.isPass,
    this.hand,
  });

  final String playerName;
  final String summary;
  final bool isPass;
  final PusoyDosHand? hand;
}

class PusoyDosScreen extends StatefulWidget {
  const PusoyDosScreen({super.key, required this.config});

  final GameConfig config;

  @override
  State<PusoyDosScreen> createState() => _PusoyDosScreenState();
}

class _PusoyDosScreenState extends State<PusoyDosScreen> {
  late bool _fourColor;
  late PusoyDosRules _rules;
  bool _sortBySuit = false;
  int _roundNumber = 1;
  late List<int> _matchWins;

  // Round state
  late List<List<PlayingCard>> _hands;
  int _currentTurn = 0;
  PusoyDosHand? _tableHand;
  int? _lastPlayedBy;
  final Set<int> _passedPlayers = {};
  PlayingCard? _openingRequiredCard;
  bool _isOpeningTurn = true;
  int? _winnerIndex;
  String? _lastTrickWinnerNote;

  // Recent action history (newest first)
  final List<_MoveLogEntry> _history = [];

  // Human interaction state
  final Set<PlayingCard> _selectedCards = {};
  bool _moveMode = false;
  PlayingCard? _cardPickedToMove;
  bool _showingPrivacyShield = false;
  Timer? _cpuTimer;

  @override
  void initState() {
    super.initState();
    _fourColor = widget.config.fourColorDeck;
    _rules = widget.config.pusoyDosRules;
    _matchWins = List<int>.filled(widget.config.players.length, 0);
    _startNewRound();
  }

  @override
  void dispose() {
    _cpuTimer?.cancel();
    super.dispose();
  }

  void _startNewRound() {
    _cpuTimer?.cancel();
    final deck = Deck.shuffled(Random());
    final playerCount = widget.config.players.length;
    _hands = List.generate(playerCount, (i) {
      final slice = deck.sublist(i * 13, (i + 1) * 13);
      _sortHandList(slice);
      return slice;
    });

    // Find holder of lowest card under active suit order (3♦ default, 3♠ when reversed)
    var starter = 0;
    PlayingCard lowestCard = _hands[0].first;
    for (var p = 0; p < playerCount; p++) {
      for (final c in _hands[p]) {
        if (_rules.cardPower(c) < _rules.cardPower(lowestCard)) {
          lowestCard = c;
          starter = p;
        }
      }
    }

    setState(() {
      _currentTurn = starter;
      _tableHand = null;
      _lastPlayedBy = null;
      _passedPlayers.clear();
      _openingRequiredCard = lowestCard;
      _isOpeningTurn = true;
      _winnerIndex = null;
      _lastTrickWinnerNote = null;
      _selectedCards.clear();
      _moveMode = false;
      _cardPickedToMove = null;
      _history.clear();
      _showingPrivacyShield =
          widget.config.needsPrivacyShield && !widget.config.players[starter].isCpu;
    });

    _maybeScheduleCpu();
  }

  void _sortHandList(List<PlayingCard> cards) {
    if (_sortBySuit) {
      cards.sort(_rules.compareCardsBySuit);
    } else {
      cards.sort(_rules.compareCardsByRank);
    }
  }

  void _toggleSort() {
    HapticFeedback.selectionClick();
    setState(() {
      _sortBySuit = !_sortBySuit;
      _sortHandList(_hands[_displayedHandPlayerIndex]);
    });
  }

  void _toggleMoveMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _moveMode = !_moveMode;
      _cardPickedToMove = null;
    });
  }

  void _moveCardInDisplayedHand(PlayingCard dragged, PlayingCard target) {
    if (dragged == target) return;
    final hand = _hands[_displayedHandPlayerIndex];
    final fromIdx = hand.indexOf(dragged);
    final toIdx = hand.indexOf(target);
    if (fromIdx == -1 || toIdx == -1 || fromIdx == toIdx) return;

    HapticFeedback.selectionClick();
    setState(() {
      hand.removeAt(fromIdx);
      hand.insert(toIdx, dragged);
      _cardPickedToMove = null;
    });
  }

  void _nudgePickedCard(int delta) {
    final card = _cardPickedToMove;
    if (card == null) return;
    final hand = _hands[_displayedHandPlayerIndex];
    final idx = hand.indexOf(card);
    if (idx == -1) return;
    final newIdx = idx + delta;
    if (newIdx < 0 || newIdx >= hand.length) return;

    HapticFeedback.selectionClick();
    setState(() {
      hand.removeAt(idx);
      hand.insert(newIdx, card);
    });
  }

  Future<void> _openRulesPage() async {
    HapticFeedback.selectionClick();
    final updated = await Navigator.of(context).push<PusoyDosRules>(
      MaterialPageRoute(
        builder: (_) => PusoyDosRulesScreen(
          initialRules: _rules,
          fourColor: _fourColor,
          isInActiveMatch: true,
        ),
      ),
    );
    if (updated != null && updated != _rules && mounted) {
      setState(() {
        _rules = updated;
        // Re-evaluate current table hand under the updated rules so comparisons stay consistent
        if (_tableHand != null) {
          final reEval = PusoyDosEvaluator.evaluate(
            _tableHand!.cards,
            rules: _rules,
          );
          if (reEval != null) {
            _tableHand = reEval;
          }
        }
        // If still on opening turn, recompute lowest required card for current starter if needed
        if (_isOpeningTurn && _tableHand == null) {
          final starterHand = _hands[_currentTurn];
          if (starterHand.isNotEmpty) {
            var lowest = starterHand.first;
            for (final c in starterHand) {
              if (_rules.cardPower(c) < _rules.cardPower(lowest)) {
                lowest = c;
              }
            }
            _openingRequiredCard = lowest;
          }
        }
      });
    }
  }

  void _maybeScheduleCpu() {
    _cpuTimer?.cancel();
    if (_winnerIndex != null) return;
    final activePlayer = widget.config.players[_currentTurn];
    if (!activePlayer.isCpu) return;

    _cpuTimer = Timer(const Duration(milliseconds: 780), _runCpuTurn);
  }

  void _runCpuTurn() {
    if (!mounted || _winnerIndex != null) return;
    final pIdx = _currentTurn;
    final player = widget.config.players[pIdx];
    if (!player.isCpu) return;

    var minOppCards = 13;
    for (var i = 0; i < _hands.length; i++) {
      if (i != pIdx && _hands[i].length < minOppCards) {
        minOppCards = _hands[i].length;
      }
    }

    final move = PusoyDosAI.chooseMove(
      hand: _hands[pIdx],
      tableHand: _tableHand,
      requiredCard: _isOpeningTurn ? _openingRequiredCard : null,
      minOpponentCards: minOppCards,
      rules: _rules,
    );

    if (move == null) {
      _applyPass(pIdx);
    } else {
      _applyPlay(pIdx, move);
    }
  }

  void _applyPlay(int pIdx, PusoyDosHand hand) {
    final player = widget.config.players[pIdx];
    HapticFeedback.mediumImpact();

    setState(() {
      for (final c in hand.cards) {
        _hands[pIdx].remove(c);
      }
      _tableHand = hand;
      _lastPlayedBy = pIdx;
      _isOpeningTurn = false;
      _openingRequiredCard = null;
      _lastTrickWinnerNote = null;
      _passedPlayers.clear();
      _selectedCards.clear();
      _cardPickedToMove = null;

      _history.insert(
        0,
        _MoveLogEntry(
          playerName: player.name,
          summary: '${hand.title}: ${hand.subtitle}',
          isPass: false,
          hand: hand,
        ),
      );
      if (_history.length > 12) _history.removeLast();

      if (_hands[pIdx].isEmpty) {
        _winnerIndex = pIdx;
        _matchWins[pIdx] += 1;
        _showingPrivacyShield = false;
        _moveMode = false;
        HapticFeedback.heavyImpact();
      } else {
        _advanceTurn();
      }
    });

    _maybeScheduleCpu();
  }

  void _applyPass(int pIdx) {
    if (_tableHand == null) return;
    final player = widget.config.players[pIdx];
    HapticFeedback.selectionClick();

    setState(() {
      _passedPlayers.add(pIdx);
      _selectedCards.clear();
      _cardPickedToMove = null;

      _history.insert(
        0,
        _MoveLogEntry(
          playerName: player.name,
          summary: 'Passed',
          isPass: true,
        ),
      );
      if (_history.length > 12) _history.removeLast();

      _advanceTurn();
    });

    _maybeScheduleCpu();
  }

  void _advanceTurn() {
    final count = widget.config.players.length;
    final next = (_currentTurn + 1) % count;

    if (_lastPlayedBy != null && next == _lastPlayedBy) {
      final winnerName = widget.config.players[_lastPlayedBy!].name;
      _tableHand = null;
      _passedPlayers.clear();
      _lastTrickWinnerNote = '$winnerName won the trick — Free Lead!';
      _currentTurn = _lastPlayedBy!;
    } else {
      _currentTurn = next;
    }

    final nextPlayer = widget.config.players[_currentTurn];
    _showingPrivacyShield =
        widget.config.needsPrivacyShield && !nextPlayer.isCpu;
    if (_showingPrivacyShield) {
      _moveMode = false;
      _cardPickedToMove = null;
    }
  }

  void _onCardTap(PlayingCard card, {required bool canSelectToPlay}) {
    if (_winnerIndex != null || _showingPrivacyShield) return;

    if (_moveMode) {
      HapticFeedback.selectionClick();
      if (_cardPickedToMove == null) {
        setState(() => _cardPickedToMove = card);
      } else if (_cardPickedToMove == card) {
        setState(() => _cardPickedToMove = null);
      } else {
        _moveCardInDisplayedHand(_cardPickedToMove!, card);
      }
      return;
    }

    if (!canSelectToPlay) return;

    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedCards.contains(card)) {
        _selectedCards.remove(card);
      } else {
        if (_selectedCards.length < 5) {
          _selectedCards.add(card);
        }
      }
    });
  }

  void _onHint() {
    if (_winnerIndex != null || widget.config.players[_currentTurn].isCpu) return;
    final suggestion = PusoyDosAI.suggestHint(
      hand: _hands[_currentTurn],
      tableHand: _tableHand,
      requiredCard: _isOpeningTurn ? _openingRequiredCard : null,
      rules: _rules,
    );
    HapticFeedback.selectionClick();
    if (suggestion == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No beating hand available — tap PASS',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          duration: Duration(milliseconds: 1400),
          backgroundColor: AppColors.surfaceElevated,
        ),
      );
      return;
    }
    setState(() {
      _moveMode = false;
      _cardPickedToMove = null;
      _selectedCards
        ..clear()
        ..addAll(suggestion);
    });
  }

  void _onPlayPressed() {
    final validation = PusoyDosEvaluator.validateSelection(
      selected: _selectedCards.toList(),
      tableHand: _tableHand,
      requiredCard: _isOpeningTurn ? _openingRequiredCard : null,
      rules: _rules,
    );
    if (!validation.isValid || validation.hand == null) return;
    _applyPlay(_currentTurn, validation.hand!);
  }

  int get _displayedHandPlayerIndex {
    if (!widget.config.needsPrivacyShield) {
      final firstHuman = widget.config.players.indexWhere((p) => !p.isCpu);
      return firstHuman >= 0 ? firstHuman : 0;
    }
    return _currentTurn;
  }

  @override
  Widget build(BuildContext context) {
    final activePlayer = widget.config.players[_currentTurn];
    final isHumanTurn = !activePlayer.isCpu && _winnerIndex == null;
    final displayedIdx = _displayedHandPlayerIndex;
    final displayedHand = _hands[displayedIdx];

    final validation = isHumanTurn
        ? PusoyDosEvaluator.validateSelection(
            selected: _selectedCards.toList(),
            tableHand: _tableHand,
            requiredCard: _isOpeningTurn ? _openingRequiredCard : null,
            rules: _rules,
          )
        : null;

    if (_showingPrivacyShield && _winnerIndex == null) {
      final tableBadge = _tableHand != null
          ? 'LAST PLAY: ${_tableHand!.title} — ${_tableHand!.subtitle}'
          : (_isOpeningTurn && _openingRequiredCard != null
              ? 'OPENING TURN — INCLUDE ${_openingRequiredCard!.shortLabel}'
              : 'FREE LEAD — YOUR CONTROL');
      return Scaffold(
        body: SafeArea(
          child: PassDeviceOverlay(
            playerName: activePlayer.name,
            badgeText: tableBadge,
            subtitle:
                '${_hands[_currentTurn].length} cards in hand • Make sure other players aren\'t peeking!',
            onReveal: () {
              HapticFeedback.mediumImpact();
              setState(() => _showingPrivacyShield = false);
            },
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildTopBar(),
                _buildPlayersBar(),
                // CENTERPIECE: HIGH-CONTRAST LAST HAND THROWN ARENA
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                    child: Column(
                      children: [
                        _buildLastHandThrownArena(),
                        const SizedBox(height: 8),
                        _buildRecentHistoryStrip(),
                      ],
                    ),
                  ),
                ),
                // Live validation / Move mode / CPU status banner
                _buildStatusBanner(
                  activePlayer: activePlayer,
                  isHumanTurn: isHumanTurn,
                  validation: validation,
                ),
                // Player Hand Tray (with Drag-and-Drop & Move Mode Reordering!)
                _buildHandTray(
                  cards: displayedHand,
                  canSelectToPlay: isHumanTurn,
                ),
                // Action Buttons
                _buildActionBar(
                  isHumanTurn: isHumanTurn,
                  canPass: isHumanTurn && _tableHand != null,
                  canPlay: isHumanTurn &&
                      !_moveMode &&
                      (validation?.isValid ?? false),
                ),
              ],
            ),
            if (_winnerIndex != null) _buildWinnerOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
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
            icon: const Icon(Icons.arrow_back_rounded,
                color: AppColors.textPrimary),
            visualDensity: VisualDensity.compact,
            tooltip: 'Back to Lobby',
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PUSOY DOS',
                style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                'R$_roundNumber • ${_rules.allowThreeOfAKind ? '3-Card ON' : 'No 3-Card'}',
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const Spacer(),
          SuitRankPill(
            fourColor: _fourColor,
            compact: true,
            reverseSuitOrder: _rules.reverseSuitOrder,
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _fourColor = !_fourColor);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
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
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: _openRulesPage,
            icon: const Icon(Icons.tune_rounded, color: AppColors.gold),
            visualDensity: VisualDensity.compact,
            tooltip: 'Pusoy Dos Rules',
          ),
        ],
      ),
    );
  }

  Widget _buildPlayersBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      child: Row(
        children: [
          for (var i = 0; i < widget.config.players.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _buildPlayerChip(i)),
          ],
        ],
      ),
    );
  }

  Widget _buildPlayerChip(int index) {
    final p = widget.config.players[index];
    final count = _hands[index].length;
    final isTurn = _currentTurn == index && _winnerIndex == null;
    final isLastThrower = _lastPlayedBy == index && _tableHand != null;
    final hasPassed = _passedPlayers.contains(index);
    final isLowAlert = _rules.highlightLowCards && count <= 3 && count > 0;

    final borderColor = isLowAlert
        ? AppColors.red
        : isTurn
            ? AppColors.gold
            : isLastThrower
                ? AppColors.cyan
                : AppColors.border;

    final cardBg = isLowAlert
        ? AppColors.redBg.withValues(alpha: 0.75)
        : isTurn
            ? AppColors.gold.withValues(alpha: 0.14)
            : AppColors.surface;

    final countBadgeBg = isLowAlert
        ? AppColors.red
        : isTurn
            ? AppColors.gold
            : AppColors.surfaceElevated;

    final countTextColor = isLowAlert
        ? Colors.white
        : isTurn
            ? Colors.black
            : AppColors.textPrimary;

    return Container(
      padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: (isLowAlert || isTurn) ? 2.4 : 1.2,
        ),
        boxShadow: isLowAlert
            ? [
                BoxShadow(
                  color: AppColors.red.withValues(alpha: 0.45),
                  blurRadius: 10,
                  spreadRadius: 0.5,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // HERO TOP: Giant remaining card count (reversed ahead of CPU/Player label!)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: countBadgeBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    color: countTextColor,
                    fontSize: 25,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  count == 1 ? 'CARD' : 'LEFT',
                  style: TextStyle(
                    color: countTextColor.withValues(alpha: 0.82),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          // Secondary: Player / CPU name below the big card count
          Text(
            p.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isLowAlert
                  ? Colors.white
                  : (isTurn ? AppColors.gold : AppColors.textPrimary),
              fontSize: 11.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          // Status indicator
          Center(
            child: isLowAlert
                ? Text(
                    isTurn ? '⚠ LOW • TURN' : '⚠ ≤3 CARDS!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFCA5A5),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  )
                : isTurn
                    ? const Text(
                        '● TURN',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : isLastThrower
                        ? const Text(
                            '★ LAST PLAY',
                            style: TextStyle(
                              color: AppColors.cyan,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          )
                        : hasPassed
                            ? const Text(
                                'PASSED',
                                style: TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : Text(
                                'Wins: ${_matchWins[index]}',
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
          ),
        ],
      ),
    );
  }

  /// HIGH-CONTRAST CENTERPIECE: Shows the LAST HAND / CARD THROWN prominently!
  Widget _buildLastHandThrownArena() {
    final hasTableHand = _tableHand != null;
    final throwerName = _lastPlayedBy != null
        ? widget.config.players[_lastPlayedBy!].name
        : '';

    final frameColor = hasTableHand ? AppColors.gold : AppColors.green;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: frameColor, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: frameColor.withValues(alpha: 0.18),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: frameColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  hasTableHand ? 'LAST HAND THROWN' : 'OPEN TABLE',
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (hasTableHand) ...[
                Expanded(
                  child: Text(
                    'by $throwerName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cyanBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cyan, width: 1.5),
                  ),
                  child: Text(
                    _tableHand!.title,
                    style: const TextStyle(
                      color: AppColors.cyan,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: Text(
                    _isOpeningTurn && _openingRequiredCard != null
                        ? 'Must include ${_openingRequiredCard!.shortLabel}'
                        : 'Free Lead (Control)',
                    style: const TextStyle(
                      color: AppColors.green,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 14),

          if (hasTableHand) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _tableHand!.cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    PlayingCardWidget(
                      card: _tableHand!.cards[i],
                      size: CardVisualSize.showcase,
                      fourColor: _fourColor,
                      highlighted: true,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderBright),
              ),
              child: Text(
                'BEAT THIS: ${_tableHand!.subtitle}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.gold,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.greenBg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.green.withValues(alpha: 0.6),
                  width: 1.5,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _isOpeningTurn && _openingRequiredCard != null
                        ? '${widget.config.players[_currentTurn].name} leads with ${_openingRequiredCard!.shortLabel}'
                        : (_lastTrickWinnerNote ??
                            '${widget.config.players[_currentTurn].name} has Control!'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Play any valid ${_rules.playableHandsSummary}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentHistoryStrip() {
    if (_history.isEmpty) return const SizedBox.shrink();
    final recent = _history.take(3).toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RECENT PLAYS',
            style: TextStyle(
              color: AppColors.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          for (final entry in recent)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1.5),
              child: Row(
                children: [
                  Icon(
                    entry.isPass
                        ? Icons.fast_forward_rounded
                        : Icons.style_rounded,
                    size: 13,
                    color: entry.isPass ? AppColors.textMuted : AppColors.gold,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${entry.playerName}: ',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      entry.summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: entry.isPass
                            ? AppColors.textMuted
                            : AppColors.cyan,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner({
    required PlayerConfig activePlayer,
    required bool isHumanTurn,
    required SelectionValidation? validation,
  }) {
    if (_moveMode) {
      final picked = _cardPickedToMove;
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cyanBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cyan, width: 1.8),
        ),
        child: Row(
          children: [
            const Icon(Icons.open_with_rounded, color: AppColors.cyan, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                picked != null
                    ? 'MOVING ${picked.shortLabel}: Tap destination card or use ◀ ▶'
                    : 'MOVE MODE: Drag any card, or tap a card then tap destination',
                maxLines: 2,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (picked != null) ...[
              IconButton(
                onPressed: () => _nudgePickedCard(-1),
                icon: const Icon(Icons.chevron_left_rounded,
                    color: AppColors.gold),
                visualDensity: VisualDensity.compact,
                tooltip: 'Move Left',
              ),
              IconButton(
                onPressed: () => _nudgePickedCard(1),
                icon: const Icon(Icons.chevron_right_rounded,
                    color: AppColors.gold),
                visualDensity: VisualDensity.compact,
                tooltip: 'Move Right',
              ),
            ],
            TextButton(
              onPressed: _toggleMoveMode,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: const Size(0, 30),
                backgroundColor: AppColors.cyan,
                foregroundColor: Colors.black,
              ),
              child: const Text(
                'DONE',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      );
    }

    Color bg;
    Color border;
    Color textColor;
    IconData icon;
    String text;

    if (!isHumanTurn) {
      bg = AppColors.cyanBg;
      border = AppColors.cyan;
      textColor = AppColors.cyan;
      icon = Icons.smart_toy_rounded;
      text = '${activePlayer.name} is thinking… (hold & drag to organize hand)';
    } else if (_selectedCards.isEmpty) {
      bg = AppColors.surface;
      border = AppColors.borderBright;
      textColor = AppColors.textPrimary;
      icon = Icons.touch_app_rounded;
      text = validation?.message ?? 'Tap cards to select • Hold & drag to move';
    } else if (validation!.isValid) {
      bg = AppColors.greenBg;
      border = AppColors.green;
      textColor = AppColors.green;
      icon = Icons.check_circle_rounded;
      text = validation.message;
    } else {
      bg = AppColors.redBg;
      border = AppColors.red;
      textColor = const Color(0xFFFCA5A5);
      icon = Icons.warning_amber_rounded;
      text = validation.message;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 2, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border, width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, color: textColor, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Two-row crisp responsive hand layout with full drag-and-drop & tap-move reordering!
  Widget _buildHandTray({
    required List<PlayingCard> cards,
    required bool canSelectToPlay,
  }) {
    final split = cards.length > 7 ? (cards.length / 2).ceil() : cards.length;
    final row1 = cards.sublist(0, split);
    final row2 = split < cards.length ? cards.sublist(split) : <PlayingCard>[];

    Widget buildReorderableCard(PlayingCard card) {
      final isSelected = !_moveMode && _selectedCards.contains(card);
      final isPicked = _moveMode && _cardPickedToMove == card;
      final isOpeningHighlight = _isOpeningTurn &&
          _openingRequiredCard == card &&
          canSelectToPlay &&
          !_moveMode;

      return DragTarget<PlayingCard>(
        onWillAcceptWithDetails: (details) => details.data != card,
        onAcceptWithDetails: (details) =>
            _moveCardInDisplayedHand(details.data, card),
        builder: (ctx, candidateData, rejectedData) {
          final isHoverTarget = candidateData.isNotEmpty;

          final cardWidget = AnimatedContainer(
            duration: const Duration(milliseconds: 110),
            padding: isHoverTarget
                ? const EdgeInsets.only(left: 6)
                : EdgeInsets.zero,
            decoration: isHoverTarget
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
              selected: isSelected || isPicked,
              highlighted: isOpeningHighlight || isHoverTarget || _moveMode,
              dimmed: !canSelectToPlay && !_moveMode,
              onTap: () => _onCardTap(card, canSelectToPlay: canSelectToPlay),
            ),
          );

          final feedbackWidget = Material(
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
          );

          final childWhenDragging = Opacity(
            opacity: 0.25,
            child: PlayingCardWidget(
              card: card,
              size: CardVisualSize.hand,
              fourColor: _fourColor,
            ),
          );

          if (_moveMode) {
            return Draggable<PlayingCard>(
              data: card,
              feedback: feedbackWidget,
              childWhenDragging: childWhenDragging,
              child: cardWidget,
            );
          }

          return LongPressDraggable<PlayingCard>(
            data: card,
            delay: const Duration(milliseconds: 180),
            hapticFeedbackOnStart: true,
            feedback: feedbackWidget,
            childWhenDragging: childWhenDragging,
            child: cardWidget,
          );
        },
      );
    }

    Widget buildCardRow(List<PlayingCard> rowCards) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < rowCards.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                buildReorderableCard(rowCards[i]),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(
            color: _moveMode ? AppColors.cyan : AppColors.border,
            width: _moveMode ? 2.2 : 1.5,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          buildCardRow(row1),
          if (row2.isNotEmpty) buildCardRow(row2),
        ],
      ),
    );
  }

  Widget _buildActionBar({
    required bool isHumanTurn,
    required bool canPass,
    required bool canPlay,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
      color: AppColors.bg,
      child: Row(
        children: [
          _smallActionButton(
            icon: Icons.sort_rounded,
            label: _sortBySuit ? 'SUIT' : 'RANK',
            onPressed: _toggleSort,
          ),
          const SizedBox(width: 5),
          _smallActionButton(
            icon: Icons.open_with_rounded,
            label: 'MOVE',
            accent: _moveMode ? Colors.black : AppColors.cyan,
            bgOverride: _moveMode ? AppColors.cyan : null,
            onPressed: _toggleMoveMode,
          ),
          const SizedBox(width: 5),
          _smallActionButton(
            icon: Icons.lightbulb_outline_rounded,
            label: 'HINT',
            accent: AppColors.gold,
            onPressed: isHumanTurn ? _onHint : null,
          ),
          const SizedBox(width: 5),
          _smallActionButton(
            icon: Icons.clear_rounded,
            label: 'CLR',
            onPressed: isHumanTurn && _selectedCards.isNotEmpty
                ? () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedCards.clear());
                  }
                : null,
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: canPass ? () => _applyPass(_currentTurn) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.amber,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: AppColors.surfaceElevated,
                  disabledForegroundColor: AppColors.textMuted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: const Text(
                  'PASS',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: canPlay ? _onPlayPressed : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: AppColors.surfaceElevated,
                  disabledForegroundColor: AppColors.textMuted,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                icon: const Icon(Icons.upload_rounded, size: 19),
                label: const Text(
                  'PLAY',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _smallActionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    Color accent = AppColors.textPrimary,
    Color? bgOverride,
  }) {
    return SizedBox(
      height: 48,
      width: 46,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: BorderSide(
            color: bgOverride ??
                (onPressed != null ? AppColors.borderBright : AppColors.border),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          backgroundColor: bgOverride ?? AppColors.surface,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: onPressed != null ? accent : AppColors.textMuted,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: onPressed != null ? accent : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWinnerOverlay() {
    final winner = widget.config.players[_winnerIndex!];
    return Container(
      color: Colors.black.withValues(alpha: 0.85),
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.gold, width: 2.5),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  color: AppColors.gold,
                  size: 52,
                ),
                const SizedBox(height: 10),
                Text(
                  '${winner.name.toUpperCase()} WINS!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Round $_roundNumber Complete',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < widget.config.players.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: i == _winnerIndex
                          ? AppColors.greenBg
                          : AppColors.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: i == _winnerIndex
                            ? AppColors.green
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.config.players[i].name,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Text(
                          _hands[i].isEmpty
                              ? 'WINNER'
                              : '${_hands[i].length} left',
                          style: TextStyle(
                            color: _hands[i].isEmpty
                                ? AppColors.green
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_matchWins[i]} W',
                            style: const TextStyle(
                              color: AppColors.gold,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                Row(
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
                      child: ElevatedButton(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          setState(() => _roundNumber += 1);
                          _startNewRound();
                        },
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          backgroundColor: AppColors.gold,
                          foregroundColor: Colors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'NEXT ROUND',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

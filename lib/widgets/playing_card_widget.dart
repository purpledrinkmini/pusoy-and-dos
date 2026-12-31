import 'package:material_ui/material_ui.dart';
import '../models/card_model.dart';
import '../theme/app_theme.dart';

enum CardVisualSize {
  mini, // Showdown / compact summaries
  hand, // Player's interactive 13-card tray
  row, // Pusoy 3/5-card rows
  showcase, // Pusoy Dos LARGE "Last Hand Thrown" centerpiece
}

class PlayingCardWidget extends StatelessWidget {
  const PlayingCardWidget({
    super.key,
    required this.card,
    this.size = CardVisualSize.hand,
    this.fourColor = true,
    this.selected = false,
    this.highlighted = false,
    this.dimmed = false,
    this.onTap,
  });

  final PlayingCard card;
  final CardVisualSize size;
  final bool fourColor;
  final bool selected;
  final bool highlighted;
  final bool dimmed;
  final VoidCallback? onTap;

  (double w, double h, double rankFs, double suitFs, double centerFs) _dims() {
    switch (size) {
      case CardVisualSize.mini:
        return (40, 56, 12, 11, 18);
      case CardVisualSize.row:
        return (54, 76, 15, 13, 24);
      case CardVisualSize.hand:
        return (56, 82, 16, 14, 26);
      case CardVisualSize.showcase:
        return (68, 98, 19, 17, 34);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (w, h, rankFs, suitFs, centerFs) = _dims();
    final suitColor = AppColors.suitOnCard(card.suit, fourColor: fourColor);

    final borderColor = selected
        ? AppColors.gold
        : highlighted
            ? AppColors.cyan
            : const Color(0xFF0F172A);
    final borderWidth = selected ? 3.5 : (highlighted ? 3.0 : 2.0);
    final bgColor = selected ? const Color(0xFFFEFCE8) : Colors.white;

    final cardBox = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(0, selected ? -10 : 0, 0),
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(size == CardVisualSize.mini ? 6 : 9),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: [
          if (selected)
            BoxShadow(
              color: AppColors.gold.withValues(alpha: 0.55),
              blurRadius: 10,
              spreadRadius: 1,
            )
          else if (size == CardVisualSize.showcase)
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          else
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
        ],
      ),
      child: Opacity(
        opacity: dimmed ? 0.45 : 1.0,
        child: Stack(
          children: [
            // Top-left crisp index (Rank + Suit)
            Positioned(
              top: size == CardVisualSize.mini ? 2 : 3,
              left: size == CardVisualSize.mini ? 3 : 4,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    card.rank.label,
                    style: TextStyle(
                      color: suitColor,
                      fontSize: rankFs,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                      letterSpacing: card.rank == Rank.ten ? -1.0 : -0.3,
                    ),
                  ),
                  Text(
                    card.suit.symbol,
                    style: TextStyle(
                      color: suitColor,
                      fontSize: suitFs,
                      fontWeight: FontWeight.w900,
                      height: 0.95,
                    ),
                  ),
                ],
              ),
            ),
            // Large unmistakable center suit pip
            Positioned.fill(
              child: Align(
                alignment: size == CardVisualSize.mini
                    ? const Alignment(0.25, 0.35)
                    : const Alignment(0.12, 0.25),
                child: Text(
                  card.suit.symbol,
                  style: TextStyle(
                    color: suitColor,
                    fontSize: centerFs,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
            ),
            // Bottom-right corner rank on showcase cards
            if (size == CardVisualSize.showcase)
              Positioned(
                bottom: 3,
                right: 4,
                child: Text(
                  card.rank.label,
                  style: TextStyle(
                    color: suitColor.withValues(alpha: 0.85),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (onTap == null) return cardBox;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: cardBox,
    );
  }
}

/// Compact high-contrast suit order reference pill: ♠ > ♥ > ♣ > ♦ (or reversed ♦ > ♣ > ♥ > ♠)
class SuitRankPill extends StatelessWidget {
  const SuitRankPill({
    super.key,
    required this.fourColor,
    this.compact = false,
    this.reverseSuitOrder = false,
  });

  final bool fourColor;
  final bool compact;
  final bool reverseSuitOrder;

  @override
  Widget build(BuildContext context) {
    final fs = compact ? 12.0 : 14.0;
    final ordered = reverseSuitOrder
        ? Suit.highestToLowest.reversed.toList()
        : Suit.highestToLowest;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: reverseSuitOrder ? AppColors.cyan : AppColors.borderBright,
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < ordered.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Text(
                  '>',
                  style: TextStyle(
                    color: AppColors.gold,
                    fontSize: fs - 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            Text(
              ordered[i].symbol,
              style: TextStyle(
                color: AppColors.suitOnDark(
                  ordered[i],
                  fourColor: fourColor,
                ),
                fontSize: fs + 2,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
            if (!compact) ...[
              const SizedBox(width: 2),
              Text(
                ordered[i].name[0],
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: fs - 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

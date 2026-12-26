import 'package:flutter/material.dart';

import 'ad_placements.dart';

/// The in-house promo as a piece of the layout rather than an interruption.
///
/// Deliberately not a banner ad: it uses the app's own type and colours, names
/// what it is promoting, and says "Promoted" instead of pretending to be
/// editorial content.
class PromoCard extends StatelessWidget {
  const PromoCard({
    super.key,
    required this.promo,
    this.onTap,
    this.dense = false,
    this.margin = const EdgeInsets.fromLTRB(16, 4, 16, 12),
  });

  final AdPromo promo;
  final VoidCallback? onTap;

  /// Dense drops the body copy, for the pause panel and list rows.
  final bool dense;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x22FFFFFF)),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF241426), Color(0xFF121018)],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                dense ? 12 : 16,
                16,
                dense ? 12 : 16,
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final copy = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          // Both halves can give way: at the cards' narrowest
                          // the "PROMOTED" chip alone was wider than the row.
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x33E0405F),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'PROMOTED',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 9,
                                  letterSpacing: .8,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFFF9FB0),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              promo.kicker,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                letterSpacing: .3,
                                color: Color(0xFFB9B9C8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        promo.headline,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: dense ? 14 : 16,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                      if (!dense) ...[
                        const SizedBox(height: 4),
                        Text(
                          promo.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: Color(0xFFA9A9BB),
                          ),
                        ),
                      ],
                    ],
                  );
                  final cta = Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0405F),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      promo.cta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  );
                  // A card this narrow has no room for the button beside the
                  // copy, so it drops below instead of squeezing both.
                  if (box.maxWidth < 260) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [copy, const SizedBox(height: 12), cta],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: copy),
                      const SizedBox(width: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 132),
                        child: cta,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

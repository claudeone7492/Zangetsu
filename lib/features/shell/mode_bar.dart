import 'package:flutter/material.dart';

import '../../core/mode/content_mode.dart';
import '../../core/ui/frosted_surface.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/zmode/zmode_prefs.dart';
import '../../l10n/l10n.dart';

typedef ModeChoice = ({
  String Function(BuildContext) label,
  IconData icon,
  ContentMode mode,
  StreamKind kind,
});

/// The things the centre button can switch to. Movie/TV shares the
/// `anime` content mode and differs by [StreamKind]. Shorts is its own
/// content mode: picking it fills Home with the short-drama sources' own rows
/// (a browse surface), while the dock's Reels tab stays the autoplaying feed.
final List<ModeChoice> modeChoices = [
  (
    label: (c) => c.l10n.modeAnime,
    icon: Icons.play_circle_outline_rounded,
    mode: ContentMode.anime,
    kind: StreamKind.anime,
  ),
  (
    label: (c) => c.l10n.modeMovieTv,
    icon: Icons.movie_outlined,
    mode: ContentMode.anime,
    kind: StreamKind.movie,
  ),
  (
    label: (c) => c.l10n.modeManga,
    icon: Icons.auto_stories_outlined,
    mode: ContentMode.manga,
    kind: StreamKind.anime,
  ),
  (
    label: (c) => c.l10n.modeNovel,
    icon: Icons.menu_book_outlined,
    mode: ContentMode.novel,
    kind: StreamKind.anime,
  ),
  (
    label: (c) => c.l10n.shorts,
    icon: Icons.bolt_outlined,
    mode: ContentMode.shorts,
    kind: StreamKind.anime,
  ),
];

IconData iconForMode(ContentMode mode, StreamKind kind) => modeChoices
    .firstWhere(
      (c) => c.mode == mode && (mode != ContentMode.anime || c.kind == kind),
    )
    .icon;

/// The floating bar above the dock. Hidden (and untappable) when [open] is
/// false; slides up when true.
class ModeBar extends StatelessWidget {
  const ModeBar({
    super.key,
    required this.open,
    required this.current,
    required this.onPicked,
    required this.onMusic,
    required this.onAudiobooks,
    required this.onRadio,
    required this.onLiveTv,
  });

  final bool open;
  final (ContentMode, StreamKind) current;

  final void Function(ContentMode mode, StreamKind kind) onPicked;

  /// Opens Music. Like Live TV it is a screen rather than a content mode, so it
  /// carries no [ContentMode] and is never "selected". It sits ahead of Live TV
  /// because that is the order of the content list the bar mirrors.
  final VoidCallback onMusic;

  /// Opens Audiobooks and Radio — the two other listening destinations, in the
  /// order the media list keeps them: Music, Audiobooks, Radio, Live TV.
  final VoidCallback onAudiobooks;
  final VoidCallback onRadio;

  /// Opens the Live TV destination. It is a screen, not a content mode, so it
  /// carries no [ContentMode] and is never "selected" — but the user's content
  /// list reads Anime / Movie / Manga / Novel / Shorts / Music / Live TV, so the
  /// bar offers it beside the modes just as the liquid dock's menu does.
  final VoidCallback onLiveTv;

  /// The screen destinations, in the order the media list keeps them. Live TV
  /// closes the row: it is the one the user asked to find last.
  List<_Destination> _destinations(BuildContext context) => [
    (
      label: context.l10n.music,
      icon: Icons.music_note_outlined,
      onTap: onMusic,
    ),
    (
      label: context.l10n.audiobooks,
      icon: Icons.headphones_outlined,
      onTap: onAudiobooks,
    ),
    (label: context.l10n.radio, icon: Icons.radio_outlined, onTap: onRadio),
    (
      label: context.l10n.liveTv,
      icon: Icons.live_tv_outlined,
      onTap: onLiveTv,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !open,
      child: AnimatedSlide(
        offset: open ? Offset.zero : const Offset(0, 0.35),
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: open ? 1 : 0,
          duration: const Duration(milliseconds: 200),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // Match the bottom dock's glass while this selector is visible.
            child: FakeFrost(
              borderRadius: BorderRadius.circular(20),
              opacity: 0.55,
              blur: true,
              blurSigma: 14,
              padding: const EdgeInsets.all(6),
              // Two rows: the content modes it switches between, then the
              // destinations that are screens. One row of nine would have
              // ellipsised every label on a phone.
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      for (final c in modeChoices)
                        Expanded(
                          child: _Choice(
                            label: c.label(context),
                            icon: c.icon,
                            selected:
                                c.mode == current.$1 &&
                                (c.mode != ContentMode.anime ||
                                    c.kind == current.$2),
                            onTap: () => onPicked(c.mode, c.kind),
                          ),
                        ),
                    ],
                  ),
                  const _RowRule(),
                  Row(
                    children: [
                      for (final d in _destinations(context))
                        Expanded(
                          child: _Choice(
                            label: d.label,
                            icon: d.icon,
                            selected: false,
                            onTap: d.onTap,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

typedef _Destination = ({String label, IconData icon, VoidCallback onTap});

/// The hairline between the two rows — the bar's own glass, so the rule is the
/// only thing that reads as chrome.
class _RowRule extends StatelessWidget {
  const _RowRule();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Container(
      height: 1,
      color: AppColors.textSecondary.withValues(alpha: 0.15),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.accent : AppColors.textSecondary;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        // Slimmed from 9/21/4 and a 13pt caption. The layout is unchanged —
        // icon over label, four across — it just stops eating so much of the
        // screen while it is open.
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              // A tighter line box as well as a smaller face: caption's 1.3
              // height was adding more than the font size did.
              style: AppText.caption.copyWith(
                color: color,
                fontSize: 11,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The fixed centre button. Rotates to a ✕ while the bar is open.
class ModeFab extends StatelessWidget {
  const ModeFab({
    super.key,
    required this.open,
    required this.icon,
    required this.onTap,
  });
  final bool open;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(open ? 25 : 17),
          boxShadow: [
            BoxShadow(
              color: AppColors.accent.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: AnimatedRotation(
          turns: open ? 0.125 : 0,
          duration: const Duration(milliseconds: 220),
          child: Icon(
            open ? Icons.add_rounded : icon,
            color: Colors.black,
            size: 24,
          ),
        ),
      ),
    );
  }
}

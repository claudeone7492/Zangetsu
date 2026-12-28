import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/source_languages.dart';
import '../../core/metadata/title_facts.dart';
import '../../l10n/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

/// One "label / value" line in the details tab, the value optionally a link.
class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;

  /// Makes the value a link; a row without one is plain text.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 96,
              child: Text(
                label,
                style: AppText.caption.copyWith(color: AppColors.textTertiary),
              ),
            ),
            Expanded(
              child: Text(
                value,
                style: AppText.caption.copyWith(
                  color: onTap == null
                      ? AppColors.textPrimary
                      : AppColors.accent,
                  fontWeight: FontWeight.w600,
                  decoration: onTap == null ? null : TextDecoration.underline,
                  decorationColor: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two facts TMDB knows that no source provider lists: the IMDb id (so the
/// title can be looked up where ratings and reviews live) and the title's own
/// language (what the source labels call "sub" or "dub").
///
/// Both come from one cached request ([TitleFacts]); when TMDB has neither —
/// or the number belongs to the other of film/show — nothing is drawn.
class DetailFactRows extends StatefulWidget {
  const DetailFactRows({super.key, required this.tmdbId, required this.isTv});

  final int tmdbId;
  final bool isTv;

  @override
  State<DetailFactRows> createState() => _DetailFactRowsState();
}

class _DetailFactRowsState extends State<DetailFactRows> {
  late Future<({String? imdb, String? language})> _facts = _load();

  Future<({String? imdb, String? language})> _load() async {
    final imdb = await TitleFacts.imdbId(widget.tmdbId, isTv: widget.isTv);
    final lang = await TitleFacts.language(widget.tmdbId, isTv: widget.isTv);
    return (imdb: imdb, language: lang);
  }

  @override
  void didUpdateWidget(covariant DetailFactRows old) {
    super.didUpdateWidget(old);
    if (old.tmdbId != widget.tmdbId || old.isTv != widget.isTv) {
      _facts = _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder(
      future: _facts,
      builder: (context, snap) {
        final facts = snap.data;
        if (facts == null) return const SizedBox.shrink();
        final imdb = facts.imdb;
        final lang = facts.language;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (imdb != null)
              DetailRow(
                label: l10n.imdb,
                value: imdb,
                onTap: () => launchUrl(
                  Uri.parse('https://www.imdb.com/title/$imdb/'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            if (lang != null)
              DetailRow(
                label: l10n.language,
                value: kSourceLanguages[lang] ?? lang.toUpperCase(),
              ),
          ],
        );
      },
    );
  }
}

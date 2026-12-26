import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';

/// The label to show above a browse row.
///
/// Almost every row title is already the text to show — a catalogue name, a
/// tracker bucket, a provider's own section name — so anything unrecognised is
/// returned untouched and every existing caller keeps its behaviour.
///
/// The exception is the YouTube home rows. They are the app's own topic
/// searches, named in `YoutubeProvider.homeTopics`, and that list is a
/// `static const` read by a provider that sits below any widget: it has no
/// `BuildContext` and cannot reach the catalogue. So a row is named with its
/// English word there and translated here, where it is drawn. Naming it with
/// an id instead would also change `ProviderHomeRow.id`, which the saved home
/// layout persists, so the words stay.
///
/// `test/l10n/youtube_topic_labels_test.dart` walks the provider's list and
/// fails if any of its titles stops resolving — a rename upstream would
/// otherwise leak English on every locale.
String sectionTitle(BuildContext context, String title) {
  final l = context.l10n;
  return switch (title) {
    'Movies' => l.youtubeMovies,
    'Music' => l.youtubeMusic,
    'Gaming' => l.youtubeGaming,
    'Comedy' => l.youtubeComedy,
    'News' => l.youtubeNews,
    _ => title,
  };
}

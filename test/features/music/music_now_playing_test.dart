import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/music/music_player.dart';
import 'package:watch_app/core/music/music_track.dart';
import 'package:watch_app/features/music/music_now_playing_screen.dart';
import 'package:watch_app/features/music/music_now_playing_view.dart';
import 'package:watch_app/l10n/app_localizations.dart';

/// Stands in for the media engine, which cannot build native libraries here.
/// Everything else is the real screen.
class TestView extends ChangeNotifier implements MusicNowPlayingView {
  TestView({this.queue = const [], this.at = -1});

  @override
  final List<MusicTrack> queue;
  int at;

  @override
  MusicTrack? get current => at >= 0 && at < queue.length ? queue[at] : null;

  @override
  bool playing = false;

  @override
  bool buffering = false;

  @override
  List<MusicTrack> get upNext => at < 0 ? const [] : queue.sublist(at + 1);

  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);

  @override
  final ValueNotifier<Duration> duration = ValueNotifier(const Duration(seconds: 200));

  final jumped = <int>[];

  @override
  Future<void> toggle() async => playing = !playing;

  @override
  Future<void> next() async {}

  @override
  Future<void> previous() async {}

  @override
  Future<void> seek(Duration at) async {}

  @override
  Future<void> jumpTo(int index) async => jumped.add(index);

  @override
  Future<LyricsData> lyricsFor(MusicTrack track) async => LyricsData.empty();

  @override
  bool shuffle = false;

  @override
  LoopMode repeat = LoopMode.off;

  @override
  double volume = 100;

  @override
  int get index => at;

  final removed = <int>[];
  final reordered = <(int, int)>[];
  final volumes = <double>[];

  @override
  void toggleShuffle() => shuffle = !shuffle;

  @override
  void cycleRepeat() =>
      repeat = LoopMode.values[(repeat.index + 1) % LoopMode.values.length];

  @override
  Future<void> setVolume(double v) async {
    volume = v;
    volumes.add(v);
  }

  @override
  void removeAt(int index) => removed.add(index);

  @override
  void reorder(int from, int to) => reordered.add((from, to));
}

void main() {
  // A tall phone: the screen is a scroll view, and a lazy list does not build
  // what is below the fold in the default 800x600 test window.
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1200, 2600);
    view.devicePixelRatio = 1.0;
  });

  tearDown(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher
        .views
        .first;
    view.resetPhysicalSize();
    view.resetDevicePixelRatio();
  });

  Future<void> pump(WidgetTester tester, MusicNowPlayingView view) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicNowPlayingScreen(view: view),
      ),
    );
    await tester.pumpAndSettle();
  }

  MusicTrack track(String title, String artist) => MusicTrack(
    id: title,
    title: title,
    artist: artist,
    album: 'Album',
    coverUrl: '',
    durationSeconds: 200,
  );

  testWidgets('with nothing playing it says so', (tester) async {
    await pump(tester, TestView());

    expect(find.text('No songs found'), findsOneWidget);
  });

  testWidgets('a playing track shows its name, its artist and the queue', (
    tester,
  ) async {
    await pump(
      tester,
      TestView(
        queue: [track('Nikes', 'Frank Ocean'), track('Ivy', 'Frank Ocean')],
        at: 0,
      ),
    );

    expect(find.text('Nikes'), findsOneWidget);
    expect(find.text('Ivy'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_fill_rounded), findsOneWidget);
    expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
    // Seek and volume.
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.byIcon(Icons.shuffle_rounded), findsOneWidget);
    expect(find.byIcon(Icons.repeat_rounded), findsOneWidget);
  });

  testWidgets('shuffle, repeat and volume reach the player', (tester) async {
    final view = TestView(queue: [track('Nikes', 'Frank Ocean')], at: 0);
    await pump(tester, view);

    await tester.tap(find.byIcon(Icons.shuffle_rounded));
    await tester.pumpAndSettle();
    expect(view.shuffle, isTrue);

    await tester.tap(find.byIcon(Icons.repeat_rounded));
    await tester.pumpAndSettle();
    expect(view.repeat, LoopMode.all);

    await tester.drag(find.byType(Slider).last, const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(view.volumes, isNotEmpty);
    expect(view.volume, lessThan(100));
  });

  testWidgets('the play button asks the player to toggle', (tester) async {
    final view = TestView(queue: [track('Nikes', 'Frank Ocean')], at: 0);
    await pump(tester, view);

    await tester.tap(find.byIcon(Icons.play_circle_fill_rounded));
    await tester.pumpAndSettle();

    expect(view.playing, isTrue);
  });

  testWidgets('picking a track from the queue jumps to it', (tester) async {
    final view = TestView(
      queue: [
        track('Nikes', 'Frank Ocean'),
        track('Ivy', 'Frank Ocean'),
        track('Pink + White', 'Frank Ocean'),
      ],
      at: 0,
    );
    await pump(tester, view);

    await tester.tap(find.text('Pink + White'));
    await tester.pumpAndSettle();

    expect(view.jumped, [2]);
  });

  testWidgets('lyrics that arrive are shown under the controls', (
    tester,
  ) async {
    final view = TestView(queue: [track('Nikes', 'Frank Ocean')], at: 0);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MusicNowPlayingScreen(
          view: view,
          lyrics: (_) async => const LyricsData(
            trackId: 'Nikes',
            isSynced: false,
            plainLyrics: 'We could go to the moon',
            syncedLines: [],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('We could go to the moon'), findsOneWidget);
  });
}

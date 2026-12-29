import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/media_server/seerr_client.dart';
import '../../core/media_server/seerr_store.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/ui/settings_widgets.dart';

/// Settings › Media servers › Requests: what this install has asked its
/// Overseerr/Jellyseerr instance for, and the search box that asks for more.
///
/// The port of VyseTV's Seerr requests, over an API key rather than the
/// password sessions VyseTV keeps: the key is one field the user copies from
/// the instance's own settings, and it covers both reading and asking.
class SeerrRequestsScreen extends StatefulWidget {
  const SeerrRequestsScreen({super.key, this.client});

  /// A client to use instead of the stored one (tests, and the connect form
  /// before anything is stored).
  final SeerrClient? client;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const SeerrRequestsScreen());

  @override
  State<SeerrRequestsScreen> createState() => _SeerrRequestsScreenState();
}

class _SeerrRequestsScreenState extends State<SeerrRequestsScreen> {
  final _address = TextEditingController();
  final _key = TextEditingController();
  final _query = TextEditingController();

  SeerrClient? _client;
  List<SeerrRequest> _requests = const [];
  List<SeerrResult> _results = const [];
  String? _problem;
  bool _busy = false;
  bool _loading = true;
  bool _asking = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _client = widget.client ?? SeerrStore.client;
    _address.text = SeerrStore.address.value;
    if (_client != null) {
      unawaited(_refresh());
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _address.dispose();
    _key.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final c = await SeerrStore.connect(
        baseUrl: _address.text,
        apiKey: _key.text,
      );
      if (!mounted) return;
      setState(() => _client = c);
      await _refresh();
    } on SeerrException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    await SeerrStore.disconnect();
    if (!mounted) return;
    setState(() {
      _client = null;
      _requests = const [];
      _results = const [];
      _problem = null;
    });
  }

  Future<void> _refresh() async {
    final c = _client;
    if (c == null) return;
    setState(() {
      _loading = true;
      _problem = null;
    });
    try {
      final list = await c.requests();
      if (!mounted) return;
      setState(() {
        _requests = list;
        _loading = false;
      });
    } on SeerrException catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = e.message;
        _loading = false;
      });
    }
  }

  void _typed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _search);
  }

  Future<void> _search() async {
    final c = _client;
    final q = _query.text.trim();
    if (c == null) return;
    if (q.isEmpty) {
      setState(() => _results = const []);
      return;
    }
    try {
      final hits = await c.search(q);
      if (!mounted || _query.text.trim() != q) return;
      setState(() => _results = hits);
    } on SeerrException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
  }

  Future<void> _ask(SeerrResult r) async {
    final c = _client;
    if (c == null || _asking) return;
    setState(() => _asking = true);
    try {
      await c.request(mediaId: r.mediaId, mediaType: r.mediaType);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Asked for ${r.title}.')),
      );
      await _refresh();
    } on SeerrException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.danger),
      );
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: settingsAppBar(
        'Requests',
        actions: [
          if (_client != null)
            IconButton(
              tooltip: 'Disconnect',
              onPressed: _disconnect,
              icon: const Icon(Icons.link_off_rounded),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _client == null || _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _client == null ? _connectForm() : _connected(),
    );
  }

  Widget _connectForm() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(
          'Point this at your Overseerr or Jellyseerr instance and paste an API '
          'key from its settings page. Requests are read and made with that '
          'key, so no password is kept.',
          style: AppText.body.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _address,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Address',
            hintText: 'requests.example.com',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _key,
          obscureText: true,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'API key'),
        ),
        const SizedBox(height: 16),
        if (_problem case final p?)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(p, style: AppText.body.copyWith(color: AppColors.danger)),
          ),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _connect,
            child: Text(_busy ? 'Checking…' : 'Connect'),
          ),
        ),
      ],
    );
  }

  Widget _connected() {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: TextField(
              controller: _query,
              onChanged: _typed,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                labelText: 'Ask for something',
                hintText: 'A film or a show',
              ),
            ),
          ),
          if (_problem case final p?)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(p, style: AppText.body.copyWith(color: AppColors.danger)),
            ),
          if (_results.isNotEmpty) ...[
            const _SectionLabel('Results'),
            for (final r in _results)
              _ResultRow(
                result: r,
                posterUrl: _client!.posterUrl(r.posterPath),
                busy: _asking,
                onAsk: () => _ask(r),
              ),
          ],
          const _SectionLabel('Your requests', first: false),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_requests.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Nothing asked for yet.',
                style: AppText.caption,
              ),
            )
          else
            for (final r in _requests)
              _RequestRow(request: r, posterUrl: _client!.posterUrl(r.posterPath)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.first = true});

  final String text;
  final bool first;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(20, first ? 8 : 20, 20, 8),
    child: Text(
      text.toUpperCase(),
      style: AppText.caption.copyWith(
        color: AppColors.textTertiary,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _Poster extends StatelessWidget {
  const _Poster({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 44,
        height: 66,
        color: AppColors.surface,
        child: url == null
            ? const Icon(Icons.movie_rounded, size: 20)
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.movie_rounded, size: 20),
              ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.result,
    required this.onAsk,
    required this.busy,
    this.posterUrl,
  });

  final SeerrResult result;
  final String? posterUrl;
  final VoidCallback onAsk;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final kind = result.mediaType == 'tv' ? 'Show' : 'Film';
    final year = result.year.isEmpty ? '' : ' · ${result.year}';
    return ListTile(
      leading: _Poster(url: posterUrl),
      title: Text(result.title, style: AppText.title, maxLines: 1),
      subtitle: Text('$kind$year', style: AppText.caption),
      trailing: FilledButton.tonal(
        onPressed: busy ? null : onAsk,
        child: const Text('Request'),
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request, this.posterUrl});

  final SeerrRequest request;
  final String? posterUrl;

  @override
  Widget build(BuildContext context) {
    final kind = request.mediaType == 'tv' ? 'Show' : 'Film';
    return ListTile(
      leading: _Poster(url: posterUrl),
      title: Text(
        request.title.isEmpty ? 'TMDB #${request.mediaId}' : request.title,
        style: AppText.title,
        maxLines: 1,
      ),
      subtitle: Text(
        '$kind · ${request.statusLabel}',
        style: AppText.caption.copyWith(
          color: request.isOpen ? AppColors.textSecondary : AppColors.textTertiary,
        ),
      ),
    );
  }
}

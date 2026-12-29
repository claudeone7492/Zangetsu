import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'media_server_models.dart';

/// One coalesced "this server's library content changed" signal.
///
/// Deliberately coarse: a scan sends a burst of per-item notifications while
/// its own index is still moving, and every listener answers by re-reading the
/// view it is showing. What is kept exact is the removal ids, because a
/// removal names something the app may be displaying right now.
@immutable
class LibraryChange {
  const LibraryChange({
    required this.serverId,
    this.libraryIds = const {},
    this.removedItemIds = const {},
    this.itemsAdded = false,
    this.itemsRemoved = false,
    this.itemsUpdated = false,
  });

  final String serverId;

  /// The libraries that changed; empty means "the server did not say", which
  /// every listener must read as the whole server.
  final Set<String> libraryIds;
  final Set<String> removedItemIds;
  final bool itemsAdded;
  final bool itemsRemoved;
  final bool itemsUpdated;

  bool get hasChanges => itemsAdded || itemsRemoved || itemsUpdated;
  bool get targetsWholeServer => libraryIds.isEmpty;

  /// Folds a later change into this one. A whole-server scope absorbs a named
  /// one: the merged event must never be narrower than either part.
  LibraryChange absorb(LibraryChange later) => LibraryChange(
    serverId: serverId,
    libraryIds: targetsWholeServer || later.targetsWholeServer
        ? const {}
        : {...libraryIds, ...later.libraryIds},
    removedItemIds: {...removedItemIds, ...later.removedItemIds},
    itemsAdded: itemsAdded || later.itemsAdded,
    itemsRemoved: itemsRemoved || later.itemsRemoved,
    itemsUpdated: itemsUpdated || later.itemsUpdated,
  );

  /// The Jellyfin/Emby `LibraryChanged` notification, or null for any other
  /// frame (keep-alives, sessions, playback progress).
  static LibraryChange? fromJellyfin(String serverId, String frame) {
    Object? decoded;
    try {
      decoded = jsonDecode(frame);
    } catch (_) {
      return null;
    }
    if (decoded is! Map) return null;
    if ('${decoded['MessageType'] ?? ''}' != 'LibraryChanged') return null;
    final data = decoded['Data'];
    final map = data is Map ? data : const {};
    Set<String> ids(Object? v) => {
      if (v is List)
        for (final x in v)
          if ('$x'.isNotEmpty) '$x',
    };
    return LibraryChange(
      serverId: serverId,
      libraryIds: ids(map['Folders']),
      removedItemIds: ids(map['ItemsRemoved']),
      itemsAdded: ids(map['ItemsAdded']).isNotEmpty,
      itemsRemoved: ids(map['ItemsRemoved']).isNotEmpty,
      itemsUpdated: ids(map['ItemsUpdated']).isNotEmpty,
    );
  }
}

/// Opens the websocket for [uri]. Injectable so tests can serve their own.
typedef LibraryChannelFactory = WebSocketChannel Function(Uri uri);

/// One server's library-change push channel: connect, coalesce, reconnect.
///
/// Connect failures are silent by design — a reverse proxy without websocket
/// upgrade support must never surface an error, and every screen still has its
/// pull-to-refresh. Retries back off, then the channel goes quiet until the
/// next [start].
class LibraryEventSocket {
  LibraryEventSocket({
    required this.server,
    this.deviceId = '',
    this.quiet = const Duration(seconds: 2),
    this.retryBase = const Duration(seconds: 5),
    this.maxAttempts = 4,
    LibraryChannelFactory? connect,
  }) : _connect = connect ?? _ioConnect;

  final MediaServer server;
  final String deviceId;

  /// How long the burst has to go quiet before one event is emitted.
  final Duration quiet;
  final Duration retryBase;
  final int maxAttempts;

  final LibraryChannelFactory _connect;
  final _changes = StreamController<LibraryChange>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Timer? _flush;
  Timer? _retry;
  LibraryChange? _pending;
  int _attempts = 0;
  bool _wanted = false;

  /// Coalesced change events. Broadcast; never errors.
  Stream<LibraryChange> get changes => _changes.stream;

  bool get isConnected => _channel != null;

  static WebSocketChannel _ioConnect(Uri uri) => IOWebSocketChannel.connect(uri);

  /// The socket's address: the server's own, with the scheme swapped for `ws`
  /// and the token as the query parameter Jellyfin and Emby both accept.
  Uri get uri {
    final base = Uri.parse(server.url);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '/socket',
      queryParameters: {
        'api_key': server.token,
        if (deviceId.isNotEmpty) 'deviceId': deviceId,
      },
    );
  }

  /// Begin connecting. Idempotent while wanted.
  void start() {
    if (_wanted) return;
    _wanted = true;
    _attempts = 0;
    _open();
  }

  void _open() {
    if (!_wanted) return;
    _retry?.cancel();
    try {
      final channel = _connect(uri);
      _channel = channel;
      _sub = channel.stream.listen(
        _onFrame,
        onError: (Object _) => _dropped(),
        onDone: _dropped,
        cancelOnError: true,
      );
    } catch (_) {
      _dropped();
    }
  }

  void _onFrame(Object? frame) {
    if (frame is! String) return;
    final change = LibraryChange.fromJellyfin(server.id, frame);
    if (change == null || !change.hasChanges) return;
    _attempts = 0;
    _pending = _pending?.absorb(change) ?? change;
    _flush?.cancel();
    _flush = Timer(quiet, _emit);
  }

  void _emit() {
    final pending = _pending;
    _pending = null;
    if (pending == null || _changes.isClosed) return;
    _changes.add(pending);
  }

  void _dropped() {
    _channel = null;
    _sub?.cancel();
    _sub = null;
    if (!_wanted) return;
    if (_attempts >= maxAttempts) {
      _wanted = false;
      return;
    }
    final wait = retryBase * (1 << _attempts.clamp(0, 5));
    _attempts++;
    _retry?.cancel();
    _retry = Timer(wait, _open);
  }

  /// Drop the connection and the retry state; [start] may be called again.
  void stop() {
    _wanted = false;
    _retry?.cancel();
    _flush?.cancel();
    _flush = null;
    _pending = null;
    _sub?.cancel();
    _sub = null;
    final channel = _channel;
    _channel = null;
    unawaited(channel?.sink.close());
  }

  void dispose() {
    stop();
    unawaited(_changes.close());
  }
}

/// The sockets this install has running, one per server.
///
/// One socket per server rather than one per screen, so a server never sees the
/// app open a dozen connections. The socket runs only while something is
/// listening — a screen that closes takes the connection with it, and the next
/// screen that opens reconnects.
abstract final class LibraryEvents {
  static final _shared = <String, _Shared>{};

  /// A test's own device id; the app reads the stored one.
  @visibleForTesting
  static String? debugDeviceId;

  /// A test's own connect factory; the app opens a real socket.
  @visibleForTesting
  static LibraryChannelFactory? debugConnect;

  /// A test's own event stream, so a widget test can push a change without a
  /// socket. The app leaves this null.
  @visibleForTesting
  static Stream<LibraryChange> Function(MediaServer server)? debugStream;

  /// This server's changes, connecting while listened to.
  static Stream<LibraryChange> of(MediaServer server, {String deviceId = ''}) {
    if (debugStream case final own?) return own(server);
    final shared = _shared.putIfAbsent(
      server.id,
      () => _Shared(server, deviceId: debugDeviceId ?? deviceId, connect: debugConnect),
    );
    return shared.stream;
  }

  /// Whether a socket exists for [server] (tests, and the settings screen).
  static bool running(MediaServer server) => _shared.containsKey(server.id);

  static void stopAll() {
    for (final shared in _shared.values) {
      shared.dispose();
    }
    _shared.clear();
  }

  @visibleForTesting
  static void debugReset() {
    stopAll();
    debugDeviceId = null;
    debugConnect = null;
    debugStream = null;
  }
}

/// One server's socket, opened on the first listener and closed with the last.
class _Shared {
  _Shared(this.server, {required String deviceId, LibraryChannelFactory? connect}) {
    _socket = LibraryEventSocket(
      server: server,
      deviceId: deviceId,
      connect: connect,
    );
    _controller = StreamController<LibraryChange>.broadcast(
      onListen: _socket.start,
      onCancel: _socket.stop,
    );
    _feed = _socket.changes.listen(_controller.add);
  }

  final MediaServer server;
  late final LibraryEventSocket _socket;
  late final StreamSubscription<LibraryChange> _feed;
  late final StreamController<LibraryChange> _controller;

  Stream<LibraryChange> get stream => _controller.stream;

  void dispose() {
    _socket.dispose();
    _feed.cancel();
    _controller.close();
  }
}

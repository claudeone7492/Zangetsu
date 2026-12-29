import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'lan_payload.dart';

/// One other device on the Wi-Fi that answered the beacon.
class LanPeer {
  LanPeer({
    required this.id,
    required this.name,
    required this.base,
    this.manual = false,
  });

  final String id;
  final String name;
  final Uri base;

  /// Added by address rather than heard on the beacon.
  final bool manual;

  DateTime seen = DateTime.now();
  DateTime? lastSynced;

  bool online({
    required DateTime now,
    Duration ttl = const Duration(seconds: 25),
  }) => now.difference(seen).abs() <= ttl;

  @override
  String toString() => '$name ($id)';
}

/// A device as a screen sees it: who it is, where it answers, and how recent
/// the last proof of life was. Immutable, so the value can sit in a
/// [ValueNotifier] without the bubble's own bookkeeping leaking into the UI.
@immutable
class LanDevice {
  const LanDevice({
    required this.id,
    required this.name,
    required this.host,
    required this.port,
    required this.online,
    this.lastSynced,
    this.manual = false,
  });

  final String id;
  final String name;
  final String host;
  final int port;
  final bool online;
  final DateTime? lastSynced;
  final bool manual;

  String get endpoint => '$host:$port';

  @override
  bool operator ==(Object other) =>
      other is LanDevice &&
      other.id == id &&
      other.name == name &&
      other.host == host &&
      other.port == port &&
      other.online == online &&
      other.lastSynced == lastSynced &&
      other.manual == manual;

  @override
  int get hashCode =>
      Object.hash(id, name, host, port, online, lastSynced, manual);

  @override
  String toString() => '$name ($endpoint${online ? '' : ', offline'})';
}

/// Two devices on the same Wi-Fi keeping each other's progress in step.
///
/// This is the continuous half the old one-shot pair transfer never had: while
/// the app is open, every device announces itself on the local network and
/// trades state with the others every few seconds, so pausing on the TV means
/// the phone knows where you stopped by the time you pick it up.
///
/// Nothing leaves the Wi-Fi, and nothing is accepted from a device that cannot
/// prove it knows the account: every request carries an HMAC over its body with
/// a key derived from the account id, and the beacon only carries a hash of it.
class LanBubble {
  LanBubble({
    required this.accountId,
    required this.payload,
    required this.deviceId,
    this.name = 'Zangetsu',
    this.port = defaultPort,
    this.beaconPort = defaultBeaconPort,
    this.tick = const Duration(seconds: 5),
    this.announce = true,
    http.Client? client,
  }) : _client = client ?? http.Client();

  static const defaultPort = 46080;
  static const defaultBeaconPort = 46081;

  /// Every request under this prefix is the bubble's; nothing else is answered.
  static const path = '/api/bubble';

  /// What the beacon carries instead of the key.
  static const beaconPrefix = 'zangetsu-bubble/1';

  final String accountId;
  final LanPayload payload;
  final String deviceId;
  final String name;
  final int port;
  final int beaconPort;
  final Duration tick;
  final bool announce;
  final http.Client _client;

  HttpServer? _server;
  RawDatagramSocket? _socket;
  Timer? _ticker;
  Timer? _beacon;
  bool _busy = false;

  final _peers = <String, LanPeer>{};
  final state = ValueNotifier<LanBubbleState>(const LanBubbleState());

  List<LanPeer> get peers => List.unmodifiable(_peers.values);

  /// The shared secret: the account id, never sent. Devices are grouped by its
  /// hash, so two accounts on one Wi-Fi never even see each other.
  String get key => sha256.convert(utf8.encode('bubble:$accountId')).toString();

  String get group => key.substring(0, 16);

  String signature(List<int> body) =>
      Hmac(sha256, utf8.encode(key)).convert(body).toString();

  Future<void> start() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server = server;
    _serve(server);
    if (announce) {
      await _startBeacon();
    }
    _ticker = Timer.periodic(tick, (_) => syncNow());
    state.value = state.value.copyWith(running: true, port: server.port);
  }

  Future<void> stop() async {
    _ticker?.cancel();
    _beacon?.cancel();
    _ticker = null;
    _beacon = null;
    _socket?.close();
    _socket = null;
    await _server?.close(force: true);
    _server = null;
    _peers.clear();
    state.value = state.value.copyWith(
      running: false,
      peers: 0,
      devices: const [],
    );
  }

  /// Answers every device heard from, at once. Safe to call from a pause.
  Future<void> syncNow() async {
    if (_busy || _peers.isEmpty) return;
    _busy = true;
    try {
      for (final peer in _peers.values.toList()) {
        await _exchange(peer);
      }
    } finally {
      _busy = false;
    }
  }

  /// Adds a peer by address, for a device whose beacon was missed (or a test).
  ///
  /// [manual] marks a device a viewer typed in: it is the only kind worth
  /// forgetting, since a heard one comes back on the next beacon.
  LanPeer addPeer(
    Uri base, {
    String id = '',
    String name = 'Device',
    bool manual = false,
  }) {
    final peer = LanPeer(
      id: id.isEmpty ? base.toString() : id,
      name: name,
      base: base,
      manual: manual,
    );
    _peers[peer.id] = peer;
    _publish();
    return peer;
  }

  /// Forgets a peer by id (a manual one the viewer removed, or one that moved).
  void removePeer(String id) {
    if (_peers.remove(id) != null) _publish();
  }

  /// Pushes the roster into [state], which is what a screen draws.
  void _publish() {
    final now = DateTime.now();
    state.value = state.value.copyWith(
      peers: _peers.length,
      devices: [
        for (final p in _peers.values)
          LanDevice(
            id: p.id,
            name: p.name,
            host: p.base.host,
            port: p.base.port,
            online: p.online(now: now),
            lastSynced: p.lastSynced,
            manual: p.manual,
          ),
      ],
    );
  }

  Future<void> _exchange(LanPeer peer) async {
    final mine = jsonEncode(payload.snapshot());
    final body = utf8.encode(mine);
    try {
      final response = await _client
          .post(
            peer.base.replace(path: path),
            headers: {
              HttpHeaders.contentTypeHeader: 'application/json',
              'X-Bubble': signature(body),
              'X-Bubble-Device': deviceId,
            },
            body: body,
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final theirs = jsonDecode(utf8.decode(response.bodyBytes));
      if (theirs is! Map) return;
      await payload.apply(Map<String, dynamic>.from(theirs));
      peer
        ..seen = DateTime.now()
        ..lastSynced = DateTime.now();
      _publish();
      state.value = state.value.copyWith(synced: DateTime.now());
    } catch (_) {
      // A device that went to sleep is not an error: the ticker will try again.
    }
  }

  Future<void> _serve(HttpServer server) async {
    await for (final request in server) {
      unawaited(_handle(request));
    }
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      if (request.uri.path != path) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }
      final body = await request.fold<List<int>>(
        <int>[],
        (a, b) => a..addAll(b),
      );
      final given = request.headers.value('X-Bubble') ?? '';
      if (given != signature(body)) {
        request.response.statusCode = HttpStatus.forbidden;
        await request.response.close();
        return;
      }
      final device = request.headers.value('X-Bubble-Device') ?? '';
      if (device.isNotEmpty && device != deviceId) {
        _noteSeen(device, request);
      }
      _publish();
      final theirs = jsonDecode(utf8.decode(body));
      final merged = theirs is Map
          ? await payload.apply(Map<String, dynamic>.from(theirs))
          : payload.snapshot();
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(merged));
      await request.response.close();
      state.value = state.value.copyWith(synced: DateTime.now());
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.badRequest;
        await request.response.close();
      } catch (_) {}
    }
  }

  void _noteSeen(String device, HttpRequest request) {
    final host = request.connectionInfo?.remoteAddress.address;
    if (host == null) return;
    final base = Uri(
      scheme: 'http',
      host: host,
      port: request.connectionInfo!.remotePort,
    );
    // The listening port is not the remote port: peers announce themselves over
    // the beacon for that. This only confirms the device is alive.
    _peers
            .putIfAbsent(
              device,
              () => LanPeer(id: device, name: 'Device', base: base),
            )
            .seen =
        DateTime.now();
  }

  Future<void> _startBeacon() async {
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        beaconPort,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        _heard(datagram);
      });
      _socket = socket;
      _beacon = Timer.periodic(const Duration(seconds: 3), (_) => _shout());
      _shout();
    } catch (_) {
      // No permission or the port is taken: the bubble still works when a peer
      // is added by address, so this is not fatal.
    }
  }

  void _shout() {
    final socket = _socket;
    if (socket == null) return;
    final message = jsonEncode({
      'v': 1,
      'g': group,
      'id': deviceId,
      'n': name,
      'p': _server?.port ?? port,
    });
    final bytes = utf8.encode(message);
    try {
      socket.send(bytes, InternetAddress('255.255.255.255'), beaconPort);
    } catch (_) {}
  }

  void _heard(Datagram datagram) {
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(datagram.data));
    } catch (_) {
      return;
    }
    if (decoded is! Map) return;
    if (decoded['g'] != group) return;
    final id = '${decoded['id'] ?? ''}';
    if (id.isEmpty || id == deviceId) return;
    final at = (decoded['p'] as num?)?.toInt();
    if (at == null) return;
    final peer = LanPeer(
      id: id,
      name: '${decoded['n'] ?? 'Device'}',
      base: Uri(scheme: 'http', host: datagram.address.address, port: at),
    );
    _peers[id] = peer;
    _publish();
  }
}

/// What a screen can show about the bubble without asking it anything else.
@immutable
class LanBubbleState {
  const LanBubbleState({
    this.running = false,
    this.peers = 0,
    this.port = 0,
    this.synced,
    this.devices = const [],
  });

  final bool running;
  final int peers;
  final int port;
  final DateTime? synced;

  /// Every device this one knows about, heard or added by hand.
  final List<LanDevice> devices;

  LanBubbleState copyWith({
    bool? running,
    int? peers,
    int? port,
    DateTime? synced,
    List<LanDevice>? devices,
  }) => LanBubbleState(
    running: running ?? this.running,
    peers: peers ?? this.peers,
    port: port ?? this.port,
    synced: synced ?? this.synced,
    devices: devices ?? this.devices,
  );
}

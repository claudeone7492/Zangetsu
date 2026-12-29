import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, EditableText, FocusManager;
import 'package:flutter_webrtc/flutter_webrtc.dart' show Helper;
import 'package:livekit_client/livekit_client.dart' as lk;
import 'package:shared_preferences/shared_preferences.dart';

/// Where a call stands.
enum VoiceState { off, connecting, on }

/// The LiveKit endpoint and token for one room.
@immutable
class VoiceCredentials {
  const VoiceCredentials(this.url, this.token);

  final String url;
  final String token;

  /// Reads `{url, token}` (also `serverUrl`, `wsUrl`, `accessToken`) from a
  /// token endpoint's reply, or from what the user pasted into Settings.
  static VoiceCredentials? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final url = _first(map, const ['url', 'serverUrl', 'server_url', 'wsUrl']);
    final token = _first(map, const ['token', 'accessToken', 'access_token']);
    if (url == null || token == null) return null;
    return VoiceCredentials(url, token);
  }

  static String? _first(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}

/// Voice in a Watch Party room: LiveKit over WebRTC, ported from VyseTV's
/// `data/party/voice.dart`.
///
/// Upstream asks its PocketBase server for the room's token. This app has no
/// such server, so the token comes from a source the user configures in
/// Settings: a token endpoint (POSTed `{room: code}`, answering `{url, token}`)
/// or a pasted LiveKit URL + token. Everything above that seam — the capture
/// options, push to talk, deafen, per-person volume, the speaking indicator —
/// is upstream's, unchanged.
class PartyVoice {
  PartyVoice._();

  static final state = ValueNotifier<VoiceState>(VoiceState.off);
  static final micOn = ValueNotifier<bool>(true);

  /// This device gave no microphone when the call started: you are in the
  /// call listening, and nothing is sent.
  static final noMic = ValueNotifier<bool>(false);
  static final deafened = ValueNotifier<bool>(false);

  /// Who's talking right now (user ids).
  static final speaking = ValueNotifier<Set<String>>(const {});

  /// Everyone in the call (user id → their mic is on), you included.
  static final inCall = ValueNotifier<Map<String, bool>>(const {});

  /// Per-person volume you chose (user id → 0..2), kept across calls.
  static final volumes = <String, double>{};

  /// People the room's host silenced (user ids). Their audio is played at zero
  /// for everyone and a silenced member stops sending, so the mute is the
  /// room's and not one listener's.
  static final silenced = ValueNotifier<Set<String>>(const {});

  static final noiseSuppression = ValueNotifier<bool>(true);
  static final echoCancellation = ValueNotifier<bool>(true);
  static final autoGain = ValueNotifier<bool>(true);
  static final pushToTalk = ValueNotifier<bool>(false);
  static final pttKey = ValueNotifier<LogicalKeyboardKey>(
    LogicalKeyboardKey.backquote,
  );
  static final talking = ValueNotifier<bool>(false);

  /// Opus at 64 kbps, sent continuously: no DTX, which clips the first and
  /// last syllables, and enough bitrate that voices don't sound underwater.
  /// RED adds a backup copy against loss.
  static const _publish = lk.AudioPublishOptions(
    dtx: false,
    red: true,
    encoding: lk.AudioEncoding(maxBitrate: 64000),
  );

  static lk.AudioCaptureOptions get _capture => lk.AudioCaptureOptions(
    deviceId: lk.Hardware.instance.selectedAudioInput?.deviceId,
    noiseSuppression: noiseSuppression.value,
    echoCancellation: echoCancellation.value,
    autoGainControl: autoGain.value,
    highPassFilter: true,
    voiceIsolation: noiseSuppression.value,
    typingNoiseDetection: false,
    // push to talk mutes and unmutes constantly: keep the mic open so the
    // first word isn't lost
    stopAudioCaptureOnMute: !pushToTalk.value,
  );

  /// Whether your mic should be sending right now. Pure, so the rule is
  /// testable without a LiveKit room.
  static bool shouldSend({
    required bool canTalk,
    required bool noMic,
    required bool deafened,
    required bool pushToTalk,
    required bool talking,
    required bool micOn,
    bool silenced = false,
  }) {
    if (!canTalk || noMic || deafened || silenced) return false;
    return pushToTalk ? talking : micOn;
  }

  static bool get _sending => shouldSend(
    canTalk: canTalk,
    noMic: noMic.value,
    deafened: deafened.value,
    pushToTalk: pushToTalk.value,
    talking: talking.value,
    micOn: micOn.value,
    silenced: _iAmSilenced,
  );

  static bool get _iAmSilenced {
    final id = me;
    return id != null && silenced.value.contains(id);
  }

  /// Applies the room's silenced set: the named members stop sending, and
  /// their audio is played at zero here.
  static Future<void> setSilenced(Set<String> ids) async {
    if (setEquals(silenced.value, ids)) return;
    silenced.value = Set<String>.unmodifiable(ids);
    await _applyMic();
    final room = _room;
    if (room == null) return;
    for (final id in ids) {
      final p = room.remoteParticipants[id];
      if (p == null) continue;
      for (final pub in p.audioTrackPublications) {
        final t = pub.track;
        if (t != null) await _applyListening(id, t);
      }
    }
  }

  static Future<void> _applyMic() async {
    if (!noMic.value) {
      await _room?.localParticipant?.setMicrophoneEnabled(_sending);
    }
    _refresh();
  }

  static lk.Room? _room;
  static lk.EventsListener<lk.RoomEvent>? _events;
  static String? _roomId;

  static bool get canTalk =>
      _room?.localParticipant?.permissions.canPublish ?? true;

  // ── Token source (Settings) ────────────────────────────────────────────────

  static const _kEndpoint = 'voice.endpoint';
  static const _kUrl = 'voice.url';
  static const _kToken = 'voice.token';

  /// POSTed `{room: <code>}`; answers `{url, token}`.
  static String? endpoint;
  static String? fallbackUrl;
  static String? fallbackToken;

  static Future<void> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      endpoint = prefs.getString(_kEndpoint);
      fallbackUrl = prefs.getString(_kUrl);
      fallbackToken = prefs.getString(_kToken);
      noiseSuppression.value = prefs.getBool('voice.ns') ?? true;
      echoCancellation.value = prefs.getBool('voice.ec') ?? true;
      autoGain.value = prefs.getBool('voice.agc') ?? true;
      pushToTalk.value = prefs.getBool('voice.ptt') ?? false;
      final key = LogicalKeyboardKey.findKeyByKeyId(
        prefs.getInt('voice.pttKey') ?? -1,
      );
      if (key != null) pttKey.value = key;
    } catch (_) {}
  }

  static Future<void> saveTokenSource({
    required String endpoint,
    required String url,
    required String token,
  }) async {
    PartyVoice.endpoint = endpoint.trim().isEmpty ? null : endpoint.trim();
    fallbackUrl = url.trim().isEmpty ? null : url.trim();
    fallbackToken = token.trim().isEmpty ? null : token.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kEndpoint, PartyVoice.endpoint ?? '');
      await prefs.setString(_kUrl, fallbackUrl ?? '');
      await prefs.setString(_kToken, fallbackToken ?? '');
    } catch (_) {}
  }

  static bool get configured =>
      (endpoint != null && endpoint!.isNotEmpty) ||
      (fallbackUrl != null && fallbackToken != null);

  /// The room's credentials, or null when nothing is configured.
  static Future<VoiceCredentials?> credentialsFor(String roomCode) async {
    final url = endpoint;
    if (url != null && url.isNotEmpty) {
      try {
        final resp = await Dio().post<Object?>(
          url,
          data: {'room': roomCode},
          options: Options(
            contentType: Headers.jsonContentType,
            responseType: ResponseType.json,
          ),
        );
        final parsed = resp.data is String
            ? VoiceCredentials.tryParse(jsonDecode(resp.data! as String))
            : VoiceCredentials.tryParse(resp.data);
        if (parsed != null) return parsed;
      } catch (_) {}
    }
    if (fallbackUrl != null && fallbackToken != null) {
      return VoiceCredentials(fallbackUrl!, fallbackToken!);
    }
    return null;
  }

  // ── Call ───────────────────────────────────────────────────────────────────

  static Future<void> start() async {
    HardwareKeyboard.instance.addHandler(_onKey);
    AppLifecycleListener(
      onInactive: () => setTalking(false),
      onHide: () => setTalking(false),
    );
    await loadSettings();
  }

  /// Push-to-talk key, held anywhere in the app (except while typing).
  static bool _onKey(KeyEvent e) {
    if (!pushToTalk.value || state.value != VoiceState.on) return false;
    if (e.logicalKey != pttKey.value) return false;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus != null &&
        focus.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    if (e is KeyDownEvent) setTalking(true);
    if (e is KeyUpEvent) setTalking(false);
    return true;
  }

  static void setTalking(bool on) {
    if (talking.value == on) return;
    talking.value = on;
    if (pushToTalk.value) unawaited(_applyMic());
  }

  static Future<void> setPushToTalk(bool on, {LogicalKeyboardKey? key}) async {
    pushToTalk.value = on;
    if (key != null) pttKey.value = key;
    talking.value = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('voice.ptt', on);
      await prefs.setInt('voice.pttKey', pttKey.value.keyId);
    } catch (_) {}
    // the mic restarts with the right capture mode (kept open for push to talk)
    final lp = _room?.localParticipant;
    if (lp == null) return;
    for (final pub in [...lp.audioTrackPublications]) {
      await lp.removePublishedTrack(pub.sid);
    }
    await lp.setMicrophoneEnabled(_sending, audioCaptureOptions: _capture);
    _refresh();
  }

  /// Changes the mic clean-up; during a call the mic restarts with it.
  static Future<void> setProcessing({
    bool? noise,
    bool? echo,
    bool? gain,
  }) async {
    if (noise != null) noiseSuppression.value = noise;
    if (echo != null) echoCancellation.value = echo;
    if (gain != null) autoGain.value = gain;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('voice.ns', noiseSuppression.value);
      await prefs.setBool('voice.ec', echoCancellation.value);
      await prefs.setBool('voice.agc', autoGain.value);
    } catch (_) {}
    final lp = _room?.localParticipant;
    if (lp == null) return;
    for (final pub in [...lp.audioTrackPublications]) {
      await lp.removePublishedTrack(pub.sid);
    }
    await lp.setMicrophoneEnabled(_sending, audioCaptureOptions: _capture);
    _refresh();
  }

  /// Joins the voice call of [roomId] (`identity` names you in the call).
  static Future<void> join({
    required String roomId,
    required String identity,
  }) async {
    if (state.value != VoiceState.off) return;
    state.value = VoiceState.connecting;
    try {
      final creds = await credentialsFor(roomId);
      if (creds == null) {
        throw StateError('No LiveKit token source configured');
      }
      final room = lk.Room(
        roomOptions: lk.RoomOptions(
          adaptiveStream: false,
          dynacast: false,
          defaultAudioCaptureOptions: _capture,
          defaultAudioPublishOptions: _publish,
        ),
      );
      _room = room;
      _roomId = roomId;
      _events = room.createListener()
        ..on<lk.RoomDisconnectedEvent>((_) => unawaited(_ended()))
        ..on<lk.ActiveSpeakersChangedEvent>(
          (e) => speaking.value = {for (final p in e.speakers) p.identity},
        )
        ..on<lk.ParticipantConnectedEvent>((_) => _refresh())
        ..on<lk.ParticipantDisconnectedEvent>((_) => _refresh())
        ..on<lk.TrackMutedEvent>((_) => _refresh())
        ..on<lk.TrackUnmutedEvent>((_) => _refresh())
        ..on<lk.LocalTrackPublishedEvent>((_) => _refresh())
        ..on<lk.TrackSubscribedEvent>((e) {
          final t = e.track;
          if (t is lk.RemoteAudioTrack) {
            unawaited(_applyListening(e.participant.identity, t));
          }
          _refresh();
        })
        ..on<lk.ParticipantPermissionsUpdatedEvent>((e) async {
          if (e.participant is lk.LocalParticipant) {
            await room.localParticipant?.setMicrophoneEnabled(_sending);
          }
          _refresh();
        });
      await room.connect(creds.url, creds.token);
      // The first publish always sets up the mic (muted straight away for push
      // to talk). A device with none stays in the call, listening.
      noMic.value = false;
      try {
        await room.localParticipant?.setMicrophoneEnabled(
          canTalk && !deafened.value,
          audioCaptureOptions: _capture,
        );
        if (!_sending) {
          await room.localParticipant?.setMicrophoneEnabled(false);
        }
      } catch (_) {
        noMic.value = true;
        micOn.value = false;
      }
      state.value = VoiceState.on;
      _refresh();
    } catch (e) {
      await _cleanup();
      rethrow;
    }
  }

  static Future<void> leave() async {
    final room = _room;
    await _cleanup();
    await room?.disconnect();
  }

  /// Leaving (or being removed from) the party hangs up.
  static void roomChanged(String? currentRoomCode) {
    if (_roomId != null && currentRoomCode != _roomId) unawaited(leave());
  }

  static Future<void> _ended() => _cleanup();

  static Future<void> _cleanup() async {
    final room = _room, events = _events;
    _room = null;
    _events = null;
    _roomId = null;
    talking.value = false;
    state.value = VoiceState.off;
    speaking.value = const {};
    inCall.value = const {};
    await events?.dispose();
    await room?.dispose();
  }

  /// A microphone came after the call started: tries to talk with it.
  static Future<bool> retryMic() async {
    final lp = _room?.localParticipant;
    if (lp == null || !noMic.value) return !noMic.value;
    try {
      await lp.setMicrophoneEnabled(
        canTalk && !deafened.value,
        audioCaptureOptions: _capture,
      );
      noMic.value = false;
      micOn.value = true;
      _refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> toggleMic() async {
    if (noMic.value) return; // nothing to turn on
    if (deafened.value) return toggleDeafen();
    micOn.value = !micOn.value;
    await _applyMic();
  }

  /// Deafened: you hear nobody and your mic is off.
  static Future<void> toggleDeafen() async {
    deafened.value = !deafened.value;
    if (deafened.value) micOn.value = false;
    final room = _room;
    if (room == null) return;
    for (final p in room.remoteParticipants.values) {
      for (final pub in p.audioTrackPublications) {
        final t = pub.track;
        if (t != null) await _applyListening(p.identity, t);
      }
    }
    if (!deafened.value && !noMic.value) micOn.value = true;
    await _applyMic();
  }

  /// How loud someone is for you (0 to 2; 1 is normal).
  static Future<void> setVolume(String user, double volume) async {
    volumes[user] = volume;
    final p = _room?.remoteParticipants[user];
    if (p == null) return;
    for (final pub in p.audioTrackPublications) {
      final t = pub.track;
      if (t != null) await _applyListening(user, t);
    }
  }

  static Future<void> _applyListening(
    String user,
    lk.RemoteAudioTrack t,
  ) async {
    if (deafened.value) {
      await t.disable();
      return;
    }
    await t.enable();
    final v = silenced.value.contains(user) ? 0.0 : volumes[user];
    if (v != null && !kIsWeb) await Helper.setVolume(v, t.mediaStreamTrack);
  }

  static void _refresh() {
    final room = _room;
    if (room == null) {
      inCall.value = const {};
      return;
    }
    inCall.value = {
      if (room.localParticipant != null)
        room.localParticipant!.identity: room.localParticipant!
            .isMicrophoneEnabled(),
      for (final p in room.remoteParticipants.values)
        p.identity: p.isMicrophoneEnabled(),
    };
  }

  /// Your own identity in the call, or null when off.
  static String? get me => _room?.localParticipant?.identity;
}

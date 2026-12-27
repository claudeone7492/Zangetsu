/// What a reply shows of the message it answers.
///
/// Copied into the reply when it is sent rather than looked up later: the
/// message it quotes may be gone by the time the reply is read (DMs live a day,
/// chat is broadcast and kept nowhere), and a reply without its context is a
/// riddle.
class ChatQuote {
  const ChatQuote({
    required this.id,
    required this.user,
    this.name = '',
    required this.body,
  });

  /// Id of the message being answered.
  final String id;

  /// Who wrote it.
  final String user;

  /// Their name at the time. Empty in DMs, where there are only two of you.
  final String name;

  /// The first [maxBody] characters of what they said.
  final String body;

  static const int maxBody = 140;

  /// A reply to something [me] wrote, so it can be marked as such.
  bool isMine(String? me) => me != null && me.isNotEmpty && user == me;

  static ChatQuote fromMessage({
    required String id,
    required String user,
    required String body,
    String name = '',
  }) => ChatQuote(id: id, user: user, name: name, body: _shorten(body));

  static String _shorten(String body) {
    final flat = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    return flat.length <= maxBody ? flat : '${flat.substring(0, maxBody - 1)}…';
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'user': user,
    if (name.isNotEmpty) 'name': name,
    'body': body,
  };

  static ChatQuote? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    return ChatQuote(
      id: id,
      user: raw['user']?.toString() ?? '',
      name: raw['name']?.toString() ?? '',
      body: raw['body']?.toString() ?? '',
    );
  }
}

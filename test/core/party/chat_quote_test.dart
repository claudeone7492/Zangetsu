import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/party/chat_quote.dart';
import 'package:watch_app/core/party/party_dm.dart';

void main() {
  test('a quote keeps the first line of what it answers, on one line', () {
    final quote = ChatQuote.fromMessage(
      id: 'm1',
      user: 'u1',
      body: '  ready for\n\nthe   match?  ',
    );
    expect(quote.body, 'ready for the match?');
  });

  test('a long message is cut and marked as cut', () {
    final quote = ChatQuote.fromMessage(id: 'm1', user: 'u1', body: 'a' * 500);
    expect(quote.body.length, ChatQuote.maxBody);
    expect(quote.body.endsWith('…'), isTrue);
  });

  test('a reply to your own message is recognisable', () {
    final quote = ChatQuote.fromMessage(id: 'm1', user: 'u1', body: 'hi');
    expect(quote.isMine('u1'), isTrue);
    expect(quote.isMine('u2'), isFalse);
    expect(quote.isMine(null), isFalse);
  });

  test('a quote with no id is dropped rather than half-read', () {
    expect(ChatQuote.fromJson({'user': 'u1', 'body': 'hi'}), isNull);
    expect(ChatQuote.fromJson('nonsense'), isNull);
  });

  test('a DM carries its quote across the wire', () {
    final sent = DmMessage(
      id: 'm2',
      from: 'u1',
      to: 'u2',
      body: 'yes, 8pm',
      at: DateTime.fromMillisecondsSinceEpoch(1700000000000),
      replyTo: ChatQuote.fromMessage(id: 'm1', user: 'u2', body: 'when?'),
    );

    // Broadcast payloads go through JSON, so that is what is tested.
    final back = DmMessage.fromJson(
      jsonDecode(jsonEncode(sent.toJson())) as Map<String, dynamic>,
    );

    expect(back, isNotNull);
    expect(back!.body, 'yes, 8pm');
    expect(back.replyTo?.id, 'm1');
    expect(back.replyTo?.body, 'when?');
    expect(back.replyTo?.isMine('u2'), isTrue);
  });

  test('a DM without a quote decodes without one', () {
    final back = DmMessage.fromJson({
      'id': 'm3',
      'from': 'u1',
      'to': 'u2',
      'body': 'hello',
      'at': 1700000000000,
    });
    expect(back?.replyTo, isNull);
  });
}

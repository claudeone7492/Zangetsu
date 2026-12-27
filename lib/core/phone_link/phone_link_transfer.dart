import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'phone_link_server.dart';
import 'phone_link_setting.dart';

/// A transfer that failed, with words a person can act on.
class PhoneLinkTransferError implements Exception {
  const PhoneLinkTransferError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Pulling another device's settings over the local network.
///
/// The other device is running its own [PhoneLinkServer]; this side asks that
/// server for its bundle, with the code its screen shows. Same Wi-Fi only — the
/// request never leaves it, and there is no account in the middle.
abstract final class PhoneLinkTransfer {
  static const Duration timeout = Duration(seconds: 12);

  /// [address] as typed or scanned: `192.168.1.20:46010`, `http://…`, with or
  /// without a trailing slash.
  static Uri addressToUri(String address, {int fallbackPort = kPhoneLinkPort}) {
    var text = address.trim();
    if (text.isEmpty) throw const PhoneLinkTransferError('Type the address shown on the other device.');
    if (!text.startsWith('http://') && !text.startsWith('https://')) {
      text = 'http://$text';
    }
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) {
      throw const PhoneLinkTransferError('That address does not look right.');
    }
    return uri.hasPort ? uri : uri.replace(port: fallbackPort);
  }

  /// Fetches the bundle. Throws [PhoneLinkTransferError] when the other device
  /// cannot be reached, refuses the code, or answers with something that is not
  /// a bundle.
  static Future<PhoneLinkBundle> pull({
    required String address,
    required String code,
    http.Client? client,
    Duration within = timeout,
  }) async {
    final base = addressToUri(address);
    final owned = client == null;
    final httpClient = client ?? http.Client();
    try {
      final response = await httpClient
          .get(
            base.replace(path: '/api/bundle'),
            headers: {PhoneLinkServer.kCodeHeader: code.trim()},
          )
          .timeout(within);
      switch (response.statusCode) {
        case 200:
          break;
        case 403:
          throw const PhoneLinkTransferError('That code was refused. Check the one on the other device.');
        case 429:
          throw const PhoneLinkTransferError('Too many wrong codes on that device. Wait a minute.');
        default:
          throw PhoneLinkTransferError('The other device answered ${response.statusCode}.');
      }
      final bundle = PhoneLinkBundle.tryParse(utf8.decode(response.bodyBytes));
      if (bundle == null) {
        throw const PhoneLinkTransferError('That device sent something that is not a setup.');
      }
      return bundle;
    } on TimeoutException {
      throw const PhoneLinkTransferError('No answer. Check both devices are on the same Wi-Fi.');
    } on SocketException {
      throw const PhoneLinkTransferError('Could not reach that address.');
    } on http.ClientException {
      throw const PhoneLinkTransferError('Could not reach that address.');
    } finally {
      if (owned) httpClient.close();
    }
  }
}

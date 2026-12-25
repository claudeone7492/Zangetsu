import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// HTTP client for the vendored VyseTV scrapers. Their code calls `netClient`
/// directly, so this keeps that name. DoH fallback is applied later by
/// swapping this for the app's resolver-backed client.
final http.Client netClient = IOClient(
  HttpClient()..connectionTimeout = const Duration(seconds: 20),
);

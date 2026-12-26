import 'package:http/http.dart' as http;

/// Shared HTTP client for the ported music module.
///
/// VyseTV routed this through its resilient-DNS `net.dart`; Zangetsu already
/// owns DNS handling in `lib/core/net`, so the port keeps a plain client and
/// leaves transport concerns to the platform.
final http.Client netClient = http.Client();

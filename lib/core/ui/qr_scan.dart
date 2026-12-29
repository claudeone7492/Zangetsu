import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// What a scanned code means to this app.
///
/// Three codes are drawn by these screens: the phone-link address
/// (`http://192.168.1.5:8080`), the pair-sync code
/// (`zangetsu-pair:482913:46081`) and, from Settings, a device address
/// (`192.168.1.20:46080`). One reader turns any of them into the value the
/// screen that opened it asked for, so the parsing is testable without a
/// camera.
class ScannedCode {
  const ScannedCode({this.pairCode, this.endpoint, this.raw = ''});

  /// The 6-digit pairing code, when the code carried one.
  final String? pairCode;

  /// `host:port`, when the code was an address.
  final String? endpoint;

  final String raw;

  bool get isEmpty => pairCode == null && endpoint == null;

  static const pairPrefix = 'zangetsu-pair:';

  /// Reads [raw]. Order matters: a pair code's tail is a port, and a port on
  /// its own is not an address.
  static ScannedCode parse(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return const ScannedCode();
    if (s.startsWith(pairPrefix)) {
      final parts = s.substring(pairPrefix.length).split(':');
      final code = parts.isEmpty ? '' : parts.first.trim();
      if (RegExp(r'^\d{4,8}$').hasMatch(code)) {
        return ScannedCode(pairCode: code, raw: s);
      }
      return const ScannedCode();
    }
    // A bare code (a viewer typed it into a QR of their own).
    if (RegExp(r'^\d{6}$').hasMatch(s)) {
      return ScannedCode(pairCode: s, raw: s);
    }
    final uri = Uri.tryParse(s.contains('://') ? s : 'http://$s');
    if (uri == null || uri.host.isEmpty || uri.scheme != 'http') {
      return const ScannedCode();
    }
    // A name worth dialling has a domain in it, or is this machine. Text
    // without one is a menu, a slogan, anything but an address.
    if (!uri.host.contains('.') && uri.host != 'localhost') {
      return const ScannedCode();
    }
    // Uri drops a port equal to the scheme's default, so the port a device
    // wrote is read from the text — the same rule the LAN field uses.
    final written = RegExp(r':(\d+)(?:/|$)').firstMatch(s);
    final port = written == null ? 46080 : int.parse(written.group(1)!);
    if (port < 1024 || port > 65535) return const ScannedCode();
    return ScannedCode(endpoint: '${uri.host}:$port', raw: s);
  }
}

/// Opens the camera and answers the first QR it reads, or null if the viewer
/// backed out. Nothing is decoded here; callers use [ScannedCode.parse].
Future<String?> scanQr(
  BuildContext context, {
  String title = 'Scan a code',
  String hint = 'Point the camera at the code on the other device.',
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => QrScanScreen(title: title, hint: hint),
    ),
  );
}

/// Reads one QR and comes back. A camera that is not there (most TVs) says so
/// and leaves by the back arrow, rather than failing at a black rectangle.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({
    super.key,
    this.title = 'Scan a code',
    this.hint = 'Point the camera at the code on the other device.',
    this.onDetect,
  });

  final String title;
  final String hint;

  /// Test seam: when set, no camera is created and this receives raw values.
  final void Function(String raw)? onDetect;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  MobileScannerController? _controller;
  bool _handled = false;
  bool _torch = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.onDetect == null) {
      _controller = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .map((s) => s.trim())
        .firstWhere((s) => s.isNotEmpty, orElse: () => '');
    if (raw.isEmpty) return;
    _handled = true;
    Navigator.of(context).pop(raw);
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null) return;
    await c.toggleTorch();
    if (mounted) setState(() => _torch = !_torch);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(widget.title),
        actions: [
          if (_controller != null)
            IconButton(
              tooltip: _torch ? 'Turn the light off' : 'Turn the light on',
              icon: Icon(
                _torch
                    ? Icons.flashlight_off_rounded
                    : Icons.flashlight_on_rounded,
              ),
              onPressed: _toggleTorch,
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_controller != null && _error == null)
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    errorBuilder: (_, error) {
                      // Set during build, then shown instead of the preview.
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          setState(() => _error = error.errorCode.name);
                        }
                      });
                      return const ColoredBox(color: Colors.black);
                    },
                  )
                else
                  ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error == null
                              ? widget.hint
                              : 'The camera is not available here ($_error). '
                                    'Type the code instead.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                // A square cut-out, so it is obvious where to aim.
                IgnorePointer(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: 0.7,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .8),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 14),
              child: Text(
                widget.hint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

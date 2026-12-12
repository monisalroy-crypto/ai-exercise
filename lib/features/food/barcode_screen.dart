import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Full-screen camera that returns the first product barcode it sees.
class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key, this.qr = false});

  /// Scan a QR code (a coach's plan) instead of a product barcode.
  final bool qr;

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  late final _controller = MobileScannerController(
    formats: widget.qr
        ? const [BarcodeFormat.qrCode]
        : const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE],
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.qr ? 'Scan the QR code' : 'Scan a barcode')),
    body: Stack(
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) {
            final code = capture.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
            if (code == null || _done) return;
            _done = true;
            Navigator.pop(context, code);
          },
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  widget.qr
                      ? 'Point the camera at the QR code on your coach\'s phone.'
                      : 'Point the camera at the barcode on the pack.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

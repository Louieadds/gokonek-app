import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// The camera that reads the QR codes of tickets.
class TicketScanner extends StatefulWidget {
  final void Function(String) seen;
  const TicketScanner(this.seen, {super.key});
  @override
  State<TicketScanner> createState() => _TicketScannerState();
}

class _TicketScannerState extends State<TicketScanner> {
  final _c = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  @override
  void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        MobileScanner(controller: _c, onDetect: (b) { for (final x in b.barcodes) { final v = x.rawValue; if (v != null && v.isNotEmpty) { widget.seen(v); return; } } }),
        Center(child: Container(width: 190, height: 190, decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 3), borderRadius: BorderRadius.circular(20)))),
        Positioned(right: 6, bottom: 6, child: IconButton.filled(tooltip: 'Light', style: IconButton.styleFrom(backgroundColor: Colors.black54), icon: const Icon(Icons.flashlight_on, color: Colors.white), onPressed: _c.toggleTorch)),
      ]);
}

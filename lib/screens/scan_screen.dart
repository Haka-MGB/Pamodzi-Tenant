import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../viewmodels/validators.dart';

/// Returns the first landlord code seen by the camera.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});
  @override
  State<ScanScreen> createState() => _ScanState();
}

class _ScanState extends State<ScanScreen> {
  bool done = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan landlord code')),
        body: Column(children: [
          Expanded(
            child: MobileScanner(
              onDetect: (capture) {
                if (done || capture.barcodes.isEmpty) return;
                final code = normalizeCode(capture.barcodes.first.rawValue ?? '');
                if (code == null) return;
                done = true;
                Navigator.pop(context, code);
              },
            ),
          ),
          const SafeArea(top: false, child: Padding(padding: EdgeInsets.all(16), child: Text('Point the camera at the landlord QR code. If the camera does not open, go back and type the code.', textAlign: TextAlign.center))),
        ]),
      );
}

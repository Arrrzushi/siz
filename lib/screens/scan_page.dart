import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../engine/invite_code.dart';
import '../fridge/art/glyphs.dart';
import '../theme/look.dart';
import '../widgets/controls.dart';

/// Camera view that closes with the invite code as soon as it sees one.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  bool _done = false;

  void _seen(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final code = readInviteCode(b.rawValue ?? '');
      if (code != null) {
        _done = true;
        Navigator.pop(context, code);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ink,
    body: SafeArea(
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  'Point at the QR',
                  style: Type.heading.copyWith(color: Colors.white),
                ),
              ),
              IconPress(
                glyph: Glyph.close,
                label: 'Close',
                color: Colors.white,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: MobileScanner(
                  onDetect: _seen,
                  errorBuilder: (context, error) => ColoredBox(
                    color: Colors.white,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          error.errorCode == MobileScannerErrorCode.permissionDenied
                              ? 'SIZ is not allowed to use the camera. Turn it on in Settings, or go back and type the code.'
                              : 'The camera did not start. Go back and type the code instead.',
                          textAlign: TextAlign.center,
                          style: Type.body,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

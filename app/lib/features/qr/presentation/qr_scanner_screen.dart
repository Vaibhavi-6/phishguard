import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/scan_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../scan/presentation/result_screen.dart';
import '../../scan/providers/scan_provider.dart';
import '../../warning/presentation/warning_gate_screen.dart';

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key});

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> with SingleTickerProviderStateMixin {
  final _payloadController = TextEditingController();
  bool _isAnalyzing = false;
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _payloadController.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _processQrPayload(String raw) async {
    final payload = raw.trim();
    if (payload.isEmpty) return;

    setState(() => _isAnalyzing = true);

    try {
      final res = await ref.read(scanProvider.notifier).scan(payload);
      setState(() => _isAnalyzing = false);

      if (res != null && mounted) {
        if (res.verdict == Verdict.dangerous && res.redirectChain.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => WarningGateScreen(result: res)),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => ResultScreen(result: res)),
          );
        }
      }
    } catch (e) {
      setState(() => _isAnalyzing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("QR analysis failed: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("QR Quishing Shield"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cyber Scanner Viewfinder
            Container(
              height: 230,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.primary.withOpacity(0.6), width: 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.qr_code_scanner_rounded, size: 64, color: AppColors.primary),
                      SizedBox(height: 10),
                      Text(
                        "Align QR code within frame",
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                      Text(
                        "PhishGuard inspects links before opening",
                        style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                  // Animated laser sweep line
                  AnimatedBuilder(
                    animation: _animController,
                    builder: (context, child) {
                      return Positioned(
                        top: 20 + _animController.value * 180,
                        left: 20,
                        right: 20,
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.8),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                            color: AppColors.primary,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Manual Payload Input
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      "MANUAL QR PAYLOAD / UPI CODE",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textSecondary,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _payloadController,
                      decoration: const InputDecoration(
                        hintText: "Paste decoded QR string or link...",
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF141414),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: _isAnalyzing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                              )
                            : const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: Text(
                          _isAnalyzing ? "Inspecting QR Payload..." : "Pre-Scan QR Payload",
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                        onPressed: _isAnalyzing ? null : () => _processQrPayload(_payloadController.text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/scan_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../scan/presentation/result_screen.dart';
import '../../scan/providers/scan_provider.dart';
import '../../warning/presentation/warning_gate_screen.dart';

class SmsScannerScreen extends ConsumerStatefulWidget {
  const SmsScannerScreen({super.key});

  @override
  ConsumerState<SmsScannerScreen> createState() => _SmsScannerScreenState();
}

class _SmsScannerScreenState extends ConsumerState<SmsScannerScreen> {
  bool _isScanning = false;
  final List<Map<String, dynamic>> _inboxMessages = [
    {
      "sender": "VK-SBINB",
      "body": "Dear customer, your SBI account KYC is suspended. Update immediately at http://sbi-kyc-pan-update.com to avoid permanent blockage.",
      "time": "Just now",
      "isPhishing": true,
      "status": "threat_flagged",
    },
    {
      "sender": "BP-POWER",
      "body": "Electricity Bill Alert: Dear user, your power supply will be disconnected tonight at 9:30 PM due to unpaid bill. Pay immediately: http://electricity-bill-pay.buzz",
      "time": "10 mins ago",
      "isPhishing": true,
      "status": "threat_flagged",
    },
    {
      "sender": "HDFCBK",
      "body": "Your HDFC Bank account xx1234 has been debited by Rs 450.00 at Swiggy. Avail Bal: Rs 42,150.00.",
      "time": "2 hours ago",
      "isPhishing": false,
      "status": "safe",
    },
    {
      "sender": "AMAZON",
      "body": "Your OTP for logging into Amazon account is 492018. Valid for 10 minutes. Do not share it with anyone.",
      "time": "Yesterday",
      "isPhishing": false,
      "status": "safe",
    },
  ];

  Future<void> _analyzeMessage(Map<String, dynamic> msg) async {
    setState(() => _isScanning = true);
    final text = msg["body"] as String;
    final res = await ref.read(scanProvider.notifier).scan(text);
    setState(() => _isScanning = false);

    if (res != null && mounted) {
      if (res.verdict == Verdict.dangerous && res.redirectChain.isNotEmpty) {
        // Open Warning Gate interceptor if malicious link found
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
  }

  final _smsController = TextEditingController();

  @override
  void dispose() {
    _smsController.dispose();
    super.dispose();
  }

  Future<void> _scanCustomSms() async {
    final text = _smsController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter or paste an SMS message to analyze.")),
      );
      return;
    }

    setState(() => _isScanning = true);
    final res = await ref.read(scanProvider.notifier).scan(text);
    setState(() => _isScanning = false);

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
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "SMS Phishing Shield",
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Shield Overview Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF141414), // Solid matte black SaaS card
                borderRadius: BorderRadius.circular(20),
                boxShadow: AppColors.cardShadow,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Automatic Smishing Inspection",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    "Analyzes message semantics, pressure tactics, and extracts links to verify against domain intelligence before you tap.",
                    style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    "Inspect SMS Message",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF141414),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAF8),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE5E5E0)),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: TextField(
                      controller: _smsController,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 13, color: Color(0xFF141414)),
                      decoration: const InputDecoration(
                        hintText: "Paste SMS message or sender details here...",
                        hintStyle: TextStyle(fontSize: 12, color: Color(0xFF9E9E9E)),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF141414),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: _isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.shield_outlined, size: 16),
                      label: Text(
                        _isScanning ? "Scanning Smishing..." : "Analyze SMS Threat",
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      onPressed: _isScanning ? null : _scanCustomSms,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "INBOX MESSAGE LOGS",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 10),

            if (_isScanning)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else
              ..._inboxMessages.map((msg) {
                final isPhish = msg["isPhishing"] as bool;
                final color = isPhish ? AppColors.dangerous : AppColors.safe;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: color.withOpacity(0.5)),
                              ),
                              child: Text(
                                msg["sender"] as String,
                                style: TextStyle(
                                  color: color,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              msg["time"] as String,
                              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          msg["body"] as String,
                          style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: color,
                                side: BorderSide(color: color.withOpacity(0.5)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              icon: Icon(isPhish ? Icons.warning_rounded : Icons.check_circle, size: 16),
                              label: Text(
                                isPhish ? "Scan & Intercept" : "Verify Safety",
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              onPressed: () => _analyzeMessage(msg),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

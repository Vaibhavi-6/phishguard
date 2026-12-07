import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../scan/providers/scan_provider.dart';

class TransactionGuardScreen extends ConsumerStatefulWidget {
  const TransactionGuardScreen({super.key});

  @override
  ConsumerState<TransactionGuardScreen> createState() => _TransactionGuardScreenState();
}

class _TransactionGuardScreenState extends ConsumerState<TransactionGuardScreen> {
  final _payeeController = TextEditingController(text: "sbi-kyc-verification.top@upi");
  final _amountController = TextEditingController(text: "5000");

  bool _isChecking = false;
  bool _isBlocked = false;
  String _blockedReason = "";
  int _coolingSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _payeeController.dispose();
    _amountController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(int seconds) {
    setState(() => _coolingSeconds = seconds);
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_coolingSeconds > 0) {
        setState(() => _coolingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _handlePayment() async {
    final payee = _payeeController.text.trim();
    final amount = double.tryParse(_amountController.text.trim()) ?? 0.0;

    if (payee.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid payee and amount.")),
      );
      return;
    }

    setState(() => _isChecking = true);

    final recentScans = ref.read(scanProvider).history.map((s) => s.scanId).toList();
    final client = ref.read(apiClientProvider);

    try {
      final res = await client.checkGuard(payee, amount, recentScans);
      setState(() => _isChecking = false);

      final allowed = res['allowed'] as bool? ?? true;
      if (!allowed) {
        setState(() {
          _isBlocked = true;
          _blockedReason = res['reason'] as String? ?? "High risk transfer detected.";
        });
        final coolSec = (res['cooling_off_seconds'] as num?)?.toInt() ?? 60;
        _startTimer(coolSec);
      } else {
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: AppColors.surfaceElevated,
              title: const Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: AppColors.safe),
                  SizedBox(width: 8),
                  Text("Transfer Cleared"),
                ],
              ),
              content: Text(
                "No phishing correlations detected. Payment of ₹${amount.toStringAsFixed(0)} to $payee authorized.",
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Done"),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      setState(() => _isChecking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Guard check failed: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isBlocked) {
      return _buildInterstitial();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Transaction Guard"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cyber Defense Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined, color: AppColors.primary, size: 32),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Active Payment Shield",
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Prevents financial loss by correlating transactions with recent suspicious links and blocklisted domains.",
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Mock Transfer Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "MOCK UPI PAYMENT",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _payeeController,
                      decoration: const InputDecoration(
                        labelText: "Payee UPI VPA or Domain",
                        prefixIcon: Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: "Amount (₹)",
                        prefixIcon: Icon(Icons.currency_rupee_rounded, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(height: 24),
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
                          icon: _isChecking
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                )
                              : const Icon(Icons.shield_outlined, size: 18),
                          label: Text(
                            _isChecking ? "Verifying Guard Shield..." : "Verify & Pay Securely",
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                          ),
                          onPressed: _isChecking ? null : _handlePayment,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
      ),
    );
  }

  Widget _buildInterstitial() {
    return Scaffold(
      backgroundColor: const Color(0xFF1E0808),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.dangerous_rounded, color: AppColors.dangerous, size: 84),
              const SizedBox(height: 20),
              const Text(
                "TRANSACTION INTERCEPTED",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.dangerous,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _blockedReason,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textPrimary, fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 28),

              // Cooling-off Timer Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dangerous.withOpacity(0.5)),
                ),
                child: Column(
                  children: [
                    const Text(
                      "MANDATORY COOLING-OFF PERIOD",
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      "${_coolingSeconds}s",
                      style: const TextStyle(
                        color: AppColors.dangerous,
                        fontSize: 48,
                        fontWeight: FontWeight.w900,
                        fontFamily: "monospace",
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      "Phishing victims are pressured into instant payments. Take a moment to verify.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 36),

              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.safe,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text("Cancel & Protect My Funds"),
                onPressed: () => setState(() => _isBlocked = false),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.dangerous,
                  side: const BorderSide(color: AppColors.dangerous),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _coolingSeconds > 0
                    ? null
                    : () {
                        setState(() => _isBlocked = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Override accepted after cooling off.")),
                        );
                      },
                child: Text(_coolingSeconds > 0 ? "Override Locked (${_coolingSeconds}s)" : "Authorize Override"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

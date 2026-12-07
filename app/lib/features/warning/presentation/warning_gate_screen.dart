import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/scan_result.dart';
import '../../../core/theme/app_colors.dart';

class WarningGateScreen extends StatefulWidget {
  final ScanResult result;

  const WarningGateScreen({super.key, required this.result});

  @override
  State<WarningGateScreen> createState() => _WarningGateScreenState();
}

class _WarningGateScreenState extends State<WarningGateScreen> {
  bool _confirmedRisk = false;

  Future<void> _proceedAnyway() async {
    final uri = Uri.tryParse(widget.result.target);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final res = widget.result;

    return Scaffold(
      backgroundColor: const Color(0xFF1F0606),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              // Warning Icon & Header
              const Center(
                child: Icon(
                  Icons.gpp_maybe_rounded,
                  color: AppColors.dangerous,
                  size: 96,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "PRE-REDIRECT INTERCEPTION",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.dangerous,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "PhishGuard intercepted this link before your browser could open it.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),

              // Threat Destination Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dangerous.withOpacity(0.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "INTERCEPTED DESTINATION",
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.dangerous,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      res.target,
                      style: const TextStyle(
                        fontFamily: "monospace",
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Divider(height: 24, color: AppColors.border),
                    Text(
                      res.explanation,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Action 1: Safe Exit (Recommended)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.safe,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                icon: const Icon(Icons.security_rounded),
                label: const Text(
                  "Block & Return to Safety (Recommended)",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(height: 12),

              // Action 2: Proceed Anyway (Behind Checkbox confirmation)
              CheckboxListTile(
                value: _confirmedRisk,
                onChanged: (val) => setState(() => _confirmedRisk = val ?? false),
                activeColor: AppColors.dangerous,
                checkColor: Colors.white,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  "I understand this site poses severe financial or identity theft risk.",
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const SizedBox(height: 4),

              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.dangerous,
                  side: BorderSide(
                    color: _confirmedRisk ? AppColors.dangerous : AppColors.border,
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _confirmedRisk ? _proceedAnyway : null,
                child: const Text("Proceed Anyway to Malicious Site"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

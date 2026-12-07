import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ScanInspectorCard extends StatelessWidget {
  final TextEditingController inputController;
  final int activeScannerMode; // 0: URL, 1: SMS, 2: Voice, 3: Transaction, 4: QR
  final ValueChanged<int> onScannerModeChanged;
  final VoidCallback onPaste;
  final VoidCallback onScan;
  final bool isLoading;
  final String? errorMessage;
  final Function(String text) onSelectPreset;

  const ScanInspectorCard({
    super.key,
    required this.inputController,
    required this.activeScannerMode,
    required this.onScannerModeChanged,
    required this.onPaste,
    required this.onScan,
    required this.isLoading,
    this.errorMessage,
    required this.onSelectPreset,
  });

  static const List<Map<String, dynamic>> scannerModes = [
    {"label": "Link", "icon": Icons.link_rounded},
    {"label": "SMS", "icon": Icons.sms_outlined},
    {"label": "Voice", "icon": Icons.record_voice_over_outlined},
    {"label": "Payment", "icon": Icons.payments_outlined},
    {"label": "QR Code", "icon": Icons.qr_code_scanner_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Mode Tabs (Link, SMS, Voice, Payment, QR)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: const Color(0xFFF8FAFC),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: List.generate(scannerModes.length, (index) {
                  final isSelected = index == activeScannerMode;
                  final mode = scannerModes[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => onScannerModeChanged(index),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: isSelected ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected ? AppColors.border : Colors.transparent,
                          ),
                          boxShadow: isSelected ? AppColors.cardShadow : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              mode["icon"] as IconData,
                              size: 14,
                              color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              mode["label"] as String,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),

          // Text Input Box & Action Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      "Payload / Destination",
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    InkWell(
                      onTap: onPaste,
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.content_paste_rounded, size: 11, color: AppColors.textSecondary),
                            SizedBox(width: 3),
                            Text(
                              "Paste",
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Text field
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: TextField(
                    controller: inputController,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontFamily: "monospace",
                      color: AppColors.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      hintText: "Enter URL, paste SMS text, transaction alert, or domain...",
                      hintStyle: TextStyle(
                        fontSize: 11.5,
                        fontFamily: "sans-serif",
                        color: AppColors.textMuted,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),

                if (errorMessage != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    errorMessage!,
                    style: const TextStyle(color: AppColors.dangerous, fontSize: 11.5),
                  ),
                ],
                const SizedBox(height: 10),

                // Analyze Threat Button (Cyan gradient)
                InkWell(
                  onTap: isLoading ? null : onScan,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF08BDBA), Color(0xFF0284C7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF08BDBA).withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.0,
                                color: Colors.white,
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.shield_outlined, color: Colors.white, size: 16),
                                SizedBox(width: 7),
                                Text(
                                  "Analyze Threat Risk",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Instant Demo Test Presets
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                top: BorderSide(color: AppColors.borderSubtle, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "DEMO INCIDENTS",
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 5,
                  children: [
                    _PresetChip(
                      label: "Fake SBI KYC",
                      isDanger: true,
                      onTap: () => onSelectPreset("Dear customer, your SBI account KYC is suspended. Update immediately at http://sbi-kyc-pan-update.com"),
                    ),
                    _PresetChip(
                      label: "PayPa1 Typosquat",
                      isDanger: true,
                      onTap: () => onSelectPreset("http://paypa1-security-verification.com/webscr"),
                    ),
                    _PresetChip(
                      label: "Electricity Cut",
                      isDanger: true,
                      onTap: () => onSelectPreset("Electricity Bill Alert: Your power cut tonight at 9 PM due to unpaid bill. Pay immediately at http://electricity-bill-pay.buzz"),
                    ),
                    _PresetChip(
                      label: "Official HDFC Bank",
                      isDanger: false,
                      onTap: () => onSelectPreset("https://www.hdfcbank.com"),
                    ),
                    _PresetChip(
                      label: "🛡️ Warning Gate Demo",
                      isDanger: true,
                      onTap: () => onSelectPreset("TRIGGER_INTERCEPT_DEMO"),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  final String label;
  final bool isDanger;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.isDanger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDanger ? const Color(0xFFFEE2E2) : const Color(0xFFDCFCE7);
    final fg = isDanger ? const Color(0xFFDC2626) : const Color(0xFF15803D);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

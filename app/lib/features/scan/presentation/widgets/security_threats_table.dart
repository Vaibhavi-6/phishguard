import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ThreatRowItem {
  final String id;
  final String title;
  final String code;
  final String asset;
  final int riskLevel; // 1 to 5
  final String status; // "Blocked", "Investigating", "Protected"
  final IconData icon;
  final Color iconColor;
  final String samplePayload;

  const ThreatRowItem({
    required this.id,
    required this.title,
    required this.code,
    required this.asset,
    required this.riskLevel,
    required this.status,
    required this.icon,
    required this.iconColor,
    required this.samplePayload,
  });
}

class SecurityThreatsTable extends StatelessWidget {
  final Function(String payload)? onSelectThreat;

  const SecurityThreatsTable({super.key, this.onSelectThreat});

  static const List<ThreatRowItem> defaultThreats = [
    ThreatRowItem(
      id: "th-1",
      title: "SBI KYC Phish Smish",
      code: "SPH-101",
      asset: "SMS Gateway #3",
      riskLevel: 5,
      status: "Blocked",
      icon: Icons.phonelink_lock_rounded,
      iconColor: Color(0xFF08BDBA),
      samplePayload: "Dear customer, your SBI account KYC is suspended. Update immediately at http://sbi-kyc-pan-update.com",
    ),
    ThreatRowItem(
      id: "th-2",
      title: "PayPa1 Typosquat URL",
      code: "VSG-309",
      asset: "EU-West-1 Proxy",
      riskLevel: 4,
      status: "Investigating",
      icon: Icons.link_off_rounded,
      iconColor: Color(0xFF0EA5E9),
      samplePayload: "http://paypa1-security-verification.com/webscr",
    ),
    ThreatRowItem(
      id: "th-3",
      title: "Electricity Cut Vishing",
      code: "VEM-204",
      asset: "Voice Trunk Line",
      riskLevel: 4,
      status: "Investigating",
      icon: Icons.headset_mic_rounded,
      iconColor: Color(0xFF2DD4BF),
      samplePayload: "Electricity Bill Alert: Your power will be disconnected at 9 PM due to unpaid bill. Pay immediately at http://electricity-bill-pay.buzz",
    ),
    ThreatRowItem(
      id: "th-4",
      title: "Official HDFC Portal",
      code: "VER-882",
      asset: "Primary NetBanking",
      riskLevel: 0,
      status: "Protected",
      icon: Icons.verified_user_rounded,
      iconColor: Color(0xFF10B981),
      samplePayload: "https://www.hdfcbank.com",
    ),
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
          // Header Row with Sort and Filter
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.white,
                    size: 13,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  "Security Threats",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                _MiniActionButton(
                  icon: Icons.swap_vert_rounded,
                  label: "Sort",
                  onTap: () {},
                ),
                const SizedBox(width: 6),
                _MiniActionButton(
                  icon: Icons.filter_list_rounded,
                  label: "Filter",
                  onTap: () {},
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.borderSubtle),

          // Threat Items List
          ...defaultThreats.map((threat) {
            return InkWell(
              onTap: () {
                if (onSelectThreat != null) {
                  onSelectThreat!(threat.samplePayload);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.borderSubtle, width: 1),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Line 1: Icon + Title + Status Pill
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: threat.iconColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            threat.icon,
                            color: threat.iconColor,
                            size: 15,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            threat.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _StatusPill(status: threat.status),
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Line 2: Asset / Code + Risk Bar
                    Padding(
                      padding: const EdgeInsets.only(left: 36),
                      child: Row(
                        children: [
                          Text(
                            "${threat.asset} • ${threat.code}",
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          // Risk meter
                          Row(
                            children: List.generate(5, (index) {
                              final isFilled = index < threat.riskLevel;
                              Color barColor;
                              if (threat.riskLevel >= 4) {
                                barColor = const Color(0xFFEF4444);
                              } else if (threat.riskLevel >= 2) {
                                barColor = const Color(0xFF0284C7);
                              } else {
                                barColor = const Color(0xFF10B981);
                              }

                              return Container(
                                width: 4.5,
                                height: 9,
                                margin: const EdgeInsets.only(left: 2),
                                decoration: BoxDecoration(
                                  color: isFilled ? barColor : const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(1),
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    switch (status.toLowerCase()) {
      case "blocked":
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFDC2626);
        break;
      case "investigating":
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        break;
      case "protected":
      default:
        bg = const Color(0xFFE0F2FE);
        fg = const Color(0xFF0369A1);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MiniActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MiniActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(icon, size: 11, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

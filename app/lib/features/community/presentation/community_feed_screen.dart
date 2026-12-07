import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../scan/providers/scan_provider.dart';

class CommunityFeedScreen extends ConsumerStatefulWidget {
  const CommunityFeedScreen({super.key});

  @override
  ConsumerState<CommunityFeedScreen> createState() => _CommunityFeedScreenState();
}

class _CommunityFeedScreenState extends ConsumerState<CommunityFeedScreen> {
  final List<Map<String, dynamic>> _communityThreats = [
    {
      "domain": "sbi-kyc-verification.top",
      "target": "State Bank of India",
      "reports": 12,
      "status": "Active Blocklist",
      "firstSeen": "2 hours ago",
    },
    {
      "domain": "hdfc-netbanking-alert.xyz",
      "target": "HDFC Bank",
      "reports": 8,
      "status": "Active Blocklist",
      "firstSeen": "5 hours ago",
    },
    {
      "domain": "paypa1-security-update.com",
      "target": "PayPal (Homoglyph)",
      "reports": 15,
      "status": "Active Blocklist",
      "firstSeen": "1 day ago",
    },
    {
      "domain": "electricity-bill-pay.buzz",
      "target": "Utility Power Cut Scam",
      "reports": 6,
      "status": "Active Blocklist",
      "firstSeen": "1 day ago",
    },
    {
      "domain": "challan-traffic-police-fine-urgent.xyz",
      "target": "Traffic Police Impersonator",
      "reports": 4,
      "status": "Active Blocklist",
      "firstSeen": "2 days ago",
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Community Threat Feed"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Stats Banner
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.cyberGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Decentralized Defense Mesh",
                    style: TextStyle(
                      color: Color(0xFF090D16),
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "Community reports reaching threshold (K>=3) automatically promote domains into the live blocking registry across all PhishGuard users.",
                    style: TextStyle(color: Color(0xFF090D16), fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              "RECENT COMMUNITY THREATS",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
            ),
            const SizedBox(height: 10),

            ..._communityThreats.map((item) {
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
                              color: AppColors.dangerous.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.dangerous.withOpacity(0.4)),
                            ),
                            child: Text(
                              "${item['reports']} REPORTS",
                              style: const TextStyle(
                                color: AppColors.dangerous,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item["firstSeen"] as String,
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item["domain"] as String,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                          fontFamily: "monospace",
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Impersonating: ${item['target']}",
                        style: const TextStyle(color: AppColors.primary, fontSize: 13),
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../scan/providers/scan_provider.dart';

class VoiceScannerScreen extends ConsumerStatefulWidget {
  const VoiceScannerScreen({super.key});

  @override
  ConsumerState<VoiceScannerScreen> createState() => _VoiceScannerScreenState();
}

class _VoiceScannerScreenState extends ConsumerState<VoiceScannerScreen> {
  final _transcriptController = TextEditingController();
  bool _isAnalyzing = false;
  Map<String, dynamic>? _analysisResult;

  @override
  void dispose() {
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _analyzeVoice([String? customTranscript]) async {
    final text = customTranscript ?? _transcriptController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter or select a call transcript.")),
      );
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _transcriptController.text = text;
    });

    try {
      final client = ref.read(apiClientProvider);
      final res = await client.analyzeVoice(transcript: text);
      setState(() {
        _isAnalyzing = false;
        _analysisResult = res;
      });
    } catch (e) {
      setState(() => _isAnalyzing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Voice analysis error: $e")),
      );
    }
  }

  Color _getVerdictColor(String verdict) {
    switch (verdict.toLowerCase()) {
      case "safe":
        return AppColors.safe;
      case "suspicious":
        return AppColors.suspicious;
      case "dangerous":
      default:
        return AppColors.dangerous;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Voice Vishing Shield"),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Honest Disclaimer Banner (Section 10 Phase 4 requirement)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 22),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Defensive Audio Intelligence: Analyzes recorded calls, voicemails, and audio files for social engineering and vishing coercion.",
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Transcript / Call Input Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.mic_rounded, color: AppColors.primary, size: 20),
                        SizedBox(width: 8),
                        Text(
                          "Call Audio / Transcript",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _transcriptController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        hintText: "Enter call audio transcript, voice note message, or transcription...",
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: const Color(0xFF141414),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _isAnalyzing ? null : () => _analyzeVoice(),
                      icon: _isAnalyzing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                            )
                          : const Icon(Icons.record_voice_over_rounded, size: 18),
                      label: Text(
                        _isAnalyzing ? "Transcribing & Detecting..." : "Inspect Call Audio",
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Analysis Result Section
            if (_analysisResult != null) ...[
              _buildAnalysisResultCard(_analysisResult!),
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildAnalysisResultCard(Map<String, dynamic> res) {
    final verdict = res["verdict"] as String? ?? "dangerous";
    final riskScore = (res["risk_score"] as num?)?.toDouble() ?? 0.0;
    final color = _getVerdictColor(verdict);
    final intents = (res["detected_intents"] as List<dynamic>?) ?? [];
    final advice = (res["advice"] as List<dynamic>?) ?? [];
    final explanation = res["explanation"] as String? ?? "";

    return Card(
      color: AppColors.surfaceElevated,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  verdict == "safe" ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
                  color: color,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text(
                  verdict.toUpperCase(),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: color,
                    letterSpacing: 1.5,
                  ),
                ),
                const Spacer(),
                Text(
                  "Risk: ${(riskScore * 100).toStringAsFixed(0)}%",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Detected Intents Chips
            if (intents.isNotEmpty) ...[
              const Text(
                "DETECTED FRAUD INTENTS",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: intents.map((i) {
                  final name = (i["name"] as String? ?? "").replaceAll("_", " ").toUpperCase();
                  return Chip(
                    backgroundColor: AppColors.dangerous.withOpacity(0.15),
                    side: const BorderSide(color: AppColors.dangerous),
                    avatar: const Icon(Icons.warning_amber_rounded, size: 16, color: AppColors.dangerous),
                    label: Text(
                      name,
                      style: const TextStyle(color: AppColors.dangerous, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
            ],

            // Explanation
            const Text(
              "ASSESSMENT",
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
            ),
            const SizedBox(height: 6),
            Text(
              explanation,
              style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 16),

            // Advice
            if (advice.isNotEmpty) ...[
              const Text(
                "ACTION PLAN",
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.textSecondary, letterSpacing: 1),
              ),
              const SizedBox(height: 8),
              ...advice.map((adv) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline, color: AppColors.safe, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            adv.toString(),
                            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}

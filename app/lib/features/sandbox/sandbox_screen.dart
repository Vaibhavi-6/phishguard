import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../../core/constants/api_constants.dart';
import '../../core/theme/app_colors.dart';

// ─────────────────────────────────────────────────
// DATA MODELS
// ─────────────────────────────────────────────────

enum SandboxInputType { url, qr, apk }

enum RiskLevel { safe, suspicious, malicious }

class SandboxResult {
  final String scanId;
  final String input;
  final String inputType;
  final List<String> redirectChain;
  final String finalUrl;
  final String? screenshotB64;
  final String pageTitle;
  final List<String> networkRequests;
  final bool hasLoginForm;
  final bool hasPasswordField;
  final bool autoDownloadDetected;
  final bool jsObfuscationDetected;
  final int riskScore;
  final String riskLevel;
  final List<String> reasons;
  final Map<String, dynamic> virustotal;
  final String verdict;
  final int scanDurationMs;

  // APK-specific
  final List<String> permissions;
  final List<String> highRiskPermissions;
  final List<String> hardcodedUrls;
  final List<String> hardcodedIps;
  final List<String> suspiciousMethods;
  final String packageName;
  final String apkHash;

  const SandboxResult({
    required this.scanId,
    required this.input,
    required this.inputType,
    required this.redirectChain,
    required this.finalUrl,
    this.screenshotB64,
    required this.pageTitle,
    required this.networkRequests,
    required this.hasLoginForm,
    required this.hasPasswordField,
    required this.autoDownloadDetected,
    required this.jsObfuscationDetected,
    required this.riskScore,
    required this.riskLevel,
    required this.reasons,
    required this.virustotal,
    required this.verdict,
    required this.scanDurationMs,
    this.permissions = const [],
    this.highRiskPermissions = const [],
    this.hardcodedUrls = const [],
    this.hardcodedIps = const [],
    this.suspiciousMethods = const [],
    this.packageName = '',
    this.apkHash = '',
  });

  factory SandboxResult.fromJson(Map<String, dynamic> json) => SandboxResult(
        scanId: json['scan_id'] ?? '',
        input: json['input'] ?? '',
        inputType: json['input_type'] ?? 'URL',
        redirectChain: List<String>.from(json['redirect_chain'] ?? []),
        finalUrl: json['final_url'] ?? '',
        screenshotB64: json['screenshot_b64'],
        pageTitle: json['page_title'] ?? '',
        networkRequests: List<String>.from(json['network_requests'] ?? []),
        hasLoginForm: json['has_login_form'] ?? false,
        hasPasswordField: json['has_password_field'] ?? false,
        autoDownloadDetected: json['auto_download_detected'] ?? false,
        jsObfuscationDetected: json['js_obfuscation_detected'] ?? false,
        riskScore: (json['risk_score'] as num?)?.toInt() ?? 0,
        riskLevel: json['risk_level'] ?? 'SAFE',
        reasons: List<String>.from(json['reasons'] ?? []),
        virustotal: Map<String, dynamic>.from(json['virustotal'] ?? {}),
        verdict: json['verdict'] ?? 'CLEAN',
        scanDurationMs: (json['scan_duration_ms'] as num?)?.toInt() ?? 0,
        permissions: List<String>.from(json['permissions'] ?? []),
        highRiskPermissions: List<String>.from(json['high_risk_permissions'] ?? []),
        hardcodedUrls: List<String>.from(json['hardcoded_urls'] ?? []),
        hardcodedIps: List<String>.from(json['hardcoded_ips'] ?? []),
        suspiciousMethods: List<String>.from(json['suspicious_methods'] ?? []),
        packageName: json['package_name'] ?? '',
        apkHash: json['apk_hash_sha256'] ?? '',
      );

  RiskLevel get risk {
    switch (riskLevel.toUpperCase()) {
      case 'MALICIOUS':
        return RiskLevel.malicious;
      case 'SUSPICIOUS':
        return RiskLevel.suspicious;
      default:
        return RiskLevel.safe;
    }
  }
}

// ─────────────────────────────────────────────────
// SANDBOX SCREEN
// ─────────────────────────────────────────────────

class SandboxScreen extends StatefulWidget {
  const SandboxScreen({super.key});

  @override
  State<SandboxScreen> createState() => _SandboxScreenState();
}

class _SandboxScreenState extends State<SandboxScreen>
    with TickerProviderStateMixin {
  final TextEditingController _urlController = TextEditingController();
  SandboxInputType _inputType = SandboxInputType.url;
  bool _isAnalyzing = false;
  SandboxResult? _result;
  String? _error;
  String? _selectedApkPath;
  String? _selectedApkName;
  late AnimationController _resultController;
  late Animation<double> _resultFade;

  String get _baseUrl => '${ApiConstants.baseUrl}/v1/sandbox';

  @override
  void initState() {
    super.initState();
    _resultController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _resultFade = CurvedAnimation(parent: _resultController, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _urlController.dispose();
    _resultController.dispose();
    super.dispose();
  }

  // ── API Calls ──────────────────────────────────

  Future<void> _analyzeUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    setState(() { _isAnalyzing = true; _result = null; _error = null; });
    try {
      final endpoint = _inputType == SandboxInputType.qr ? '/qr' : '/url';
      final resp = await http.post(
        Uri.parse('$_baseUrl$endpoint'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'url': url, 'source': _inputType.name}),
      ).timeout(const Duration(seconds: 60));

      if (resp.statusCode == 200) {
        setState(() => _result = SandboxResult.fromJson(jsonDecode(resp.body)));
        _resultController.forward(from: 0);
      } else {
        setState(() => _error = jsonDecode(resp.body)['detail'] ?? 'Analysis failed');
      }
    } on SocketException {
      setState(() => _error = 'Cannot reach backend server. Is it running?');
    } catch (e) {
      setState(() => _error = 'Error: $e');
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _analyzeApk() async {
    if (_selectedApkPath == null) return;
    setState(() { _isAnalyzing = true; _result = null; _error = null; });
    try {
      final request = http.MultipartRequest('POST', Uri.parse('$_baseUrl/apk'));
      request.files.add(await http.MultipartFile.fromPath(
        'file', _selectedApkPath!,
        contentType: MediaType('application', 'vnd.android.package-archive'),
      ));
      final streamed = await request.send().timeout(const Duration(minutes: 5));
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode == 200) {
        setState(() => _result = SandboxResult.fromJson(jsonDecode(resp.body)));
        _resultController.forward(from: 0);
      } else {
        setState(() => _error = jsonDecode(resp.body)['detail'] ?? 'APK analysis failed');
      }
    } on SocketException {
      setState(() => _error = 'Cannot reach backend server.');
    } catch (e) {
      setState(() => _error = 'Error: $e');
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _pickApk() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['apk'],
    );
    if (result != null && result.files.single.path != null) {
      setState(() {
        _selectedApkPath = result.files.single.path;
        _selectedApkName = result.files.single.name;
      });
    }
  }

  Color get _riskColor {
    if (_result == null) return AppColors.primary;
    switch (_result!.risk) {
      case RiskLevel.malicious: return AppColors.dangerous;
      case RiskLevel.suspicious: return AppColors.suspicious;
      case RiskLevel.safe: return AppColors.safe;
    }
  }

  Color get _riskBg {
    if (_result == null) return AppColors.primaryLight;
    switch (_result!.risk) {
      case RiskLevel.malicious: return AppColors.dangerousBg;
      case RiskLevel.suspicious: return AppColors.suspiciousBg;
      case RiskLevel.safe: return AppColors.safeBg;
    }
  }

  // ── Build ──────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          _buildAppBar(),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTypeSelector(),
                  const SizedBox(height: 16),
                  _buildInputSection(),
                  const SizedBox(height: 14),
                  _buildAnalyzeButton(),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    _buildErrorCard(),
                  ],
                  if (_isAnalyzing) ...[
                    const SizedBox(height: 24),
                    _buildAnalyzingState(),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 24),
                    FadeTransition(
                      opacity: _resultFade,
                      child: _buildResultSection(),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      backgroundColor: AppColors.background,
      elevation: 0,
      pinned: true,
      expandedHeight: 100,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 18, bottom: 16),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.biotech_rounded, color: Colors.white, size: 15),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    'Sandbox Analyzer',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.4,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.safeBg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBBE5C2)),
                  ),
                  child: Text(
                    'ISOLATED',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppColors.safeText,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        background: Container(color: AppColors.background),
      ),
    );
  }

  Widget _buildTypeSelector() {
    final types = [
      (SandboxInputType.url, Icons.link_rounded, 'URL / Link'),
      (SandboxInputType.qr, Icons.qr_code_rounded, 'QR Code'),
      (SandboxInputType.apk, Icons.android_rounded, 'APK File'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: types.map((t) {
          final selected = _inputType == t.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _inputType = t.$1;
                _result = null;
                _error = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: selected
                      ? Border.all(color: AppColors.border)
                      : null,
                  boxShadow: selected ? AppColors.cardShadow : null,
                ),
                child: Column(
                  children: [
                    Icon(t.$2,
                      size: 18,
                      color: selected ? AppColors.primary : AppColors.textMuted),
                    const SizedBox(height: 4),
                    Text(t.$3,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.primary : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildInputSection() {
    if (_inputType == SandboxInputType.apk) return _buildApkPicker();

    final hint = _inputType == SandboxInputType.qr
        ? 'Paste QR-decoded URL or content…'
        : 'https://suspicious-link.com or shortened URL…';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _urlController,
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 3,
            minLines: 1,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: GoogleFonts.plusJakartaSans(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
              filled: false,
            ),
          ),
          if (_urlController.text.isNotEmpty) ...[
            Divider(color: AppColors.border, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _urlController.text,
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.clear_rounded, size: 16),
                    color: AppColors.textMuted,
                    onPressed: () {
                      _urlController.clear();
                      setState(() {});
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  ),
                ],
              ),
            ),
          ] else ...[
            Divider(color: AppColors.border, height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.paste_rounded, size: 14),
                    label: Text('Paste',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12, fontWeight: FontWeight.w600)),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    ),
                    onPressed: () async {
                      final data = await Clipboard.getData('text/plain');
                      if (data?.text != null) {
                        _urlController.text = data!.text!;
                        setState(() {});
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildApkPicker() {
    return GestureDetector(
      onTap: _pickApk,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _selectedApkPath != null ? AppColors.primary : AppColors.border,
          ),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _selectedApkPath != null
                    ? AppColors.primaryLight
                    : AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                _selectedApkPath != null
                    ? Icons.android_rounded
                    : Icons.upload_file_rounded,
                size: 24,
                color: _selectedApkPath != null
                    ? AppColors.primary
                    : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _selectedApkName ?? 'Tap to select APK file',
              style: GoogleFonts.plusJakartaSans(
                color: _selectedApkPath != null
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
            if (_selectedApkPath == null) ...[
              const SizedBox(height: 4),
              Text('Max 100MB • Static decompilation analysis',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAnalyzeButton() {
    final canAnalyze = _inputType == SandboxInputType.apk
        ? _selectedApkPath != null
        : _urlController.text.isNotEmpty;

    return AnimatedOpacity(
      opacity: canAnalyze ? 1.0 : 0.4,
      duration: const Duration(milliseconds: 200),
      child: SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          onPressed: _isAnalyzing || !canAnalyze
              ? null
              : _inputType == SandboxInputType.apk
                  ? _analyzeApk
                  : _analyzeUrl,
          icon: _isAnalyzing
              ? const SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.play_arrow_rounded, size: 20),
          label: Text(
            _isAnalyzing ? 'Analyzing…' : 'Run Sandbox Analysis',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnalyzingState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        children: [
          const SizedBox(
            width: 36,
            height: 36,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Running in isolated sandbox…',
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _inputType == SandboxInputType.apk
                ? 'Decompiling APK • Scanning permissions • Checking IPs'
                : 'Visiting URL in headless browser • Checking PhishTank • Safe Browsing',
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerousBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.dangerous.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.dangerous, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_error!,
              style: GoogleFonts.plusJakartaSans(
                color: AppColors.dangerousText, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  // ── Result Section ─────────────────────────────

  Widget _buildResultSection() {
    final r = _result!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildVerdictBanner(r),
        const SizedBox(height: 14),
        _buildRiskMeter(r),
        if (r.reasons.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildReasonsCard(r),
        ],
        if (r.screenshotB64 != null) ...[
          const SizedBox(height: 14),
          _buildScreenshot(r.screenshotB64!),
        ],
        if (r.redirectChain.length > 1) ...[
          const SizedBox(height: 14),
          _buildRedirectChain(r),
        ],
        if (r.inputType == 'APK') ...[
          const SizedBox(height: 14),
          _buildApkDetails(r),
        ] else ...[
          if (r.hasPasswordField || r.hasLoginForm ||
              r.autoDownloadDetected || r.jsObfuscationDetected) ...[
            const SizedBox(height: 14),
            _buildBehaviorFlags(r),
          ],
          if (r.networkRequests.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildNetworkRequests(r),
          ],
        ],
        const SizedBox(height: 14),
        _buildMetaRow(r),
      ],
    );
  }

  Widget _buildVerdictBanner(SandboxResult r) {
    final (emoji, label) = switch (r.risk) {
      RiskLevel.malicious => ('☠️', 'MALICIOUS'),
      RiskLevel.suspicious => ('⚠️', 'SUSPICIOUS'),
      RiskLevel.safe => ('✅', 'CLEAN'),
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _riskBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _riskColor.withOpacity(0.25)),
        boxShadow: AppColors.cardShadow,
      ),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 36)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.plusJakartaSans(
                    color: _riskColor,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  r.verdict,
                  style: GoogleFonts.plusJakartaSans(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${r.riskScore}',
                style: GoogleFonts.plusJakartaSans(
                  color: _riskColor,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'RISK SCORE',
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.textMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRiskMeter(SandboxResult r) {
    return _card(
      title: 'Risk Meter',
      icon: Icons.speed_rounded,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: r.riskScore / 100,
              minHeight: 10,
              backgroundColor: AppColors.surfaceMuted,
              valueColor: AlwaysStoppedAnimation<Color>(_riskColor),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0 Safe', style: GoogleFonts.plusJakartaSans(
                color: AppColors.safe, fontSize: 10, fontWeight: FontWeight.w600)),
              Text('50 Suspicious', style: GoogleFonts.plusJakartaSans(
                color: AppColors.suspicious, fontSize: 10, fontWeight: FontWeight.w600)),
              Text('100 Malicious', style: GoogleFonts.plusJakartaSans(
                color: AppColors.dangerous, fontSize: 10, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScreenshot(String b64) {
    try {
      final bytes = base64Decode(b64);
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppColors.cardShadow,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.screenshot_monitor_rounded,
                        color: AppColors.textMuted, size: 15),
                    const SizedBox(width: 6),
                    Text('Sandbox Screenshot',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppColors.textSecondary, fontSize: 12,
                        fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              Divider(color: AppColors.border, height: 1),
              Image.memory(bytes, fit: BoxFit.cover, width: double.infinity),
            ],
          ),
        ),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }

  Widget _buildReasonsCard(SandboxResult r) {
    return _card(
      title: 'Detection Signals (${r.reasons.length})',
      icon: Icons.radar_rounded,
      child: Column(
        children: r.reasons.asMap().entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 20, height: 20,
                  decoration: BoxDecoration(
                    color: _riskColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(Icons.warning_amber_rounded,
                    color: _riskColor, size: 12),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(entry.value,
                    style: GoogleFonts.plusJakartaSans(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    )),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildRedirectChain(SandboxResult r) {
    return _card(
      title: 'Redirect Chain (${r.redirectChain.length - 1} hops)',
      icon: Icons.route_rounded,
      child: Column(
        children: List.generate(r.redirectChain.length, (i) {
          final isLast = i == r.redirectChain.length - 1;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 24, height: 24,
                    decoration: BoxDecoration(
                      color: isLast
                          ? _riskColor.withOpacity(0.12)
                          : AppColors.surfaceMuted,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isLast ? _riskColor : AppColors.border),
                    ),
                    child: Center(
                      child: Text('${i + 1}',
                        style: GoogleFonts.plusJakartaSans(
                          color: isLast ? _riskColor : AppColors.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        )),
                    ),
                  ),
                  if (!isLast)
                    Container(width: 1, height: 18, color: AppColors.border),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 14),
                  child: Text(
                    r.redirectChain[i],
                    style: GoogleFonts.plusJakartaSans(
                      color: isLast ? AppColors.textPrimary : AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: isLast ? FontWeight.w600 : FontWeight.w400,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildBehaviorFlags(SandboxResult r) {
    final flags = <(IconData, String, bool)>[
      (Icons.lock_rounded, 'Password field detected', r.hasPasswordField),
      (Icons.login_rounded, 'Login form found', r.hasLoginForm),
      (Icons.download_rounded, 'Auto-download triggered', r.autoDownloadDetected),
      (Icons.code_rounded, 'Obfuscated JavaScript', r.jsObfuscationDetected),
    ];
    final active = flags.where((f) => f.$3).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return _card(
      title: 'Behavior Flags',
      icon: Icons.flag_rounded,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: active.map((f) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.dangerousBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.dangerous.withOpacity(0.25)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(f.$1, color: AppColors.dangerous, size: 12),
              const SizedBox(width: 5),
              Text(f.$2,
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.dangerousText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                )),
            ],
          ),
        )).toList(),
      ),
    );
  }

  Widget _buildNetworkRequests(SandboxResult r) {
    return _card(
      title: 'Network Requests (${r.networkRequests.length})',
      icon: Icons.wifi_rounded,
      child: Column(
        children: r.networkRequests.take(8).map((url) =>
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text(url,
              style: GoogleFonts.plusJakartaSans(
                color: AppColors.textMuted,
                fontSize: 11,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ).toList(),
      ),
    );
  }

  Widget _buildApkDetails(SandboxResult r) {
    return Column(
      children: [
        if (r.highRiskPermissions.isNotEmpty)
          _card(
            title: 'High-Risk Permissions (${r.highRiskPermissions.length})',
            icon: Icons.dangerous_rounded,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: r.highRiskPermissions
                  .map((p) => _pill(p, AppColors.dangerous, AppColors.dangerousBg))
                  .toList(),
            ),
          ),
        if (r.hardcodedIps.isNotEmpty) ...[
          const SizedBox(height: 14),
          _card(
            title: 'Hardcoded IPs (C2 Suspects)',
            icon: Icons.router_rounded,
            child: Column(
              children: r.hardcodedIps.map((ip) =>
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 6, height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.suspicious,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(ip,
                        style: GoogleFonts.plusJakartaSans(
                          color: AppColors.suspiciousText,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        )),
                    ],
                  ),
                ),
              ).toList(),
            ),
          ),
        ],
        if (r.suspiciousMethods.isNotEmpty) ...[
          const SizedBox(height: 14),
          _card(
            title: 'Suspicious API Calls',
            icon: Icons.bug_report_rounded,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: r.suspiciousMethods
                  .map((m) => _pill(m, AppColors.suspicious, AppColors.suspiciousBg))
                  .toList(),
            ),
          ),
        ],
        if (r.packageName.isNotEmpty) ...[
          const SizedBox(height: 14),
          _card(
            title: 'Package Info',
            icon: Icons.info_outline_rounded,
            child: Column(
              children: [
                _infoRow('Package', r.packageName),
                _infoRow('SHA-256', r.apkHash.length > 16
                    ? '${r.apkHash.substring(0, 16)}…' : r.apkHash),
                _infoRow('Permissions', '${r.permissions.length} total'),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMetaRow(SandboxResult r) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _metaStat('Scan ID', r.scanId.length > 12
              ? r.scanId.substring(0, 12) : r.scanId),
          Container(width: 1, height: 28, color: AppColors.border),
          _metaStat('Type', r.inputType),
          Container(width: 1, height: 28, color: AppColors.border),
          _metaStat('Duration', '${(r.scanDurationMs / 1000).toStringAsFixed(1)}s'),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────

  Widget _card({required String title, required IconData icon, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _pill(String label, Color color, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withOpacity(0.2)),
    ),
    child: Text(label,
      style: GoogleFonts.plusJakartaSans(
        color: color == AppColors.suspicious ? AppColors.suspiciousText : AppColors.dangerousText,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      )),
  );

  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textMuted, fontSize: 12)),
        ),
        Expanded(
          child: Text(value,
            style: GoogleFonts.plusJakartaSans(
              color: AppColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );

  Widget _metaStat(String label, String value) => Column(
    children: [
      Text(value,
        style: GoogleFonts.plusJakartaSans(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        )),
      const SizedBox(height: 2),
      Text(label,
        style: GoogleFonts.plusJakartaSans(
          color: AppColors.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w500,
        )),
    ],
  );
}

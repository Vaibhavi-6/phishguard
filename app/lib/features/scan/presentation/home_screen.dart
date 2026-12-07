import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/models/scan_result.dart';
import '../../../core/theme/app_colors.dart';
import '../../guard/presentation/transaction_guard_screen.dart';
import '../../metrics/presentation/metrics_screen.dart';
import '../../qr/presentation/qr_scanner_screen.dart';
import '../../sandbox/sandbox_screen.dart';
import '../../sms/presentation/sms_scanner_screen.dart';
import '../../voice/presentation/voice_scanner_screen.dart';
import '../providers/scan_provider.dart';
import 'result_screen.dart';
import 'widgets/clean_scanner_card.dart';
import 'widgets/floating_dock.dart';
import 'widgets/metric_stat_cards.dart';
import 'widgets/real_scan_history_list.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _inputController = TextEditingController();
  int _activeDockTab = 0; // 0: Home, 1: Scan, 2: Statistics, 3: History
  int _activeScannerMode = 0; // 0: Link, 1: SMS, 2: Voice, 3: Payment, 4: QR
  String _selectedLang = "en";

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      _inputController.text = data.text!;
      setState(() {});
    }
  }

  void _clearInput() {
    _inputController.clear();
    setState(() {});
  }

  Future<void> _triggerScan([String? explicitInput]) async {
    final input = explicitInput ?? _inputController.text;
    if (input.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a link, message, or IOC to analyze.")),
      );
      return;
    }

    final result = await ref
        .read(scanProvider.notifier)
        .scan(input, lang: _selectedLang);

    if (result != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ResultScreen(result: result)),
      );
    }
  }

  void _onScannerModeChanged(int mode) {
    setState(() => _activeScannerMode = mode);
    switch (mode) {
      case 0:
        // Link Mode
        break;
      case 1:
        // SMS Mode
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SmsScannerScreen()),
        );
        break;
      case 2:
        // Voice Mode
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const VoiceScannerScreen()),
        );
        break;
      case 3:
        // Transaction / Payment Mode
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const TransactionGuardScreen()),
        );
        break;
      case 4:
        // QR Code Mode
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const QrScannerScreen()),
        );
        break;
    }
  }

  void _showSettingsDialog() {
    final controller = TextEditingController(text: ApiConstants.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Backend Server URL", style: TextStyle(fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Choose connection mode:",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF141414)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ActionChip(
                  label: const Text("USB (127.0.0.1)", style: TextStyle(fontSize: 11)),
                  onPressed: () => controller.text = "http://127.0.0.1:8000",
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text("Wi-Fi Direct", style: TextStyle(fontSize: 11)),
                  onPressed: () => controller.text = "http://192.168.110.178:8000",
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(labelText: "API Base URL"),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(apiClientProvider).updateBaseUrl(controller.text.trim());
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Updated base URL to ${controller.text.trim()}")),
              );
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scanState = ref.watch(scanProvider);
    final history = scanState.history;

    final int totalScans = history.length;
    final int threatsBlocked = history
        .where((s) => s.verdict == Verdict.dangerous || s.verdict == Verdict.suspicious)
        .length;
    final int safeScans = history.where((s) => s.verdict == Verdict.safe).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _activeDockTab,
              children: [
                // ----------------------------------------------------
                // TAB 0: HOME / DASHBOARD
                // ----------------------------------------------------
                _buildHomeTab(scanState, history, totalScans, threatsBlocked, safeScans),

                // ----------------------------------------------------
                // TAB 1: SCANNER
                // ----------------------------------------------------
                _buildScannerTab(scanState),

                // ----------------------------------------------------
                // TAB 2: STATISTICS (matching Screen 3 in reference)
                // ----------------------------------------------------
                _buildStatisticsTab(totalScans, threatsBlocked, safeScans),

                // ----------------------------------------------------
                // TAB 3: INCIDENTS / HISTORY
                // ----------------------------------------------------
                _buildHistoryTab(history),

                // ----------------------------------------------------
                // TAB 4: SANDBOX ANALYZER
                // ----------------------------------------------------
                const SandboxScreen(),
              ],
            ),
          ),

          // Floating Matte Black Capsule Dock (The signature navigation element)
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: FloatingDock(
                activeIndex: _activeDockTab,
                onTabSelected: (index) {
                  setState(() => _activeDockTab = index);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // Tab 0 View: Dashboard
  // ----------------------------------------------------
  Widget _buildHomeTab(
    dynamic scanState,
    List<ScanResult> history,
    int totalScans,
    int threatsBlocked,
    int safeScans,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 18, right: 18, top: 12, bottom: 100),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row: Brand + Status Pill + Actions
          _buildTopBar(),
          const SizedBox(height: 16),

          // Section Title: "Tasks" / "Threat Defense"
          const Text(
            "Threat Defense",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF141414),
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 14),

          // Scanner Console (Clean, clear buttons, zero demo buttons)
          CleanScannerCard(
            inputController: _inputController,
            activeScannerMode: _activeScannerMode,
            onScannerModeChanged: _onScannerModeChanged,
            onPaste: _pasteClipboard,
            onClear: _clearInput,
            onScan: () => _triggerScan(),
            isLoading: scanState.isLoading,
            errorMessage: scanState.errorMessage,
          ),
          const SizedBox(height: 14),

          // Real Metric Stat Cards
          MetricStatCards(
            totalScans: totalScans,
            threatsBlocked: threatsBlocked,
            safeScans: safeScans,
            onTotalTap: () => setState(() => _activeDockTab = 3),
            onThreatsTap: () => setState(() => _activeDockTab = 3),
          ),
          const SizedBox(height: 16),

          // Real Live History Cards Header
          const Text(
            "Recent Inspections",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF141414),
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),

          // Real Live History Cards
          RealScanHistoryList(history: history),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // Tab 1 View: Focused Scanner
  // ----------------------------------------------------
  Widget _buildScannerTab(dynamic scanState) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 18, right: 18, top: 12, bottom: 100),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(),
          const SizedBox(height: 16),
          const Text(
            "Security Scanner",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF141414),
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Inspect links, SMS alerts, UPI payments, and QR codes in real time.",
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF757575),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),

          // Clean Scanner Console
          CleanScannerCard(
            inputController: _inputController,
            activeScannerMode: _activeScannerMode,
            onScannerModeChanged: _onScannerModeChanged,
            onPaste: _pasteClipboard,
            onClear: _clearInput,
            onScan: () => _triggerScan(),
            isLoading: scanState.isLoading,
            errorMessage: scanState.errorMessage,
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // Tab 2 View: Statistics (matching Screen 3 in reference)
  // ----------------------------------------------------
  Widget _buildStatisticsTab(int totalScans, int threatsBlocked, int safeScans) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 18, right: 18, top: 12, bottom: 100),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                "Statistic",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF141414),
                  letterSpacing: -0.6,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MetricsScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.tune_rounded, size: 14, color: Color(0xFF141414)),
                      SizedBox(width: 4),
                      Text(
                        "Model Metrics",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF141414),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // All Statistics Cards
          MetricStatCards(
            totalScans: totalScans,
            threatsBlocked: threatsBlocked,
            safeScans: safeScans,
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // Tab 3 View: Incidents / History
  // ----------------------------------------------------
  Widget _buildHistoryTab(List<ScanResult> history) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 18, right: 18, top: 12, bottom: 100),
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(),
          const SizedBox(height: 16),
          const Text(
            "Incidents & Logs",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF141414),
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Historical log of examined links, messages, and fraud interventions.",
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF757575),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 14),

          // Real Live History Filter List
          RealScanHistoryList(history: history),
        ],
      ),
    );
  }

  // ----------------------------------------------------
  // Shared Clean Top App Bar
  // ----------------------------------------------------
  Widget _buildTopBar() {
    return Row(
      children: [
        // Brand Mark: Matte Black Rounded Squircle
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Center(
            child: Icon(Icons.shield_rounded, color: Colors.white, size: 18),
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          "PhishGuard",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF141414),
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(width: 8),

        // Live Shield Pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFEDF7EE),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFBBE5C2)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle, size: 10, color: Color(0xFF15803D)),
              SizedBox(width: 3),
              Text(
                "ACTIVE",
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),

        // Language Selector
        DropdownButton<String>(
          value: _selectedLang,
          underline: const SizedBox(),
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF141414)),
          items: const [
            DropdownMenuItem(
              value: "en",
              child: Text("EN", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            DropdownMenuItem(
              value: "hi",
              child: Text("HI", style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _selectedLang = val);
          },
        ),

        // Settings Button
        IconButton(
          icon: const Icon(Icons.settings_outlined, size: 20, color: Color(0xFF141414)),
          onPressed: _showSettingsDialog,
          tooltip: "Backend Host",
        ),
      ],
    );
  }
}

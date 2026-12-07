import 'dart:math';
import 'package:flutter/material.dart';

class ThreatActivityGlobe extends StatefulWidget {
  final VoidCallback? onExpand;

  const ThreatActivityGlobe({super.key, this.onExpand});

  @override
  State<ThreatActivityGlobe> createState() => _ThreatActivityGlobeState();
}

class _ThreatActivityGlobeState extends State<ThreatActivityGlobe>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  int _activeNodeIndex = 0;

  final List<Map<String, dynamic>> _nodes = [
    {
      "name": "EU-West-1",
      "threat": "Suspicious Traffic • EU-West-1",
      "ip": "185.220.101.44",
      "type": "Phish Host",
      "offset": const Offset(0.32, 0.42),
      "color": const Color(0xFF38BDF8),
    },
    {
      "name": "IN-South-1",
      "threat": "KYC Smishing Spike • IN-South-1",
      "ip": "103.21.244.0",
      "type": "Smish Cluster",
      "offset": const Offset(0.68, 0.58),
      "color": const Color(0xFF2DD4BF),
    },
    {
      "name": "US-East-2",
      "threat": "Typosquat PayPa1 • US-East-2",
      "ip": "23.227.38.65",
      "type": "Typosquat",
      "offset": const Offset(0.22, 0.55),
      "color": const Color(0xFFF43F5E),
    },
    {
      "name": "AP-East-1",
      "threat": "QR Quishing Redirect • AP-East-1",
      "ip": "45.154.255.12",
      "type": "Quish Gateway",
      "offset": const Offset(0.82, 0.48),
      "color": const Color(0xFFA855F7),
    },
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    // Auto cycle active node every 3.5 seconds
    _animController.addListener(() {
      final step = ((_animController.value * _nodes.length) % _nodes.length).floor();
      if (step != _activeNodeIndex) {
        setState(() => _activeNodeIndex = step);
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = _nodes[_activeNodeIndex];

    return Container(
      height: 195,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F172A), Color(0xFF090D16)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E293B)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x25000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Globe and Node Canvas
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _animController,
              builder: (context, child) {
                return CustomPaint(
                  painter: _GlobeNetworkPainter(
                    animationProgress: _animController.value,
                    nodes: _nodes,
                    activeNodeIndex: _activeNodeIndex,
                  ),
                );
              },
            ),
          ),

          // Header Row
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.language_rounded,
                    color: Color(0xFF38BDF8),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  "Threat Activity",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06B6D4).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF06B6D4).withOpacity(0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF10B981),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        "LIVE",
                        style: TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Floating Active Threat Pill at Bottom Left (matching template)
          Positioned(
            bottom: 14,
            left: 14,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Container(
                key: ValueKey(_activeNodeIndex),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF091122).withOpacity(0.9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF22D3EE).withOpacity(0.6),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF06B6D4).withOpacity(0.2),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: active["color"] as Color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: active["color"] as Color,
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      active["threat"] as String,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Zoom & Control Controls at Bottom Right (matching template)
          Positioned(
            bottom: 12,
            right: 14,
            child: Row(
              children: [
                _MiniDarkBtn(
                  icon: Icons.add,
                  onTap: () {
                    setState(() {
                      _activeNodeIndex = (_activeNodeIndex + 1) % _nodes.length;
                    });
                  },
                ),
                const SizedBox(width: 6),
                _MiniDarkBtn(
                  icon: Icons.remove,
                  onTap: () {
                    setState(() {
                      _activeNodeIndex =
                          (_activeNodeIndex - 1 + _nodes.length) % _nodes.length;
                    });
                  },
                ),
                const SizedBox(width: 6),
                _MiniDarkBtn(
                  icon: Icons.fullscreen_rounded,
                  onTap: widget.onExpand,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniDarkBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _MiniDarkBtn({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.12)),
        ),
        child: Icon(icon, color: Colors.white70, size: 14),
      ),
    );
  }
}

class _GlobeNetworkPainter extends CustomPainter {
  final double animationProgress;
  final List<Map<String, dynamic>> nodes;
  final int activeNodeIndex;

  _GlobeNetworkPainter({
    required this.animationProgress,
    required this.nodes,
    required this.activeNodeIndex,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.45, size.height * 0.65);
    final radius = size.width * 0.52;

    // Outer subtle ambient glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF06B6D4).withOpacity(0.18),
          const Color(0xFF0F172A).withOpacity(0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.2));
    canvas.drawCircle(center, radius * 1.2, glowPaint);

    // Latitude arcs
    final arcPaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (double i = -0.6; i <= 0.6; i += 0.25) {
      final yOffset = center.dy + (i * radius * 0.7);
      final rWidth = sqrt(max(0.1, 1 - pow(i, 2))) * radius;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, yOffset),
          width: rWidth * 2,
          height: radius * 0.4,
        ),
        arcPaint,
      );
    }

    // Longitude arcs
    for (double angle = 0; angle < pi; angle += pi / 4) {
      final rotAngle = angle + (animationProgress * 2 * pi * 0.05);
      final width = cos(rotAngle).abs() * radius * 1.8;
      canvas.drawOval(
        Rect.fromCenter(center: center, width: max(8, width), height: radius * 1.8),
        arcPaint,
      );
    }

    // Grid dots simulating geography
    final dotPaint = Paint()..color = const Color(0xFF22D3EE).withOpacity(0.25);
    final rng = Random(42);
    for (int i = 0; i < 70; i++) {
      final dx = center.dx + (rng.nextDouble() - 0.5) * radius * 1.7;
      final dy = center.dy + (rng.nextDouble() - 0.5) * radius * 1.2;
      final dist = sqrt(pow(dx - center.dx, 2) + pow(dy - center.dy, 2));
      if (dist < radius * 0.85) {
        canvas.drawCircle(Offset(dx, dy), 1.2, dotPaint);
      }
    }

    // Node Positions
    final List<Offset> points = nodes.map((n) {
      final rel = n["offset"] as Offset;
      return Offset(size.width * rel.dx, size.height * rel.dy);
    }).toList();

    // Connection Arcs between nodes
    final linePaint = Paint()
      ..color = const Color(0xFF38BDF8).withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int i = 0; i < points.length; i++) {
      final nextIdx = (i + 1) % points.length;
      final p1 = points[i];
      final p2 = points[nextIdx];

      final path = Path();
      path.moveTo(p1.dx, p1.dy);
      final midX = (p1.dx + p2.dx) / 2;
      final midY = min(p1.dy, p2.dy) - 25;
      path.quadraticBezierTo(midX, midY, p2.dx, p2.dy);
      canvas.drawPath(path, linePaint);

      // Moving energy pulse along arc
      final pulseT = (animationProgress * 3 + (i * 0.25)) % 1.0;
      final px = pow(1 - pulseT, 2) * p1.dx +
          2 * (1 - pulseT) * pulseT * midX +
          pow(pulseT, 2) * p2.dx;
      final py = pow(1 - pulseT, 2) * p1.dy +
          2 * (1 - pulseT) * pulseT * midY +
          pow(pulseT, 2) * p2.dy;

      final pulsePaint = Paint()
        ..color = const Color(0xFF67E8F9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3);
      canvas.drawCircle(Offset(px, py), 2.5, pulsePaint);
    }

    // Draw Nodes
    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      final isActive = i == activeNodeIndex;
      final nodeColor = nodes[i]["color"] as Color;

      if (isActive) {
        // Pulsing radar ripple
        final rippleRadius = 8 + (animationProgress * 4 % 1.0) * 16;
        final ripplePaint = Paint()
          ..color = nodeColor.withOpacity(max(0, 0.6 - (rippleRadius / 24)))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        canvas.drawCircle(pt, rippleRadius, ripplePaint);
      }

      // Outer squircle/circle
      final nodeBgPaint = Paint()..color = const Color(0xFF0F172A);
      canvas.drawCircle(pt, isActive ? 9 : 6, nodeBgPaint);

      final nodeBorderPaint = Paint()
        ..color = nodeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 2.5 : 1.5;
      canvas.drawCircle(pt, isActive ? 9 : 6, nodeBorderPaint);

      // Inner dot
      final innerPaint = Paint()..color = nodeColor;
      canvas.drawCircle(pt, isActive ? 4 : 2.5, innerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GlobeNetworkPainter oldDelegate) {
    return true;
  }
}

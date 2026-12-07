import 'dart:math';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class NetworkTrafficCard extends StatelessWidget {
  const NetworkTrafficCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: Colors.white,
                  size: 13,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                "Network Traffic",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "08-12 June",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.keyboard_arrow_down, size: 14, color: AppColors.textSecondary),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Metric and Trend Row
          Row(
            children: [
              const Text(
                "40.3M",
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_upward_rounded, size: 10, color: Color(0xFF16A34A)),
                    SizedBox(width: 2),
                    Text(
                      "6.21%",
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF16A34A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Text(
                "Traffic increase",
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              // Legend
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF0284C7),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text("AWS", style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                  const SizedBox(width: 8),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF2DD4BF),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Text("Azure", style: TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Chart with floating tooltip
          SizedBox(
            height: 110,
            width: double.infinity,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TrafficChartPainter(),
                  ),
                ),
                // Floating dark tooltip capsule (matching template)
                Positioned(
                  right: 48,
                  top: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Row(
                          children: [
                            Text(
                              "Sep, 2026",
                              style: TextStyle(fontSize: 9, color: Colors.white70, fontWeight: FontWeight.w600),
                            ),
                            SizedBox(width: 4),
                            Icon(Icons.north_east_rounded, size: 9, color: Colors.white70),
                          ],
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          "40.3M",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Container(width: 5, height: 5, decoration: const BoxDecoration(color: Color(0xFF38BDF8), shape: BoxShape.circle)),
                            const SizedBox(width: 4),
                            const Text("23.2M", style: TextStyle(fontSize: 9, color: Colors.white70)),
                          ],
                        ),
                        Row(
                          children: [
                            Container(width: 5, height: 5, decoration: const BoxDecoration(color: Color(0xFF2DD4BF), shape: BoxShape.circle)),
                            const SizedBox(width: 4),
                            const Text("9.1M", style: TextStyle(fontSize: 9, color: Colors.white70)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // X-Axis Months
          const Padding(
            padding: EdgeInsets.only(left: 24, right: 8, top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text("May", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
                Text("June", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
                Text("July", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
                Text("Aug", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
                Text("Sep", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
                Text("Oct", style: TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrafficChartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 24.0;
    final chartWidth = size.width - leftPad;
    final chartHeight = size.height - 10;

    // Y-Axis labels (25k, 20k, 15k, 10k, 5k)
    final textStyle = const TextStyle(fontSize: 8.5, color: AppColors.textMuted);
    final yLabels = ["25k", "20k", "15k", "10k", "5k"];
    for (int i = 0; i < yLabels.length; i++) {
      final y = (i / (yLabels.length - 1)) * chartHeight;
      final textSpan = TextSpan(text: yLabels[i], style: textStyle);
      final textPainter = TextPainter(text: textSpan, textDirection: TextDirection.ltr)..layout();
      textPainter.paint(canvas, Offset(0, y - 5));

      // Dotted horizontal grid line
      final gridPaint = Paint()
        ..color = const Color(0xFFF1F5F9)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
    }

    // Highlight area under September
    final highlightRect = Rect.fromLTWH(
      leftPad + (chartWidth * 0.65),
      0,
      chartWidth * 0.16,
      chartHeight,
    );
    final highlightPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          const Color(0xFF38BDF8).withOpacity(0.18),
          const Color(0xFF38BDF8).withOpacity(0.02),
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(highlightRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(highlightRect, const Radius.circular(6)),
      highlightPaint,
    );

    // Line 1: AWS Traffic (Top blue wave)
    final line1 = [0.45, 0.5, 0.48, 0.62, 0.58, 0.78, 0.65, 0.85, 0.82];
    _drawLine(
      canvas,
      line1,
      leftPad,
      chartWidth,
      chartHeight,
      const Color(0xFF0284C7),
      true,
    );

    // Line 2: Azure Traffic (Lower teal wave)
    final line2 = [0.22, 0.28, 0.24, 0.35, 0.31, 0.42, 0.38, 0.44, 0.41];
    _drawLine(
      canvas,
      line2,
      leftPad,
      chartWidth,
      chartHeight,
      const Color(0xFF2DD4BF),
      false,
    );
  }

  void _drawLine(
    Canvas canvas,
    List<double> values,
    double leftPad,
    double chartWidth,
    double chartHeight,
    Color color,
    bool showDot,
  ) {
    final stepX = chartWidth / (values.length - 1);
    final path = Path();

    for (int i = 0; i < values.length; i++) {
      final x = leftPad + (i * stepX);
      final y = chartHeight - (values[i] * chartHeight);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final prevX = leftPad + ((i - 1) * stepX);
        final prevY = chartHeight - (values[i - 1] * chartHeight);
        final cx = (prevX + x) / 2;
        path.cubicTo(cx, prevY, cx, y, x, y);
      }
    }

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    if (showDot) {
      // Highlight dot at index 6 (September)
      final dotX = leftPad + (6 * stepX);
      final dotY = chartHeight - (values[6] * chartHeight);

      final outerDot = Paint()..color = color.withOpacity(0.3);
      canvas.drawCircle(Offset(dotX, dotY), 7, outerDot);

      final innerDot = Paint()..color = color;
      canvas.drawCircle(Offset(dotX, dotY), 3.5, innerDot);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

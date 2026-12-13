import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_helper.dart';

class ChartPointItem {
  final String label;
  final double value;
  final String detailText;
  final Color? pointColor;

  const ChartPointItem({
    required this.label,
    required this.value,
    required this.detailText,
    this.pointColor,
  });
}

class MemoryLineChart extends StatefulWidget {
  final List<ChartPointItem> points;
  final double maxY;
  final String valueSuffix;
  final Color lineColor;

  const MemoryLineChart({
    super.key,
    required this.points,
    required this.maxY,
    this.valueSuffix = '',
    this.lineColor = AppColors.accentSage,
  });

  @override
  State<MemoryLineChart> createState() => _MemoryLineChartState();
}

class _MemoryLineChartState extends State<MemoryLineChart> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _selectedIndex =
        widget.points.isNotEmpty ? widget.points.length - 1 : 0;
  }

  @override
  void didUpdateWidget(covariant MemoryLineChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points.length != widget.points.length) {
      _selectedIndex =
          widget.points.isNotEmpty ? widget.points.length - 1 : 0;
    }
  }

  void _handleTapDown(TapDownDetails details, double width) {
    if (widget.points.isEmpty) return;
    const leftPad = 32.0;
    const rightPad = 16.0;
    final usableWidth = (width - leftPad - rightPad).clamp(1.0, 2000.0);
    final dx = (details.localPosition.dx - leftPad).clamp(0.0, usableWidth);

    final idx = widget.points.length == 1
        ? 0
        : ((dx / usableWidth) * (widget.points.length - 1))
            .round()
            .clamp(0, widget.points.length - 1);

    if (idx != _selectedIndex) {
      HapticHelper.lightTap();
      setState(() => _selectedIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(
          child: Text('Belum ada data titik grafik.'),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final safeIdx = _selectedIndex.clamp(0, widget.points.length - 1);
    final activePoint = widget.points[safeIdx];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: (activePoint.pointColor ?? widget.lineColor)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  activePoint.detailText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${activePoint.value.round()}${widget.valueSuffix}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: activePoint.pointColor ?? widget.lineColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _handleTapDown(d, constraints.maxWidth),
              child: SizedBox(
                height: 175,
                width: double.infinity,
                child: CustomPaint(
                  painter: _PointLineChartPainter(
                    points: widget.points,
                    maxY: widget.maxY <= 0 ? 10 : widget.maxY,
                    selectedIndex: safeIdx,
                    lineColor: widget.lineColor,
                    isDark: isDark,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _PointLineChartPainter extends CustomPainter {
  final List<ChartPointItem> points;
  final double maxY;
  final int selectedIndex;
  final Color lineColor;
  final bool isDark;

  _PointLineChartPainter({
    required this.points,
    required this.maxY,
    required this.selectedIndex,
    required this.lineColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 32.0;
    const rightPad = 16.0;
    const topPad = 14.0;
    const bottomPad = 26.0;

    final chartWidth = size.width - leftPad - rightPad;
    final chartHeight = size.height - topPad - bottomPad;

    final gridPaint = Paint()
      ..color = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    final textColor = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;

    // Horizontal reference grid lines (0%, 50%, 100%)
    for (int step = 0; step <= 2; step++) {
      final ratio = step / 2.0;
      final y = topPad + chartHeight * (1.0 - ratio);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartWidth, y),
        gridPaint,
      );

      final yLabel = (maxY * ratio).round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: yLabel,
          style: TextStyle(fontSize: 10, color: textColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    final offsets = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = points.length == 1
          ? leftPad + chartWidth / 2
          : leftPad + (i / (points.length - 1)) * chartWidth;
      final normY = (points[i].value / maxY).clamp(0.0, 1.0);
      final y = topPad + chartHeight * (1.0 - normY);
      offsets.add(Offset(x, y));
    }

    if (offsets.length >= 2) {
      final areaPath = Path()..moveTo(offsets.first.dx, topPad + chartHeight);
      for (final pt in offsets) {
        areaPath.lineTo(pt.dx, pt.dy);
      }
      areaPath
        ..lineTo(offsets.last.dx, topPad + chartHeight)
        ..close();

      final areaPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.25),
            lineColor.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartWidth, chartHeight));
      canvas.drawPath(areaPath, areaPaint);

      final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (int i = 1; i < offsets.length; i++) {
        linePath.lineTo(offsets[i].dx, offsets[i].dy);
      }

      final strokePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 2.6
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(linePath, strokePaint);
    }

    // Draw points & X-axis labels
    final labelStep = (points.length / 6).ceil().clamp(1, 10);
    for (int i = 0; i < offsets.length; i++) {
      final pt = offsets[i];
      final item = points[i];
      final ptColor = item.pointColor ?? lineColor;
      final isSelected = i == selectedIndex;

      if (isSelected) {
        final haloPaint = Paint()..color = ptColor.withValues(alpha: 0.24);
        canvas.drawCircle(pt, 9.5, haloPaint);
      }

      final borderPaint = Paint()
        ..color = isDark ? AppColors.darkSurface : Colors.white;
      canvas.drawCircle(pt, isSelected ? 5.8 : 4.4, borderPaint);

      final dotPaint = Paint()..color = ptColor;
      canvas.drawCircle(pt, isSelected ? 4.2 : 3.0, dotPaint);

      if (i % labelStep == 0 || i == offsets.length - 1 || isSelected) {
        final tp = TextPainter(
          text: TextSpan(
            text: item.label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? ptColor : textColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            (pt.dx - tp.width / 2).clamp(0.0, size.width - tp.width),
            topPad + chartHeight + 7,
          ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PointLineChartPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.points != points ||
        oldDelegate.isDark != isDark;
  }
}

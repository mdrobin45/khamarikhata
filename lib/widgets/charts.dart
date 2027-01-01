import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../core/bn.dart';

/// Grouped bars: income vs expense per month (design: Reports.html).
/// Values are drawn in thousands of taka. The [highlight] index is drawn in
/// the strong colours, the rest lighter.
class IncomeExpenseBars extends StatelessWidget {
  const IncomeExpenseBars({
    super.key,
    required this.labels,
    required this.income,
    required this.expense,
    this.highlight,
    this.height = 190,
  });
  final List<String> labels;
  final List<double> income;
  final List<double> expense;
  final int? highlight;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarsPainter(labels: labels, income: income, expense: expense, highlight: highlight),
      ),
    );
  }
}

/// Rounds a maximum up to a tidy axis top (1, 2, 2.5, 5 × 10ⁿ).
double niceTop(double max) {
  if (max <= 0) return 1;
  final exp = math.pow(10, (math.log(max) / math.ln10).floor()).toDouble();
  for (final m in [1.0, 2.0, 2.5, 5.0, 10.0]) {
    if (m * exp >= max) return m * exp;
  }
  return 10 * exp;
}

/// Step between bar-chart grid lines: the smallest 1, 2 or 5 × 10ⁿ that
/// covers [max] in at most 5 steps, so every axis label is a round number
/// (quarters of 10 would give 2.5 and 7.5).
double niceStep(double max) {
  if (max <= 0) return 0.25;
  final raw = max / 5;
  final exp = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final m in [1.0, 2.0, 5.0, 10.0]) {
    if (m * exp >= raw - 1e-9) return m * exp;
  }
  return 10 * exp;
}

/// Number of grid steps [niceStep] needs to reach [max] (1–5).
int niceSteps(double max, double step) =>
    max <= 0 ? 4 : math.max(1, (max / step - 1e-9).ceil());

TextPainter _text(String s, TextStyle style) =>
    TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr)..layout();

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.labels, required this.income, required this.expense, this.highlight});
  final List<String> labels;
  final List<double> income;
  final List<double> expense;
  final int? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final axisStyle = AppFonts.muted(size: 10);
    final labelStyle = AppFonts.body(size: 11, color: AppColors.textSub);
    const leftPad = 34.0, bottomPad = 22.0, topPad = 6.0;
    final chartH = size.height - bottomPad - topPad;
    final chartW = size.width - leftPad;
    final maxV = [...income, ...expense, 0.0].reduce(math.max);
    final step = niceStep(maxV / 1000);
    final steps = niceSteps(maxV / 1000, step);
    final top = step * steps * 1000;

    final grid = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    for (var i = 0; i <= steps; i++) {
      final y = topPad + chartH - chartH * i / steps;
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), grid);
      final tp = _text(bnNum(step * i, decimals: step >= 1 ? 0 : (step >= 0.1 && step != 0.25 ? 1 : 2)), axisStyle);
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    final n = labels.length;
    if (n == 0) return;
    final slot = chartW / n;
    final barW = math.min(18.0, slot * 0.32);
    for (var i = 0; i < n; i++) {
      final strong = highlight == null || highlight == i;
      final x = leftPad + slot * i + slot / 2;
      void bar(double v, double dx, Color c) {
        final h = top == 0 ? 0.0 : chartH * (v / top);
        final r = RRect.fromRectAndCorners(
          Rect.fromLTWH(x + dx, topPad + chartH - h, barW, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        canvas.drawRRect(r, Paint()..color = c);
      }

      bar(income[i], -barW - 1.5, strong ? AppColors.green : AppColors.greenBright.withValues(alpha: 0.75));
      bar(expense[i], 1.5, strong ? AppColors.red : AppColors.red.withValues(alpha: 0.5));
      final tp = _text(labels[i],
          strong && highlight != null ? labelStyle.copyWith(fontWeight: FontWeight.w800, color: AppColors.text) : labelStyle);
      tp.paint(canvas, Offset(x - tp.width / 2, size.height - bottomPad + 5));
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.income != income || old.expense != expense || old.highlight != highlight || old.labels != labels;
}

/// Profit per month as a line with value labels; losses in red.
class ProfitLine extends StatelessWidget {
  const ProfitLine({super.key, required this.labels, required this.values, this.height = 170});
  final List<String> labels;
  final List<double> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _LinePainter(labels: labels, values: values)),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({required this.labels, required this.values});
  final List<String> labels;
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final n = values.length;
    if (n == 0) return;
    // Room for month names at the bottom, and for value labels above gains
    // and below losses, so labels never sit on the month names.
    const monthRow = 20.0, valueRow = 18.0, leftPad = 22.0, rightPad = 20.0;
    final anyLoss = values.any((v) => v < 0);
    final anyGain = values.any((v) => v > 0);
    final topPad = anyGain ? valueRow + 6 : 10.0;
    final bottomPad = monthRow + (anyLoss ? valueRow + 6 : 8);
    final chartH = size.height - bottomPad - topPad;
    final chartW = size.width - leftPad - rightPad;
    final maxV = math.max(0.0, values.reduce(math.max));
    final minV = math.min(0.0, values.reduce(math.min));
    final span = (maxV - minV) == 0 ? 1.0 : (maxV - minV);
    double yOf(double v) => topPad + chartH * (1 - (v - minV) / span);
    double xOf(int i) => n == 1 ? leftPad + chartW / 2 : leftPad + chartW * i / (n - 1);

    // Zero line, dashed.
    final zeroY = yOf(0);
    final dash = Paint()
      ..color = AppColors.inputBorder
      ..strokeWidth = 1;
    for (var x = leftPad; x < size.width - rightPad; x += 8) {
      canvas.drawLine(Offset(x, zeroY), Offset(math.min(x + 4, size.width - rightPad), zeroY), dash);
    }
    final zero = _text('০', AppFonts.muted(size: 10));
    zero.paint(canvas, Offset(0, zeroY - zero.height / 2));

    final points = [for (var i = 0; i < n; i++) Offset(xOf(i), yOf(values[i]))];
    final fill = Path()..moveTo(points.first.dx, zeroY);
    for (final p in points) {
      fill.lineTo(p.dx, p.dy);
    }
    fill
      ..lineTo(points.last.dx, zeroY)
      ..close();
    // Green above the zero line, red below it.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, zeroY));
    canvas.drawPath(fill, Paint()..color = AppColors.greenLight.withValues(alpha: 0.7));
    canvas.restore();
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, zeroY, size.width, size.height));
    canvas.drawPath(fill, Paint()..color = AppColors.redSoft);
    canvas.restore();

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.green
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    final labelStyle = AppFonts.body(size: 11, color: AppColors.textSub);
    for (var i = 0; i < n; i++) {
      final loss = values[i] < 0;
      final last = i == n - 1;
      final c = loss ? AppColors.red : AppColors.green;
      canvas.drawCircle(points[i], last ? 6.5 : 5, Paint()..color = Colors.white);
      canvas.drawCircle(
          points[i],
          last ? 6.5 : 5,
          Paint()
            ..color = c
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5);
      final v = values[i] / 1000;
      if (v != 0) {
        final vt = _text('${loss ? '−' : ''}${bnNum(v.abs(), decimals: v.abs() < 10 ? 1 : 0)}',
            AppFonts.number(size: 12, color: c, weight: FontWeight.w800));
        final dx = (points[i].dx - vt.width / 2).clamp(0.0, math.max(0.0, size.width - vt.width)).toDouble();
        vt.paint(canvas, Offset(dx, loss ? points[i].dy + 9 : points[i].dy - vt.height - 7));
      }
      final lt = _text(labels[i], labelStyle);
      final lx = (points[i].dx - lt.width / 2).clamp(0.0, math.max(0.0, size.width - lt.width)).toDouble();
      lt.paint(canvas, Offset(lx, size.height - monthRow + 3));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.values != values || old.labels != labels;
}

/// Horizontal share bar for breakdown lists.
class ShareBar extends StatelessWidget {
  const ShareBar(this.fraction, {super.key, this.color = AppColors.red});
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : (fraction < 0 ? 0.0 : (fraction > 1 ? 1.0 : fraction));
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 9,
        child: Stack(children: [
          Container(color: AppColors.barTrack),
          FractionallySizedBox(widthFactor: f, child: Container(color: color.withValues(alpha: 0.85))),
        ]),
      ),
    );
  }
}

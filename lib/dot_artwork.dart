import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ArtworkMotif { feature, records, pulse, track }

class DotArtwork extends StatelessWidget {
  const DotArtwork({super.key, required this.motif, this.seed = 0});

  final ArtworkMotif motif;
  final int seed;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _DotPainter(motif, seed),
      child: const SizedBox.expand(),
    ),
  );
}

class _DotPainter extends CustomPainter {
  const _DotPainter(this.motif, this.seed);

  final ArtworkMotif motif;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final spacing = motif == ArtworkMotif.feature ? 4.3 : 3.5;
    final paint = Paint();
    for (var y = spacing / 2; y < size.height; y += spacing) {
      for (var x = spacing / 2; x < size.width; x += spacing) {
        final u = x / size.width * 2 - 1;
        final v = y / size.height * 2 - 1;
        final light = switch (motif) {
          ArtworkMotif.feature => _disc(u, v, 0.38),
          ArtworkMotif.records => _records(u, v),
          ArtworkMotif.pulse => _pulse(u, v),
          ArtworkMotif.track => _disc(u, v, (seed % 19 - 9) / 16),
        };
        final grain = 0.91 + 0.09 * math.sin(x * 2.7 + y * 1.3 + seed);
        final value = (light * grain).clamp(0.0, 1.0).toDouble();
        if (value < 0.07) continue;
        paint.color = Color.fromRGBO(244, 242, 238, 0.28 + 0.72 * value);
        canvas.drawCircle(Offset(x, y), spacing * (0.12 + 0.30 * value), paint);
      }
    }
  }

  double _disc(double u, double v, double angle) {
    final x = math.cos(angle) * u + math.sin(angle) * v;
    final y = -math.sin(angle) * u + math.cos(angle) * v;
    final bend = y - 0.13 * math.sin(x * 4);
    final radius = math.sqrt(_square(x / 0.89) + _square(bend / 0.61));
    if (radius > 1.1 || radius < 0.22) return 0;

    final edge = _curve(radius - 1.02, 0.035);
    final groove = 0.42 + 0.58 * _square(math.cos(radius * 39));
    final beam = _curve(bend + 0.40 * x + 0.13, 0.26);
    final reflection = _curve(bend + 0.36 * x - 0.46, 0.12);
    final rim = _curve(radius - 0.30, 0.050);
    return edge * 0.53 +
        rim * 0.29 +
        groove * (beam * 0.98 + reflection * 0.59);
  }

  double _records(double u, double v) {
    final left = math.sqrt(_square((u + 0.28) / 0.60) + _square(v / 0.87));
    final right = math.sqrt(_square((u - 0.26) / 0.59) + _square(v / 0.87));
    return _curve(left - 0.72, 0.15) * 0.75 +
        _curve(right - 0.72, 0.13) * 0.44 +
        _curve(right - 0.36, 0.13) * 0.35;
  }

  double _pulse(double u, double v) {
    final extent = _curve(u, 0.77);
    final amplitude = _curve(u, 0.62) * 0.65;
    final trace = math.sin(u * 8.3) * amplitude;
    return extent *
        (_curve(v - trace, 0.15) * 0.92 + _curve(v + trace, 0.22) * 0.25);
  }

  double _curve(double value, double width) =>
      math.exp(-_square(value / width));

  double _square(double value) => value * value;

  @override
  bool shouldRepaint(_DotPainter oldDelegate) =>
      oldDelegate.motif != motif || oldDelegate.seed != seed;
}

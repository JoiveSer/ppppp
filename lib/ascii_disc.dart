import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AsciiDisc extends StatefulWidget {
  const AsciiDisc({super.key});

  @override
  State<AsciiDisc> createState() => _AsciiDiscState();
}

class _AsciiDiscState extends State<AsciiDisc> {
  final _disc = rootBundle.loadString('assets/ascii-disc.txt');

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _disc,
      builder: (context, snapshot) {
        final artwork = snapshot.data;
        if (artwork == null) return const SizedBox.expand();
        return ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Text(
              artwork.trimRight(),
              textScaler: TextScaler.noScaling,
              style: const TextStyle(
                color: Color(0xFFE3E1DC),
                fontFamily: 'monospace',
                fontFamilyFallback: ['Menlo', 'Courier'],
                fontSize: 12,
                height: 0.84,
              ),
            ),
          ),
        );
      },
    );
  }
}

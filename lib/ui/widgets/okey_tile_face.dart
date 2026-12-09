import 'package:flutter/material.dart';

/// Shared physical-style Okey tile used by both robot practice and online tables.
class OkeyTileFace extends StatelessWidget {
  const OkeyTileFace({
    super.key,
    required this.number,
    required this.color,
    this.isFalseJoker = false,
    this.selected = false,
    this.width = 38,
    this.height = 58,
    this.onTap,
  });

  final int? number;
  final Color color;
  final bool isFalseJoker;
  final bool selected;
  final double width;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = (width * .16).clamp(4.0, 7.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        width: width,
        height: height,
        margin: EdgeInsets.only(bottom: selected ? 7 : 0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: [0, .18, .72, 1],
            colors: [Color(0xFFFFFFFF), Color(0xFFFFFEFA), Color(0xFFF0EBDD), Color(0xFFD8CFBD)],
          ),
          border: Border.all(
            color: selected ? const Color(0xFFFFD875) : const Color(0xFFB9AD98),
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .32), blurRadius: selected ? 9 : 4, offset: const Offset(0, 3)),
            if (selected) const BoxShadow(color: Color(0x88F2C96D), blurRadius: 11, spreadRadius: 1),
          ],
        ),
        child: Container(
          margin: EdgeInsets.all(width < 34 ? 1.5 : 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius - 1),
            border: Border.all(color: Colors.white.withValues(alpha: .8), width: .7),
          ),
          child: Stack(
            children: [
              Positioned(
                top: 2,
                left: 3,
                right: 3,
                child: Container(height: 1, decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Colors.white.withValues(alpha: .0), Colors.white.withValues(alpha: .95), Colors.white.withValues(alpha: .0)]),
                )),
              ),
              Center(
                child: isFalseJoker
                    ? Text('★', style: TextStyle(color: const Color(0xFF29252F), fontSize: height * .48, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.white, blurRadius: 2)]))
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          number?.toString() ?? '?',
                          style: TextStyle(
                            color: color,
                            fontSize: height * .48,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1.2,
                            shadows: const [Shadow(color: Color(0x33000000), offset: Offset(0, 1), blurRadius: 1)],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

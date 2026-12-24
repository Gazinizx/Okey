import 'dart:ui' as ui;
import 'dart:math';
import 'package:flutter/material.dart';

const gold = Color(0xffffd68a);
const ink = Color(0xff101b25);
const themes = [
  [Color(0xff16846b), Color(0xff08463e), Color(0xff031e23)],
  [Color(0xff326fa5), Color(0xff183959), Color(0xff091629)],
  [Color(0xffa34055), Color(0xff5b233c), Color(0xff220f23)]
];
const themeNames = ['Zümrüt', 'Safir', 'Yakut'];

class SurfaceArt extends CustomPainter {
  final int style;
  final bool lobby;
  const SurfaceArt(this.style, this.lobby);
  @override
  bool shouldRepaint(SurfaceArt old) =>
      style != old.style || lobby != old.lobby;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final colors = themes[style];
    final rect = Offset.zero & size;
    final paint = Paint();
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
              center: Alignment(lobby ? -.5 : 0, -.35),
              radius: 1.18,
              colors: colors,
              stops: const [0, .67, 1]).createShader(rect));
    final random = Random(57);
    if (lobby) {
      final sun = Offset(w * .26, h * .36);
      canvas.drawCircle(
          sun,
          h * .31,
          Paint()
            ..shader = const RadialGradient(
                    colors: [Color(0x62ffcf84), Color(0x00ffcc78)])
                .createShader(Rect.fromCircle(center: sun, radius: h * .31)));
      canvas.drawCircle(sun, h * .134, paint..color = const Color(0xfff8d7a0));
      for (int i = 0; i < 90; i++) {
        canvas.drawCircle(
            Offset(random.nextDouble() * w, random.nextDouble() * h * .42),
            random.nextDouble() * 1.1,
            paint..color = Colors.white38);
      }
      for (int layer = 0; layer < 4; layer++) {
        final ridge = Path()..moveTo(0, h);
        for (int x = 0; x <= 180; x++) {
          final z = x / 180;
          final y = h *
              (.39 +
                  layer * .124 +
                  .095 * sin(z * 16 - 2.45 + layer * .7) +
                  .038 * sin(z * 34 + layer) +
                  .025 * random.nextDouble());
          ridge.lineTo(w * z, y);
          if (layer >= 2) {
            final a = h * (.025 + random.nextDouble() * .075);
            for (int j = 0; j < 3; j++) {
              final v = y - a + j * a * .24, b = a * (.13 + j * .04);
              canvas.drawPath(
                  Path()
                    ..moveTo(w * z, v)
                    ..relativeLineTo(b, a * .51)
                    ..relativeLineTo(-2 * b, 0)
                    ..close(),
                  paint..color = Color.lerp(colors[1], ink, layer * .31)!);
            }
          }
        }
        ridge.lineTo(w, h);
        ridge.close();
        canvas.drawPath(
            ridge, paint..color = Color.lerp(colors[1], ink, layer * .31)!);
      }
    } else {
      for (int i = 0; i < 18000; i++) {
        final pt = Offset(w * random.nextDouble(), h * random.nextDouble());
        canvas.drawLine(
            pt,
            pt + const Offset(.7, 1.1),
            paint
              ..color =
                  i.isEven ? const Color(0x17ffffff) : const Color(0x17000000)
              ..strokeWidth = .6);
      }
    }
  }
}

class Timber extends CustomPainter {
  final int style;
  const Timber([this.style = 0]);
  @override
  bool shouldRepaint(Timber old) => style != old.style;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    final p = Paint();
    void gradient(Rect r, List<Color> colors) {
      if (style != 0)
        colors = colors
            .map((base) => Color.lerp(
                base,
                style == 1 ? const Color(0xff182630) : const Color(0xff510b22),
                style == 1 ? 0.67 : 0.48)!)
            .toList();
      canvas.drawRect(
          r,
          Paint()
            ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: colors)
                .createShader(r));
    }

    const trim = [
      Color(0xffedb271),
      Color(0xffb66932),
      Color(0xff7f3e1b),
      Color(0xff44200f)
    ];
    canvas.clipRRect(RRect.fromRectAndRadius(rect, const Radius.circular(9)));
    gradient(rect, trim);
    for (double top in [3, 69]) {
      gradient(Rect.fromLTWH(12, top, w - 24, 61), const [
        Color(0xff35180b),
        Color(0xff84441f),
        Color(0xffb36c34),
        Color(0xff87421e),
        Color(0xff522811)
      ]);
      gradient(Rect.fromLTWH(0, top + 60, w, 7), trim);
    }
    final r = Random(11);
    for (int i = 0; i < 300; i++) {
      final y = r.nextDouble() * h, x = r.nextDouble() * w;
      final path = Path()
        ..moveTo(x - 200, y)
        ..relativeCubicTo(145, r.nextDouble() * 9 - 4, 240, -5, 400, 0);
      canvas.drawPath(
          path,
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = r.nextDouble() * .9
            ..color =
                i % 4 == 0 ? const Color(0x38ffdf9c) : const Color(0x36281104));
    }
    p.style = PaintingStyle.fill;
    for (final x in [0.0, w - 14]) {
      final rail = Rect.fromLTWH(x, 0, 14, h);
      canvas.drawRect(
          rail,
          Paint()
            ..shader = const LinearGradient(colors: [
              Color(0xff5f2d14),
              Color(0xffdf995b),
              Color(0xff85421e),
              Color(0xff491e0b)
            ]).createShader(rail));
      for (final y in [10.0, h - 10]) {
        canvas.drawCircle(
            Offset(x + 7, y), 4, p..color = const Color(0xff582c12));
        canvas.drawCircle(Offset(x + 7, y - 1), 3, p..color = gold);
      }
    }
  }
}

class Mascot extends CustomPainter {
  final int id;
  const Mascot(this.id);
  @override
  bool shouldRepaint(Mascot old) => old.id != id;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 48);
    final p = Paint();
    final fur = [
      const Color(0xffea8643),
      const Color(0xff9977bc),
      const Color(0xffc4935e),
      const Color(0xff88afb9)
    ][id];
    const cream = Color(0xffffebc5);
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, p..color = color);
    dot(24, 24, 24, ink);
    dot(24, 24, 22, Color.lerp(fur, ink, .64)!);
    for (final x in [12.0, 36.0]) {
      if (id == 2) {
        dot(x, 14, 7, fur);
        dot(x, 14, 4, ink);
      } else {
        c.drawPath(
            Path()
              ..moveTo(x + (x < 24 ? -3 : 3), 6)
              ..lineTo(x - 4, 23)
              ..lineTo(x + 7, 21)
              ..close(),
            p..color = fur);
      }
    }
    dot(24, 26, 16, fur);
    for (final x in [17.0, 31.0]) {
      dot(x, id == 1 ? 24 : 30, id == 1 ? 8 : 7, cream);
      dot(x, 24, id == 1 ? 5 : 2.6, ink);
      dot(x - 1, 23, 1, Colors.white);
    }
    if (id != 1) dot(24, 33, 6, cream);
    c.drawPath(
        Path()
          ..moveTo(20, 29)
          ..lineTo(28, 29)
          ..lineTo(24, 35)
          ..close(),
        p..color = id == 1 ? gold : ink);
  }
}

Widget ivory(String face, Color color, double w, {bool selected = false}) =>
    Container(
        width: w,
        height: w * 1.26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xfffff9e7), Color(0xffefdcba)]),
            borderRadius: BorderRadius.circular(w * .13),
            border: Border.all(
                color: selected
                    ? const Color(0xffffc124)
                    : const Color(0xfffff8de),
                width: selected ? 2.5 : 1),
            boxShadow: [
              if (selected) const BoxShadow(color: Colors.amber, blurRadius: 9),
              BoxShadow(
                  color: const Color(0xffb69b73), offset: Offset(0, w * .075)),
              BoxShadow(
                  color: Colors.black45,
                  offset: Offset(0, w * .12),
                  blurRadius: w * .1)
            ]),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              width: w * .9,
              height: w * .85,
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: face == '★'
                      ? Icon(Icons.star_rounded, size: w * .8, color: color)
                      : Text(face,
                          style: TextStyle(
                              fontSize: w * .8,
                              letterSpacing: -w * .045,
                              fontWeight: FontWeight.w900,
                              color: color,
                              height: 1.04,
                              decoration: TextDecoration.none)))),
          Container(
              width: w * .15,
              height: w * .15,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color.lerp(color, Colors.black, .38)!, color]),
                  boxShadow: const [
                    BoxShadow(offset: Offset(0, 1), color: Colors.white)
                  ]))
        ]));

Widget stockBack(int style) => Container(
    width: 39,
    height: 48,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: const Color(0xffffecc7),
        border: Border.all(color: const Color(0xffb59464)),
        boxShadow: const [
          BoxShadow(color: Colors.black45, offset: Offset(0, 2), blurRadius: 2)
        ]),
    child: DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: themes[style])),
        child: const Icon(Icons.forest_rounded, color: gold, size: 21)));

// Flatten static artwork once per size/theme. A repaint boundary alone retains
// drawing commands, which can still be replayed by the rasterizer.
class StaticArt extends StatefulWidget {
  const StaticArt(this.painter, {super.key});
  final CustomPainter painter;
  @override
  State<StaticArt> createState() => _StaticArtState();
}

class _StaticArtState extends State<StaticArt> {
  ui.Image? image;
  Size? size;
  double? scale;

  @override
  void didUpdateWidget(StaticArt oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.painter.runtimeType != oldWidget.painter.runtimeType ||
        widget.painter.shouldRepaint(oldWidget.painter)) {
      size = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (_, constraints) {
      final s = constraints.biggest;
      if (s.isEmpty) return const SizedBox.shrink();
      final d = min(ratio, 2560 / s.longestSide);
      if (s != size || scale != d) {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder)..scale(d);
        widget.painter.paint(canvas, s);
        final picture = recorder.endRecording();
        final next =
            picture.toImageSync((s.width * d).ceil(), (s.height * d).ceil());
        picture.dispose();
        image?.dispose();
        image = next;
        size = s;
        scale = d;
      }
      return RawImage(
          image: image, fit: BoxFit.fill, filterQuality: FilterQuality.low);
    });
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }
}

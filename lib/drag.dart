import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show RenderProxyBox, PipelineOwner, BoxHitTestResult;

Widget boardFit(Widget child, {Key? key, Size size = const Size(820, 400)}) =>
    SafeArea(
        child: Center(
            child: FittedBox(
                child: SizedBox(
                    key: key,
                    width: size.width,
                    height: size.height,
                    child: child))));

const columnCount = 16;
const slotWidth = 52.0;
const rowHeight = 72.0;
const rackPadding = EdgeInsets.fromLTRB(17, 3, 17, 1);

enum DropZone { discard, meld }

class DragPiece<T extends Object> extends StatelessWidget {
  const DragPiece(
      {super.key,
      required this.data,
      required this.onTap,
      required this.face,
      required this.child});
  final T data;
  final VoidCallback onTap;
  final Widget Function() face;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final board = context.findAncestorStateOfType<_DragBoardState>()!;
    return Semantics(
        button: true,
        onTap: onTap,
        child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => board.begin(e, this, context),
            onPointerMove: board.move,
            onPointerCancel: (e) => board.finish(e, cancel: true),
            onPointerUp: board.finish,
            child: ValueListenableBuilder<bool>(
                valueListenable: board.visibilityFor(data),
                child: child,
                builder: (_, value, child) => Visibility(
                    visible: !value,
                    maintainState: true,
                    maintainAnimation: true,
                    maintainSize: true,
                    child: child!))));
  }
}

class DragBoard extends StatefulWidget {
  const DragBoard(
      {super.key,
      required this.child,
      required this.background,
      required this.size,
      required this.rack,
      required this.discard,
      required this.meld,
      required this.onDrop,
      required this.canDiscard,
      required this.canMeld});
  final Size size;
  final Widget background;
  final GlobalKey rack, discard, meld;
  final bool canDiscard, canMeld;
  final void Function(Object, Object) onDrop;
  final Widget child;
  @override
  State<DragBoard> createState() => _DragBoardState();
}

class _DragBoardState extends State<DragBoard>
    with SingleTickerProviderStateMixin {
  final snapshot = SnapshotController();

  @override
  void didUpdateWidget(DragBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A bot move or server update must remain visible during a drag.
    snapshot.allowSnapshotting = false;
  }

  final _hidden = <Object, ValueNotifier<bool>>{};
  ValueNotifier<bool> visibilityFor(Object id) =>
      _hidden.putIfAbsent(id, () => ValueNotifier(false));
  ValueNotifier<bool>? lifted;
  final offset = ValueNotifier<Offset>(Offset.zero);
  final highlight = ValueNotifier<Rect?>(null);
  late final AnimationController settle;
  @override
  void initState() {
    super.initState();
    settle = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 95))
      ..addListener(_tick);
  }

  int? pointer;
  DragPiece? piece;
  Offset grab = Offset.zero,
      down = Offset.zero,
      origin = Offset.zero,
      from = Offset.zero,
      to = Offset.zero;
  double travel = 0;
  Rect rack = Rect.zero, discard = Rect.zero, meld = Rect.zero;
  Widget? face;
  final surface = GlobalKey();
  RenderBox get box => surface.currentContext!.findRenderObject()! as RenderBox;

  Rect bounds(BuildContext? ctx) {
    final render = ctx?.findRenderObject() as RenderBox?;
    if (render == null) return Rect.zero;
    return render.localToGlobal(Offset.zero, ancestor: box) & render.size;
  }

  void begin(PointerDownEvent e, DragPiece source, BuildContext ctx) {
    if (pointer != null) return;
    if (face != null) clear();
    pointer = e.pointer;
    piece = source;
    down = e.position;
    origin = bounds(ctx).center;
    grab = box.globalToLocal(down);
    travel = 0;
    rack = bounds(widget.rack.currentContext);
    discard = bounds(widget.discard.currentContext);
    meld = bounds(widget.meld.currentContext);
  }

  Object? target(Offset pt) {
    if (rack.contains(pt)) {
      final x = ((pt.dx - rack.left - rackPadding.left) / slotWidth)
          .floor()
          .clamp(0, columnCount - 1);
      final row = ((pt.dy - rack.top - rackPadding.top) / rowHeight)
          .floor()
          .clamp(0, 1);
      return row * columnCount + x;
    }
    if (piece?.data is int) {
      if (widget.canDiscard && discard.contains(pt)) return DropZone.discard;
      if (widget.canMeld && meld.contains(pt)) return DropZone.meld;
    }
    return null;
  }

  Rect slot(int i) => Rect.fromLTWH(
      rack.left + rackPadding.left + (i % columnCount) * slotWidth,
      rack.top + rackPadding.top + (i ~/ columnCount) * rowHeight,
      slotWidth,
      68);
  Rect? area(Object? zone) => zone is int
      ? slot(zone)
      : zone == DropZone.discard
          ? discard
          : zone == DropZone.meld
              ? meld
              : null;
  void move(PointerMoveEvent e) {
    if (pointer != e.pointer) return;
    if (face == null) {
      if ((e.position - down).distanceSquared < 25) return;
      // Keep the temporary RGBA buffer under 24 MB, including wide phones.
      final pixels = View.of(context).physicalSize;
      snapshot.allowSnapshotting = pixels.width * pixels.height <= 6000000;
      lifted = visibilityFor(piece!.data)..value = true;
      setState(() => face = piece!.face());
    }
    final pt = box.globalToLocal(e.position);
    highlight.value = area(target(pt));
    // The feedback lives inside the scaled table, never in global overlay pixels.
    // Keep the original contact point at lift-off, then ease the tile
    // above the fingertip without adding an animation queue or input lag.
    if (travel < 1) {
      final progress = ((pt - grab).distance / 44).clamp(0.0, 1.0);
      if (progress > travel) travel = progress;
    }
    offset.value =
        pt + Offset.lerp(origin - grab, const Offset(0, -17), travel)!;
  }

  void finish(PointerEvent e, {bool cancel = false}) {
    if (pointer != e.pointer) return;
    snapshot.allowSnapshotting = false;
    pointer = null;
    final source = piece!;
    if (face == null) {
      piece = null;
      if (!cancel) source.onTap();
      return;
    }
    final zone = cancel ? null : target(box.globalToLocal(e.position));
    highlight.value = null;
    piece = null;
    if (zone != null) widget.onDrop(source.data, zone);
    if (zone is int && source.data is int || zone == null) {
      from = offset.value;
      to = zone is int ? slot(zone).center : origin;
      settle.forward(from: 0);
    } else {
      clear();
    }
  }

  void _tick() {
    offset.value =
        Offset.lerp(from, to, Curves.easeOutCubic.transform(settle.value))!;
    if (settle.isCompleted) clear();
  }

  void clear() {
    settle.stop();
    lifted?.value = false;
    lifted = null;
    setState(() => face = null);
  }

  @override
  void dispose() {
    snapshot.dispose();
    settle.dispose();
    offset.dispose();
    for (final notifier in _hidden.values) {
      notifier.dispose();
    }
    highlight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
        SnapshotWidget(
            controller: snapshot,
            autoresize: true,
            child: Stack(children: [
              Positioned.fill(child: widget.background),
              boardFit(widget.child, key: surface, size: widget.size),
            ])),
        if (face != null)
          Positioned.fill(
              child: IgnorePointer(
                  child: boardFit(
                      RepaintBoundary(
                          child: Stack(fit: StackFit.expand, children: [
                        RepaintBoundary(
                            child: CustomPaint(
                                painter: _TargetPainter(highlight))),
                        Flow(
                            clipBehavior: Clip.none,
                            delegate: _Feedback(offset),
                            children: [face!])
                      ])),
                      size: widget.size)))
      ]);
}

class _Feedback extends FlowDelegate {
  _Feedback(this.position) : super(repaint: position);
  final ValueNotifier<Offset> position;
  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints c) => c.loosen();
  @override
  void paintChildren(FlowPaintingContext context) {
    final p = position.value - context.getChildSize(0)!.center(Offset.zero);
    context.paintChild(0, transform: Matrix4.translationValues(p.dx, p.dy, 0));
  }

  @override
  bool shouldRepaint(_Feedback old) => old.position != position;
}

class _TargetPainter extends CustomPainter {
  _TargetPainter(this.area) : super(repaint: area);
  final ValueNotifier<Rect?> area;
  @override
  void paint(Canvas c, Size size) {
    final rect = area.value;
    if (rect == null) return;
    final shape =
        RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(7));
    c.drawRRect(shape, Paint()..color = const Color(0x30ffdf91));
    c.drawRRect(
        shape,
        Paint()
          ..color = const Color(0xffffd68a)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_TargetPainter old) => old.area != area;
}

// Share a clock for all tiles. Only their paint offsets change during a slide.
class RackSlide extends SingleChildRenderObjectWidget {
  const RackSlide(
      {required this.animation,
      required this.from,
      required this.to,
      required super.child,
      super.key});
  final Animation<double> animation;
  final int from, to;
  Offset get delta => Offset(
      (from % columnCount - to % columnCount) * slotWidth,
      (from ~/ columnCount - to ~/ columnCount) * rowHeight);
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _SlideBox(animation, delta);
  @override
  void updateRenderObject(
          BuildContext context, covariant _SlideBox renderObject) =>
      renderObject.update(animation, delta);
}

class _SlideBox extends RenderProxyBox {
  _SlideBox(this.animation, this.delta);
  Animation<double> animation;
  Offset delta;
  void update(Animation<double> next, Offset distance) {
    if (next == animation && distance == delta) return;
    if (attached) animation.removeListener(tick);
    animation = next;
    delta = distance;
    if (attached) animation.addListener(tick);
    markNeedsPaint();
  }

  void tick() {
    if (delta != Offset.zero) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    animation.addListener(tick);
  }

  @override
  void detach() {
    animation.removeListener(tick);
    super.detach();
  }

  Offset get translation =>
      delta * (1 - Curves.easeOutCubic.transform(animation.value));
  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset + translation);
  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final d = translation;
    transform.translate(d.dx, d.dy);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
          offset: translation,
          position: position,
          hitTest: (result, p) => super.hitTestChildren(result, position: p));
}

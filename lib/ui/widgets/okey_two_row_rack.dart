import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared premium 3D Okey rack used by practice bots and online tables.
/// Set maxPerRow to 14 for a classic single-row hand or 11 for 101's two rows.
class OkeyTwoRowRack<T> extends StatefulWidget {
  const OkeyTwoRowRack({
    super.key,
    required this.items,
    required this.itemKey,
    required this.itemBuilder,
    required this.onReorder,
    this.maxPerRow = 8,
    this.tileWidth = 40,
    this.rowHeight = 60,
    this.rowGap = 2,
    this.spacing = 2,
  });

  final List<T> items;
  final String Function(T item) itemKey;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final void Function(int oldIndex, int newIndex) onReorder;
  final int maxPerRow;
  final double tileWidth;
  final double rowHeight;
  final double rowGap;
  final double spacing;

  @override
  State<OkeyTwoRowRack<T>> createState() => _OkeyTwoRowRackState<T>();
}

class _OkeyTwoRowRackState<T> extends State<OkeyTwoRowRack<T>> {
  int? draggingIndex;
  int? hoveringIndex;

  void _drop(int target) {
    final source = draggingIndex;
    if (source == null || source == target ||
        source < 0 || source >= widget.items.length ||
        target < 0 || target >= widget.items.length) {
      setState(() { draggingIndex = null; hoveringIndex = null; });
      return;
    }
    HapticFeedback.mediumImpact();
    widget.onReorder(source, target);
    setState(() { draggingIndex = null; hoveringIndex = null; });
  }

  Widget _tile(int index, int rowStart) {
    final item = widget.items[index];
    final active = hoveringIndex == index && draggingIndex != index;
    final face = widget.itemBuilder(context, item, index);
    final positionInRow = index - rowStart;
    final centerOffset = positionInRow - (widget.maxPerRow - 1) / 2;
    final yaw = (centerOffset * .006).clamp(-.055, .055).toDouble();
    final arcLift = (centerOffset.abs() / (widget.maxPerRow / 2)).clamp(0.0, 1.0) * 2.2;

    Widget raisedTile({required Widget child}) => Transform(
      alignment: Alignment.bottomCenter,
      transform: Matrix4.identity()
        ..setEntry(3, 2, .0018)
        ..rotateX(-.075)
        ..rotateY(yaw)
        ..translate(0.0, arcLift, 0.0),
      child: child,
    );

    return DragTarget<int>(
      key: ValueKey('two-row-target-${widget.itemKey(item)}'),
      onWillAcceptWithDetails: (details) {
        if (details.data == index) return false;
        setState(() => hoveringIndex = index);
        return true;
      },
      onLeave: (_) {
        if (hoveringIndex == index) setState(() => hoveringIndex = null);
      },
      onAcceptWithDetails: (_) => _drop(index),
      builder: (context, candidates, rejected) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        width: widget.tileWidth + (active ? 7 : 0),
        height: widget.rowHeight,
        alignment: Alignment.bottomCenter,
        padding: EdgeInsets.symmetric(horizontal: active ? 3.5 : 0),
        decoration: BoxDecoration(
          color: active ? const Color(0x55F2D18A) : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          border: active ? Border.all(color: const Color(0xFFE9C16F), width: 1.2) : null,
          boxShadow: active ? const [
            BoxShadow(color: Color(0x66F5D17D), blurRadius: 10, spreadRadius: 1),
          ] : const [],
        ),
        child: LongPressDraggable<int>(
          data: index,
          maxSimultaneousDrags: 1,
          hapticFeedbackOnStart: true,
          onDragStarted: () {
            HapticFeedback.selectionClick();
            setState(() { draggingIndex = index; hoveringIndex = null; });
          },
          onDraggableCanceled: (_, __) {
            if (mounted) setState(() { draggingIndex = null; hoveringIndex = null; });
          },
          onDragEnd: (_) {
            if (mounted) setState(() { draggingIndex = null; hoveringIndex = null; });
          },
          feedback: Material(
            color: Colors.transparent,
            child: Transform.scale(
              scale: 1.16,
              child: DecoratedBox(
                decoration: const BoxDecoration(boxShadow: [
                  BoxShadow(color: Color(0xCC000000), blurRadius: 18, spreadRadius: 2, offset: Offset(0, 8)),
                  BoxShadow(color: Color(0x77F5D17D), blurRadius: 13, spreadRadius: 1),
                ]),
                child: raisedTile(child: face),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: .2, child: face),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutBack,
            scale: draggingIndex == index ? 1.04 : 1,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                boxShadow: draggingIndex == index ? const [] : const [
                  BoxShadow(color: Color(0x99000000), blurRadius: 5, offset: Offset(1.8, 3.2)),
                  BoxShadow(color: Color(0x55FFFFFF), blurRadius: 1, offset: Offset(-.7, -1)),
                ],
              ),
              child: raisedTile(child: face),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rackRow(List<int> indexes) {
    return SizedBox(
      height: widget.rowHeight,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 3, 10, 1),
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: indexes.map((index) => _tile(index, indexes.first)).toList(),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < widget.items.length; start += widget.maxPerRow) {
      final end = (start + widget.maxPerRow).clamp(0, widget.items.length);
      final indexes = List<int>.generate(end - start, (offset) => start + offset);
      rows.add(_rackRow(indexes));
      if (end < widget.items.length) rows.add(SizedBox(height: widget.rowGap));
    }
    if (rows.isEmpty) rows.add(SizedBox(height: widget.rowHeight));
    return CustomPaint(
      painter: const _PhysicalRackPainter(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(3, 7, 3, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              rows[i],
              if (i < rows.length - 1)
                SizedBox(height: widget.rowGap + 3),
            ],
          ],
        ),
      ),
    );
  }
}


/// One continuous, double-channel wooden 101 rack. The tray is painted as a
/// single solid object: sloped front fascia, raised side walls, two recessed
/// tile channels and a rear retaining lip. Tiles remain real Flutter widgets
/// above the painted body so hit-testing, drag/drop and accessibility work.
class _PhysicalRackPainter extends CustomPainter {
  const _PhysicalRackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Path()
      ..moveTo(5, 5)
      ..quadraticBezierTo(5, 1, 12, 1)
      ..lineTo(w - 12, 1)
      ..quadraticBezierTo(w - 5, 1, w - 5, 7)
      ..lineTo(w - 1, h - 13)
      ..quadraticBezierTo(w, h - 4, w - 10, h - 3)
      ..lineTo(10, h - 3)
      ..quadraticBezierTo(0, h - 4, 1, h - 13)
      ..close();

    canvas.drawShadow(body, const Color(0xCC000000), 9, true);
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFE0A0),
            Color(0xFFB8793F),
            Color(0xFF593019),
            Color(0xFF28150C),
            Color(0xFF9A5D30),
          ],
          stops: [0, .12, .45, .82, 1],
        ).createShader(Offset.zero & size),
    );

    final inner = RRect.fromRectAndRadius(
      Rect.fromLTRB(8, 8, w - 8, h - 10),
      const Radius.circular(9),
    );
    canvas.drawRRect(inner, Paint()..color = const Color(0xFF321A0D));
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = const Color(0xFFE5B878),
    );

    final channelPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF120A06), Color(0xFF241108), Color(0xFF422313)],
      ).createShader(Offset.zero & size);
    final channelLeft = 13.0;
    final channelRight = w - 13.0;
    final channelHeight = (h - 29) / 2;
    for (var row = 0; row < 2; row++) {
      final top = 12 + row * (channelHeight + 4);
      final channel = RRect.fromRectAndRadius(
        Rect.fromLTRB(channelLeft, top, channelRight, top + channelHeight),
        const Radius.circular(5),
      );
      canvas.drawRRect(channel, channelPaint);
      canvas.drawRRect(
        channel,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF100804),
      );
      canvas.drawLine(
        Offset(channelLeft + 4, top + 2),
        Offset(channelRight - 4, top + 2),
        Paint()
          ..color = const Color(0x66FFE2AE)
          ..strokeWidth = 1,
      );
      canvas.drawLine(
        Offset(channelLeft + 3, top + channelHeight - 2),
        Offset(channelRight - 3, top + channelHeight - 2),
        Paint()
          ..color = const Color(0xAA090503)
          ..strokeWidth = 2,
      );
    }

    final fascia = Path()
      ..moveTo(3, h - 13)
      ..lineTo(w - 3, h - 13)
      ..lineTo(w - 10, h - 3)
      ..lineTo(10, h - 3)
      ..close();
    canvas.drawPath(
      fascia,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6B3D20), Color(0xFF2A160C), Color(0xFF9B6337)],
        ).createShader(Offset(0, h - 14) & Size(w, 12)),
    );
    canvas.drawLine(
      const Offset(12, 4),
      Offset(w - 12, 4),
      Paint()
        ..color = const Color(0xFFFFE9BD)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _PhysicalRackPainter oldDelegate) => false;
}

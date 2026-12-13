import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared Okey rack used by practice bots and online tables.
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

  Widget _tile(int index) {
    final item = widget.items[index];
    final active = hoveringIndex == index && draggingIndex != index;
    final face = widget.itemBuilder(context, item, index);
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
          border: active
              ? Border.all(color: const Color(0xFFE9C16F), width: 1.2)
              : null,
          boxShadow: active
              ? const [
                  BoxShadow(color: Color(0x66F5D17D), blurRadius: 10, spreadRadius: 1),
                ]
              : const [],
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
                  BoxShadow(color: Color(0x99000000), blurRadius: 18, spreadRadius: 2, offset: Offset(0, 8)),
                  BoxShadow(color: Color(0x66F5D17D), blurRadius: 13, spreadRadius: 1),
                ]),
                child: face,
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: .2, child: face),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutBack,
            scale: draggingIndex == index ? 1.04 : 1,
            child: face,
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
      rows.add(Container(
        height: widget.rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF24160F), Color(0xFF100B08), Color(0xFF382317)],
          ),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: const Color(0xFFB88B55), width: .8),
          boxShadow: const [
            BoxShadow(color: Color(0x88000000), blurRadius: 5, offset: Offset(0, 2)),
            BoxShadow(color: Color(0x44F5D9A3), blurRadius: 1, offset: Offset(0, 1)),
          ],
        ),
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: indexes.map(_tile).toList(),
            ),
          ),
        ),
      ));
      if (end < widget.items.length) rows.add(SizedBox(height: widget.rowGap));
    }
    if (rows.isEmpty) rows.add(SizedBox(height: widget.rowHeight));
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

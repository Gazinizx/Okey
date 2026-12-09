import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Animated horizontal rack with long-press drag, live insertion preview and spring drop.
class OkeyDragRack<T> extends StatefulWidget {
  const OkeyDragRack({
    super.key,
    required this.items,
    required this.itemKey,
    required this.itemBuilder,
    required this.onReorder,
    this.spacing = 2,
    this.alignment = CrossAxisAlignment.end,
  });

  final List<T> items;
  final String Function(T item) itemKey;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final void Function(int oldIndex, int newIndex) onReorder;
  final double spacing;
  final CrossAxisAlignment alignment;

  @override
  State<OkeyDragRack<T>> createState() => _OkeyDragRackState<T>();
}

class _OkeyDragRackState<T> extends State<OkeyDragRack<T>> {
  int? draggingIndex;
  int? hoveringIndex;

  void _drop(int target) {
    final from = draggingIndex;
    if (from == null || from == target || from < 0 || from >= widget.items.length) {
      setState(() { draggingIndex = null; hoveringIndex = null; });
      return;
    }
    HapticFeedback.mediumImpact();
    widget.onReorder(from, target);
    setState(() { draggingIndex = null; hoveringIndex = null; });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: widget.alignment,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(widget.items.length, (index) {
        final item = widget.items[index];
        final active = hoveringIndex == index && draggingIndex != index;
        return DragTarget<int>(
          key: ValueKey('rack-target-${widget.itemKey(item)}'),
          onWillAcceptWithDetails: (details) {
            if (details.data == index) return false;
            setState(() => hoveringIndex = index);
            return true;
          },
          onLeave: (_) {
            if (hoveringIndex == index) setState(() => hoveringIndex = null);
          },
          onAcceptWithDetails: (details) => _drop(index),
          builder: (context, candidates, rejected) => AnimatedContainer(
            duration: const Duration(milliseconds: 145),
            curve: Curves.easeOutCubic,
            margin: EdgeInsets.symmetric(horizontal: widget.spacing / 2),
            padding: EdgeInsets.only(left: active ? 5 : 0, right: active ? 5 : 0, bottom: active ? 4 : 0),
            decoration: BoxDecoration(
              color: active ? const Color(0x44F4D17F) : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
              border: active ? Border.all(color: const Color(0xCCF4D17F), width: 1) : null,
            ),
            child: LongPressDraggable<int>(
              data: index,
              maxSimultaneousDrags: 1,
              hapticFeedbackOnStart: true,
              onDragStarted: () {
                HapticFeedback.selectionClick();
                setState(() { draggingIndex = index; hoveringIndex = null; });
              },
              onDragUpdate: (_) {},
              onDraggableCanceled: (_, __) => setState(() { draggingIndex = null; hoveringIndex = null; }),
              onDragEnd: (_) {
                if (mounted) setState(() { draggingIndex = null; hoveringIndex = null; });
              },
              feedback: Material(
                color: Colors.transparent,
                child: Transform.scale(
                  scale: 1.17,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: const [
                        BoxShadow(color: Color(0x99000000), blurRadius: 20, spreadRadius: 2, offset: Offset(0, 10)),
                        BoxShadow(color: Color(0x66F5D17D), blurRadius: 15, spreadRadius: 1),
                      ],
                    ),
                    child: widget.itemBuilder(context, item, index),
                  ),
                ),
              ),
              childWhenDragging: AnimatedOpacity(
                duration: const Duration(milliseconds: 120),
                opacity: .22,
                child: widget.itemBuilder(context, item, index),
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutBack,
                scale: draggingIndex == index ? 1.04 : 1,
                child: widget.itemBuilder(context, item, index),
              ),
            ),
          ),
        );
      }),
    );
  }
}

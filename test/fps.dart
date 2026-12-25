import 'dart:io';
import 'dart:math';
import 'dart:ui' show FramePhase, FrameTiming;
import 'package:flutter/material.dart';
import 'package:okey_game/main.dart' show Game;
import 'package:okey_game/rules.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  final key = GlobalKey();
  runApp(
      MaterialApp(home: Game(await SharedPreferences.getInstance(), key: key)));
  await binding.endOfFrame;
  final dynamic state = key.currentState;
  state.start();
  state.local = deal(false, Random(101));
  state.slots.fillRange(0, state.slots.length, null);
  state.update(view(state.local, 0));
  await binding.endOfFrame;
  await Future<void>.delayed(const Duration(milliseconds: 350));
  final RenderBox rack = state.rackKey.currentContext.findRenderObject();
  Offset point(double x) => rack.localToGlobal(Offset(x, 33));
  print(
      'viewport ${binding.platformDispatcher.views.first.physicalSize} rack ${point(43)}');
  final frames = <FrameTiming>[];
  binding.addTimingsCallback(frames.addAll);
  var pos = point(43);
  binding.handlePointerEvent(PointerDownEvent(pointer: 1, position: pos));
  final original = state.slots[0];
  bool sawFeedback = false;
  final sw = Stopwatch()..start();
  for (int i = 1; i <= 240; i++) {
    final next = point(43 + 337 * (1 - cos(i * pi / 40)));
    binding.handlePointerEvent(
        PointerMoveEvent(pointer: 1, position: next, delta: next - pos));
    pos = next;
    if (i == 80) {
      void scan(Element e) {
        if (e.widget is Flow) sawFeedback = true;
        e.visitChildren(scan);
      }

      key.currentContext!.visitChildElements(scan);
    }
    await binding.endOfFrame;
  }
  if (!sawFeedback || state.slots[0] != original || frames.isEmpty) {
    throw StateError("Inconsistent drag sample");
  }
  binding.handlePointerEvent(PointerUpEvent(pointer: 1, position: pos));
  print('elapsed ${sw.elapsedMilliseconds}ms');
  await Future<void>.delayed(const Duration(seconds: 2));
  final samples = frames.skip(40).take(190).toList();
  if (samples.length < 190) {
    print('missing samples ${frames.length}');
    exit(1);
  }
  final span = samples.last.timestampInMicroseconds(FramePhase.rasterFinish) -
      samples.first.timestampInMicroseconds(FramePhase.rasterFinish);
  final build = samples.map((f) => f.buildDuration.inMicroseconds).toList()
    ..sort();
  final raster = samples.map((f) => f.rasterDuration.inMicroseconds).toList()
    ..sort();
  print(
      'fps ${189000000 / span}, p95 build ${build[180]}us raster ${raster[180]}us');
  exit(0);
}

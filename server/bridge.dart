import 'dart:math';
import 'dart:js_interop';
import 'dart:convert';
import '../lib/rules.dart';

@JS('globalThis.okeyMove')
external set handler(JSFunction f);
void main() {
  handler =
      ((String input) {
        final b = jsonDecode(input);
        final StateMap state =
            b['state'] ?? deal(b['classic'], Random.secure());
        final int p = b['p'];
        String? error;
        if (b['action'] != null) {
          error = Rules(state).play(p, b['action'], List<int>.from(b['ids']));
        }
        return jsonEncode({
          'state': state,
          'view': view(state, p),
          'error': error,
        });
      }).toJS;
}

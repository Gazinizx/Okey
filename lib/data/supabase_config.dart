import 'package:supabase_flutter/supabase_flutter.dart';

class OkeySupabaseConfig {
  const OkeySupabaseConfig._();

  // Supabase is accessed through the Okey Cloudflare Worker proxy.
  static const url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://okey.y7923934.workers.dev/supabase',
  );
  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_gAZMGjq0VwXu2HbPivn5Rw_OH5Q_M0G',
  );

  static bool get isConfigured =>
      url.isNotEmpty && publishableKey.isNotEmpty;

  static Future<bool> initializeIfConfigured() async {
    if (!isConfigured) return false;
    await Supabase.initialize(url: url, anonKey: publishableKey);
    return true;
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';

class OkeySupabaseConfig {
  const OkeySupabaseConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');
  static const publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured =>
      url.isNotEmpty && publishableKey.isNotEmpty;

  static Future<bool> initializeIfConfigured() async {
    if (!isConfigured) return false;
    await Supabase.initialize(url: url, anonKey: publishableKey);
    return true;
  }
}

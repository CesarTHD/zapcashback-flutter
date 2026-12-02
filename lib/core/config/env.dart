/// Configuração por ambiente, injetada no build com `--dart-define` ou
/// `--dart-define-from-file=env/<ambiente>.json`.
///
/// Apenas valores públicos ficam aqui: a URL da API SAT e a chave anônima do
/// Supabase (a mesma que o frontend React já expõe no navegador). Credenciais
/// do Firebird, PostgreSQL e Evolution API existem somente no backend.
class Env {
  const Env._();

  static const String _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const String _satApiUrl = String.fromEnvironment('SAT_API_URL', defaultValue: 'http://127.0.0.1:3333');

  static String get supabaseUrl => _trimSlash(_supabaseUrl);

  /// Endereço base do backend `api-zapcashback` (sem o sufixo `/sat`).
  static String get satApiUrl => _trimSlash(_satApiUrl);

  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty && satApiUrl.isNotEmpty;

  static String _trimSlash(String value) => value.trim().replaceFirst(RegExp(r'/+$'), '');
}

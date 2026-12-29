class ApiConfig {
  ApiConfig._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://crumpet-rotunda-recent.ngrok-free.dev/api',
  );

  static const Duration timeout = Duration(seconds: 15);
}
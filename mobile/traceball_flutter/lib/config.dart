abstract final class TraceballConfig {
  static const baseUrl = String.fromEnvironment(
    'TRACEBALL_BASE_URL',
    defaultValue: 'https://traceball-arena-production.up.railway.app',
  );
}

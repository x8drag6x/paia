class AppConfig {
  AppConfig._();

  // Android Emulator -> host computer. For physical phones pass the host PC IP.
  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000/api',
  );

  // Demo company identifier and application marker for manufacturer data.
  // 0xFFFF is only used for local prototyping; do not ship this value.
  static const manufacturerId = 0xFFFF;
  static const marker = <int>[0x41, 0x54]; // ASCII "AT"
}

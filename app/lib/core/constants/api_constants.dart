class ApiConstants {
  // Use 192.168.110.178 (Direct Wi-Fi / LAN) or 127.0.0.1 with 'adb reverse tcp:8000 tcp:8000'
  static const String defaultEmulatorUrl = "http://10.0.2.2:8000";
  static const String defaultLocalUrl = "http://127.0.0.1:8000";
  static const String defaultWifiUrl = "http://192.168.110.178:8000";

  // Current active backend base URL (default to Wi-Fi IP so phone connects seamlessly without cables)
  static String baseUrl = defaultWifiUrl;

  static const String linkEndpoint = "/v1/analyze/link";
  static const String textEndpoint = "/v1/analyze/text";
  static const String qrEndpoint = "/v1/analyze/qr";
  static const String deepScanEndpoint = "/v1/deepscan";
  static const String blocklistCheckEndpoint = "/v1/blocklist/check";
  static const String guardCheckEndpoint = "/v1/guard/check";
  static const String reportEndpoint = "/v1/report";
  static const String metricsEndpoint = "/v1/metrics";
  static const String healthEndpoint = "/health";
}

import 'package:shared_preferences/shared_preferences.dart';

/// Persists device connection configuration locally using SharedPreferences.
class StorageService {
  static const String defaultIpAddress = '192.168.4.1';
  static const String defaultWifiSsid = 'SAUNG-IOT';

  static const String _keyIpAddress = 'esp32_ip_address';
  static const String _keyWifiSsid = 'esp32_wifi_ssid';
  static const String _keyMockMode = 'esp32_mock_mode';

  Future<String> getIpAddress() async {
    final prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString(_keyIpAddress);
    if (ip == null || ip.trim().isEmpty) {
      return defaultIpAddress;
    }
    return ip.trim();
  }

  Future<void> saveIpAddress(String ipAddress) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyIpAddress, ipAddress.trim());
  }

  Future<String> getWifiSsid() async {
    final prefs = await SharedPreferences.getInstance();
    final ssid = prefs.getString(_keyWifiSsid);
    if (ssid == null || ssid.trim().isEmpty) {
      return defaultWifiSsid;
    }
    return ssid.trim();
  }

  Future<void> saveWifiSsid(String ssid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyWifiSsid, ssid.trim());
  }

  Future<bool> getMockMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyMockMode) ?? false;
  }

  Future<void> saveMockMode(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyMockMode, enabled);
  }
}

#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include <RTClib.h>
#include <Preferences.h>

// ===================================
// WIFI & HTTP SERVER (WOKWI)
// ===================================

const char* WIFI_SSID = "Wokwi-GUEST";
const char* WIFI_PASS = "";

WebServer server(80);

// ===================================
// PIN CONFIGURATION
// ===================================

#define RELAY_SAUNG 18
#define RELAY_PENDOPO 19
#define LOAD_POT_PIN 34 // Simulasi beban arus sensor PZEM di Wokwi

// Relay aktif LOW
#define RELAY_ON LOW
#define RELAY_OFF HIGH

// ===================================
// OBJECT
// ===================================

RTC_DS1307 rtc;
Preferences prefs;

// ===================================
// SCHEDULE
// ===================================

// Default Saung: 17:50 - 06:00
int saungOn = 1070;
int saungOff = 360;

// Default Pendopo: 18:00 - 05:30
int pendopoOn = 1080;
int pendopoOff = 330;

// ===================================
// OPERATING MODE
// ===================================

bool saungAuto = true;
bool pendopoAuto = true;

bool saungState = false;
bool pendopoState = false;

// ===================================
// SIMULATED MONITORING STATE
// ===================================

float energyKwh = 8.42;
unsigned long lastEnergyUpdateMs = 0;

// ===================================
// TIME CONVERSION
// ===================================

int timeToMinutes(String t) {
  int separator = t.indexOf(':');
  if (separator < 0) return -1;

  int h = t.substring(0, separator).toInt();
  int m = t.substring(separator + 1).toInt();

  if (h < 0 || h > 23 || m < 0 || m > 59) return -1;
  return h * 60 + m;
}

String minutesToTime(int value) {
  char buffer[6];
  sprintf(buffer, "%02d:%02d", value / 60, value % 60);
  return String(buffer);
}

// ===================================
// SAVE AND LOAD SCHEDULE
// ===================================

void saveSettings() {
  prefs.begin("smart-saung", false);
  prefs.putInt("sOn", saungOn);
  prefs.putInt("sOff", saungOff);
  prefs.putInt("pOn", pendopoOn);
  prefs.putInt("pOff", pendopoOff);
  prefs.end();
  Serial.println("Jadwal berhasil disimpan.");
}

void loadSettings() {
  prefs.begin("smart-saung", true);
  saungOn = prefs.getInt("sOn", 1070);
  saungOff = prefs.getInt("sOff", 360);
  pendopoOn = prefs.getInt("pOn", 1080);
  pendopoOff = prefs.getInt("pOff", 330);
  prefs.end();
}

// ===================================
// RELAY CONTROL
// ===================================

void setSaung(bool state) {
  saungState = state;
  digitalWrite(RELAY_SAUNG, state ? RELAY_ON : RELAY_OFF);
}

void setPendopo(bool state) {
  pendopoState = state;
  digitalWrite(RELAY_PENDOPO, state ? RELAY_ON : RELAY_OFF);
}

// ===================================
// AUTOMATIC SCHEDULE LOGIC
// ===================================

bool scheduleOn(int now, int on, int off) {
  if (on < off) {
    return now >= on && now < off;
  }
  if (on > off) {
    // Jadwal melewati tengah malam
    return now >= on || now < off;
  }
  return false;
}

// ===================================
// HTTP JSON API HANDLERS (FLUTTER APP)
// ===================================

void sendCorsHeaders() {
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.sendHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  server.sendHeader("Access-Control-Allow-Headers", "Content-Type");
}

void sendJson(int code, const String& json) {
  sendCorsHeaders();
  server.send(code, "application/json", json);
}

// GET /api/status
void handleApiStatus() {
  unsigned long uptimeSec = millis() / 1000;
  String json = "{";
  json += "\"device_id\":\"SAUNG_ESP32_001\",";
  json += "\"device_name\":\"Saung Monitor\",";
  json += "\"online\":true,";
  json += "\"wifi_ssid\":\"" + String(WIFI_SSID) + "\",";
  json += "\"uptime\":" + String(uptimeSec) + ",";
  json += "\"sensor_status\":\"connected\",";
  json += "\"firmware_version\":\"1.0.0\"";
  json += "}";
  sendJson(200, json);
}

// GET /api/monitoring
void handleApiMonitoring() {
  int rawPot = analogRead(LOAD_POT_PIN); // 0 - 4095
  float potRatio = rawPot / 4095.0;

  float voltage = 220.0 + ((millis() % 20) - 10) * 0.1;
  float baseCurrent = (saungState ? 0.45 : 0.05) + (pendopoState ? 0.40 : 0.0);
  float current = baseCurrent + (potRatio * 2.00);
  float powerFactor = 0.95;
  float power = voltage * current * powerFactor;

  unsigned long nowMs = millis();
  if (lastEnergyUpdateMs > 0) {
    float hoursElapsed = (nowMs - lastEnergyUpdateMs) / 3600000.0;
    energyKwh += (power / 1000.0) * hoursElapsed;
  }
  lastEnergyUpdateMs = nowMs;

  DateTime now = rtc.now();
  unsigned long ts = now.unixtime();

  String json = "{";
  json += "\"voltage\":" + String(voltage, 1) + ",";
  json += "\"current\":" + String(current, 2) + ",";
  json += "\"power\":" + String(power, 1) + ",";
  json += "\"energy\":" + String(energyKwh, 3) + ",";
  json += "\"frequency\":50.0,";
  json += "\"power_factor\":" + String(powerFactor, 2) + ",";
  json += "\"timestamp\":" + String(ts);
  json += "}";
  sendJson(200, json);
}

// GET /api/lampu
void handleApiGetLamp() {
  DateTime now = rtc.now();
  char rtcBuf[6];
  sprintf(rtcBuf, "%02d:%02d", now.hour(), now.minute());

  String json = "{";
  json += "\"lamp_id\":1,";
  json += "\"lamp_name\":\"Lampu Saung\",";
  json += "\"state\":\"" + String(saungState ? "ON" : "OFF") + "\",";
  json += "\"relay_status\":" + String(saungState ? "true" : "false") + ",";
  json += "\"control_mode\":\"" + String(saungAuto ? "auto" : "manual") + "\",";
  json += "\"rtc_time\":\"" + String(rtcBuf) + "\",";
  json += "\"lamps\":[";
  json += "{";
  json += "\"lamp_id\":1,\"key\":\"saung\",\"lamp_name\":\"Lampu Saung\",";
  json += "\"state\":\"" + String(saungState ? "ON" : "OFF") + "\",";
  json += "\"relay_status\":" + String(saungState ? "true" : "false") + ",";
  json += "\"control_mode\":\"" + String(saungAuto ? "auto" : "manual") + "\",";
  json += "\"schedule_on\":\"" + minutesToTime(saungOn) + "\",";
  json += "\"schedule_off\":\"" + minutesToTime(saungOff) + "\"";
  json += "},";
  json += "{";
  json += "\"lamp_id\":2,\"key\":\"pendopo\",\"lamp_name\":\"Lampu Pendopo\",";
  json += "\"state\":\"" + String(pendopoState ? "ON" : "OFF") + "\",";
  json += "\"relay_status\":" + String(pendopoState ? "true" : "false") + ",";
  json += "\"control_mode\":\"" + String(pendopoAuto ? "auto" : "manual") + "\",";
  json += "\"schedule_on\":\"" + minutesToTime(pendopoOn) + "\",";
  json += "\"schedule_off\":\"" + minutesToTime(pendopoOff) + "\"";
  json += "}";
  json += "]}";
  sendJson(200, json);
}

String extractJsonStringValue(const String& body, const String& key) {
  String pattern = "\"" + key + "\"";
  int keyIdx = body.indexOf(pattern);
  if (keyIdx < 0) return "";
  int colonIdx = body.indexOf(':', keyIdx + pattern.length());
  if (colonIdx < 0) return "";
  int firstQuote = body.indexOf('"', colonIdx + 1);
  if (firstQuote < 0) return "";
  int secondQuote = body.indexOf('"', firstQuote + 1);
  if (secondQuote < 0) return "";
  return body.substring(firstQuote + 1, secondQuote);
}

// POST /api/lampu
void handleApiPostLamp() {
  if (!server.hasArg("plain")) {
    sendJson(400, "{\"success\":false,\"state\":\"" + String(saungState ? "ON" : "OFF") + "\",\"message\":\"Body JSON kosong\"}");
    return;
  }

  String body = server.arg("plain");

  // 1. Sinkronisasi waktu RTC
  String rtcVal = extractJsonStringValue(body, "rtc_time");
  if (rtcVal.length() > 0) {
    setRTC("SETTIME," + rtcVal);
    sendJson(200, "{\"success\":true,\"state\":\"" + String(saungState ? "ON" : "OFF") + "\",\"message\":\"Waktu RTC berhasil disinkronkan\"}");
    return;
  }

  String lampKey = extractJsonStringValue(body, "lamp");
  lampKey.toLowerCase();
  bool isPendopo = (lampKey == "pendopo");
  String label = isPendopo ? "Lampu Pendopo" : "Lampu Saung";

  // 2. Ubah jadwal otomatis
  String schOn = extractJsonStringValue(body, "schedule_on");
  String schOff = extractJsonStringValue(body, "schedule_off");
  if (schOn.length() > 0 && schOff.length() > 0) {
    int onMin = timeToMinutes(schOn);
    int offMin = timeToMinutes(schOff);
    if (onMin < 0 || offMin < 0 || onMin == offMin) {
      sendJson(400, "{\"success\":false,\"state\":\"OFF\",\"message\":\"Format jadwal tidak valid\"}");
      return;
    }
    if (isPendopo) {
      pendopoOn = onMin;
      pendopoOff = offMin;
    } else {
      saungOn = onMin;
      saungOff = offMin;
    }
    saveSettings();
    bool current = isPendopo ? pendopoState : saungState;
    sendJson(200, "{\"success\":true,\"state\":\"" + String(current ? "ON" : "OFF") + "\",\"message\":\"Jadwal " + label + " disimpan\"}");
    return;
  }

  // 3. Ubah mode AUTO / MANUAL
  String modeVal = extractJsonStringValue(body, "mode");
  modeVal.toUpperCase();
  if (modeVal == "AUTO" || modeVal == "MANUAL") {
    bool isAuto = (modeVal == "AUTO");
    if (isPendopo) {
      pendopoAuto = isAuto;
    } else {
      saungAuto = isAuto;
    }
    bool current = isPendopo ? pendopoState : saungState;
    sendJson(200, "{\"success\":true,\"state\":\"" + String(current ? "ON" : "OFF") + "\",\"message\":\"" + label + " diatur ke mode " + modeVal + "\"}");
    return;
  }

  // 4. Kontrol ON / OFF manual
  String stateVal = extractJsonStringValue(body, "state");
  stateVal.toUpperCase();
  if (stateVal == "ON" || stateVal == "OFF") {
    bool turnOn = (stateVal == "ON");
    if (isPendopo) {
      pendopoAuto = false;
      setPendopo(turnOn);
    } else {
      saungAuto = false;
      setSaung(turnOn);
    }
    sendJson(200, "{\"success\":true,\"state\":\"" + stateVal + "\",\"message\":\"" + label + " berhasil " + String(turnOn ? "dinyalakan" : "dimatikan") + "\"}");
    return;
  }

  sendJson(400, "{\"success\":false,\"state\":\"OFF\",\"message\":\"Perintah JSON tidak dikenali\"}");
}

void handleNotFound() {
  if (server.method() == HTTP_OPTIONS) {
    sendCorsHeaders();
    server.send(204);
    return;
  }
  sendJson(404, "{\"error\":\"Endpoint tidak ditemukan\"}");
}

// ===================================
// DISPLAY STATUS (SERIAL)
// ===================================

void showStatus() {
  DateTime now = rtc.now();

  Serial.println();
  Serial.println("===== SMART SAUNG STATUS =====");
  Serial.print("Waktu: ");
  if (now.hour() < 10) Serial.print("0");
  Serial.print(now.hour());
  Serial.print(":");
  if (now.minute() < 10) Serial.print("0");
  Serial.println(now.minute());

  Serial.print("Saung: ");
  Serial.print(saungState ? "ON" : "OFF");
  Serial.print(" | Mode: ");
  Serial.println(saungAuto ? "AUTO" : "MANUAL");

  Serial.print("Jadwal Saung: ");
  Serial.print(minutesToTime(saungOn));
  Serial.print(" - ");
  Serial.println(minutesToTime(saungOff));

  Serial.print("Pendopo: ");
  Serial.print(pendopoState ? "ON" : "OFF");
  Serial.print(" | Mode: ");
  Serial.println(pendopoAuto ? "AUTO" : "MANUAL");

  Serial.print("Jadwal Pendopo: ");
  Serial.print(minutesToTime(pendopoOn));
  Serial.print(" - ");
  Serial.println(minutesToTime(pendopoOff));
  Serial.println("==============================");
  Serial.println();
}

// ===================================
// SET RTC TIME & SERIAL COMMANDS
// ===================================

void setRTC(String cmd) {
  int first = cmd.indexOf(',');
  int second = cmd.indexOf(',', first + 1);
  if (first < 0 || second < 0) {
    Serial.println("Format SETTIME salah.");
    return;
  }

  String dateText = cmd.substring(first + 1, second);
  String timeText = cmd.substring(second + 1);

  int y, mo, d, h, mi, s;
  if (sscanf(dateText.c_str(), "%d-%d-%d", &y, &mo, &d) != 3 ||
      sscanf(timeText.c_str(), "%d:%d:%d", &h, &mi, &s) != 3) {
    Serial.println("Format tanggal/waktu salah.");
    return;
  }

  if (y < 2000 || y > 2099 || mo < 1 || mo > 12 || d < 1 || d > 31 ||
      h < 0 || h > 23 || mi < 0 || mi > 59 || s < 0 || s > 59) {
    Serial.println("Nilai tanggal/waktu tidak valid.");
    return;
  }

  rtc.adjust(DateTime(y, mo, d, h, mi, s));
  Serial.println("RTC berhasil diatur.");
}

void processCommand(String cmd) {
  cmd.trim();
  Serial.print("Command: ");
  Serial.println(cmd);

  if (cmd == "GET") { showStatus(); return; }
  if (cmd == "MANUAL,S,ON") { saungAuto = false; setSaung(true); showStatus(); return; }
  if (cmd == "MANUAL,S,OFF") { saungAuto = false; setSaung(false); showStatus(); return; }
  if (cmd == "MANUAL,P,ON") { pendopoAuto = false; setPendopo(true); showStatus(); return; }
  if (cmd == "MANUAL,P,OFF") { pendopoAuto = false; setPendopo(false); showStatus(); return; }
  if (cmd == "MODE,S,AUTO") { saungAuto = true; showStatus(); return; }
  if (cmd == "MODE,P,AUTO") { pendopoAuto = true; showStatus(); return; }

  if (cmd.startsWith("SET,")) {
    int a = cmd.indexOf(',');
    int b = cmd.indexOf(',', a + 1);
    int c = cmd.indexOf(',', b + 1);
    if (a < 0 || b < 0 || c < 0) { Serial.println("Format SET salah."); return; }

    String group = cmd.substring(a + 1, b);
    int on = timeToMinutes(cmd.substring(b + 1, c));
    int off = timeToMinutes(cmd.substring(c + 1));
    if (on < 0 || off < 0 || on == off) { Serial.println("Waktu tidak valid."); return; }

    if (group == "S") { saungOn = on; saungOff = off; }
    else if (group == "P") { pendopoOn = on; pendopoOff = off; }
    else { Serial.println("Grup tidak dikenal."); return; }

    saveSettings();
    showStatus();
    return;
  }

  if (cmd.startsWith("SETTIME,")) {
    setRTC(cmd);
    return;
  }

  Serial.println("Perintah tidak dikenal.");
}

// ===================================
// SETUP
// ===================================

void setup() {
  Serial.begin(115200);
  Serial.setTimeout(100);

  pinMode(RELAY_SAUNG, OUTPUT);
  pinMode(RELAY_PENDOPO, OUTPUT);
  setSaung(false);
  setPendopo(false);

  Wire.begin(21, 22);
  if (!rtc.begin()) {
    Serial.println("ERROR: RTC tidak ditemukan!");
    while (true) { delay(1000); }
  }
  if (!rtc.isrunning()) {
    Serial.println("RTC belum berjalan.");
    rtc.adjust(DateTime(F(__DATE__), F(__TIME__)));
  }

  loadSettings();

  Serial.print("Menghubungkan ke Wi-Fi Wokwi");
  WiFi.begin(WIFI_SSID, WIFI_PASS);
  while (WiFi.status() != WL_CONNECTED) {
    delay(300);
    Serial.print(".");
  }
  Serial.println("\nWi-Fi terhubung! IP: " + WiFi.localIP().toString());

  server.on("/api/status", HTTP_GET, handleApiStatus);
  server.on("/api/monitoring", HTTP_GET, handleApiMonitoring);
  server.on("/api/lampu", HTTP_GET, handleApiGetLamp);
  server.on("/api/lampu", HTTP_POST, handleApiPostLamp);
  server.onNotFound(handleNotFound);
  server.begin();

  Serial.println("==============================");
  Serial.println(" SMART SAUNG SYSTEM STARTED");
  Serial.println("==============================");
  Serial.println("RTC DS1307: OK | Relay: READY | HTTP API: PORT 80");
}

// ===================================
// MAIN LOOP
// ===================================

void loop() {
  server.handleClient();

  if (Serial.available()) {
    String cmd = Serial.readStringUntil('\n');
    processCommand(cmd);
  }

  DateTime now = rtc.now();
  int currentMinute = now.hour() * 60 + now.minute();

  if (saungAuto) {
    bool shouldBeOn = scheduleOn(currentMinute, saungOn, saungOff);
    setSaung(shouldBeOn);
  }

  if (pendopoAuto) {
    bool shouldBeOn = scheduleOn(currentMinute, pendopoOn, pendopoOff);
    setPendopo(shouldBeOn);
  }

  static unsigned long lastStatus = 0;
  if (millis() - lastStatus >= 5000) {
    lastStatus = millis();
    showStatus();
  }

  delay(20);
}

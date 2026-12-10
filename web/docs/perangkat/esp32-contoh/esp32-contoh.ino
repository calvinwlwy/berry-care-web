// Contoh ini belum diuji pada perangkat keras.
// Implementasi baca NPK harus disesuaikan dengan model dan dokumentasi sensor.
#include <DHT.h>
#include <HTTPClient.h>
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <math.h>

#include "secrets.h"

#define DHT_PIN 4
#define DHT_TYPE DHT22

const char* endpoint = "/api/device/readings";
const unsigned long sendIntervalMs = 60000;
DHT dht(DHT_PIN, DHT_TYPE);

bool readNpk(float& nitrogen, float& phosphorus, float& potassium)
{
  // TODO: implementasi bergantung pada model sensor, rangkaian RS485,
  // baud rate, alamat Modbus, dan peta register dari produsennya.
  nitrogen = NAN;
  phosphorus = NAN;
  potassium = NAN;
  return false;
}

bool sendReadings()
{
  float nitrogen = NAN;
  float phosphorus = NAN;
  float potassium = NAN;
  const bool npkAvailable = readNpk(nitrogen, phosphorus, potassium);
  const bool soilValid = npkAvailable
    && isfinite(nitrogen)
    && isfinite(phosphorus)
    && isfinite(potassium);

  const float temperature = dht.readTemperature();
  const float humidity = dht.readHumidity();
  const bool airValid = isfinite(temperature) && isfinite(humidity);

  if (!soilValid && !airValid) {
    Serial.println("Tidak ada kelompok sensor valid; data dilewati.");
    return false;
  }

  String payload = "{";
  bool hasField = false;
  if (soilValid) {
    if (strlen(POLYBAG_CODE) > 0) {
      payload += "\"polybag_code\":\"" + String(POLYBAG_CODE) + "\",";
    }
    payload += "\"nitrogen\":" + String(nitrogen, 2);
    payload += ",\"phosphorus\":" + String(phosphorus, 2);
    payload += ",\"potassium\":" + String(potassium, 2);
    hasField = true;
  }

  if (airValid) {
    if (hasField) payload += ",";
    payload += "\"temperature\":" + String(temperature, 2);
    payload += ",\"humidity\":" + String(humidity, 2);
  }
  payload += "}";

  for (int attempt = 1; attempt <= 3; attempt++) {
    WiFiClientSecure client;
    client.setCACert(SERVER_CA_CERT);
    HTTPClient http;
    const String url = String(SERVER_URL) + endpoint;
    if (!http.begin(client, url)) {
      Serial.println("Tidak dapat memulai koneksi HTTP.");
    } else {
      http.addHeader("Content-Type", "application/json");
      http.addHeader("X-Device-Key", DEVICE_KEY);
      const int status = http.POST(payload);
      const String response = http.getString();
      http.end();

      if (status >= 200 && status < 300) {
        Serial.println("Pembacaan diterima server.");
        return true;
      }

      Serial.printf("Pengiriman gagal (HTTP %d), percobaan %d/3.\n", status, attempt);
      Serial.println(response);
    }

    if (attempt < 3) delay(5000);
  }

  return false;
}

void connectWifi()
{
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Menghubungkan Wi-Fi");
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println();
}

void setup()
{
  Serial.begin(115200);
  dht.begin();
  connectWifi();
}

void loop()
{
  if (WiFi.status() != WL_CONNECTED) connectWifi();
  sendReadings();
  delay(sendIntervalMs);
}

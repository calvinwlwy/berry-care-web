# API Ingest Perangkat

Perangkat ESP32 mengirim pembacaan ke `POST /api/device/readings` melalui
HTTPS. Endpoint ini tidak memakai Bearer token Sanctum.

## Membuat perangkat

1. Jalankan `php artisan migrate`.
2. Login sebagai admin dan buka **Lahan & Polybag → Perangkat**.
3. Buat perangkat, pilih pot bila perangkat akan mengirim NPK, lalu salin
   kunci yang ditampilkan. Kunci diawali `bc_` dan hanya ditampilkan sekali.
4. Simpan kunci di konfigurasi rahasia perangkat. Buat ulang kunci dari
   halaman yang sama bila hilang atau terpapar; kunci lama langsung dicabut.

Kunci dikirim pada header `X-Device-Key`. Database hanya menyimpan SHA-256
kunci dan awalan delapan karakter untuk identifikasi di halaman admin.

## Body JSON

```json
{
  "polybag_code": "POT-05",
  "nitrogen": 42.0,
  "phosphorus": 25.0,
  "potassium": 130.0,
  "soil_moisture": 55.0,
  "temperature": 24.5,
  "humidity": 82.0,
  "recorded_at": "2026-11-29T10:00:00Z"
}
```

`polybag_code` diperlukan untuk data tanah bila perangkat tidak terikat pot.
Jika terikat pot, kode boleh tidak dikirim; bila dikirim harus sama dengan
pot terikat. Pot harus aktif. Kelompok tanah memerlukan nitrogen, phosphorus,
dan potassium bersama-sama; `soil_moisture` opsional. Kelompok udara
memerlukan temperature dan humidity bersama-sama. Kirim sekurangnya salah
satu kelompok, atau keduanya sekaligus.

Rentang validasi mengikuti API: N/P/K 0–1000, moisture dan humidity 0–100,
suhu -10–60 °C. `recorded_at` opsional dan secara default memakai waktu
server; jika dikirim, waktunya harus berada dalam 24 jam terakhir dan tidak
lebih dari lima menit di masa depan. Nilai kosong atau bukan angka ditolak
dengan 422.

Respons sukses:

```json
{
  "message": "Data diterima.",
  "data": {
    "sensor_reading_id": 41,
    "climate_reading_id": 27
  }
}
```

ID kelompok yang tidak dikirim bernilai `null`. Respons sukses berstatus
201. Kegagalan:

| Status | Arti |
|---|---|
| 401 | Header hilang, salah, atau perangkat nonaktif: `{"message":"Kunci perangkat tidak valid."}` |
| 422 | Payload, kelompok, waktu, atau pot tidak valid; berisi `message` dan `errors` per kolom |
| 429 | Batas 30 request/menit per perangkat atau 120 request/menit per IP; perhatikan header `Retry-After` |

Setiap data gabungan disimpan dalam satu transaksi. Evaluasi ambang batas
yang sama membuat atau menyelesaikan peringatan otomatis. Pembacaan tanah
tanpa moisture tidak memicu maupun menyelesaikan peringatan kadar air.

## Contoh dan alat uji

- Postman: `docs/postman/Berry_Care_Perangkat_API.postman_collection.json`
- Contoh ESP32 Arduino: `docs/perangkat/esp32-contoh/esp32-contoh.ino`

Contoh ESP32 memerlukan `secrets.h` lokal yang dibuat dari
`secrets.example.h`. `secrets.h` diabaikan Git dan tidak boleh dibagikan.
Untuk TLS, isi `SERVER_CA_CERT` dengan CA yang menandatangani sertifikat
server dan gunakan URL HTTPS yang benar.
Contoh tersebut belum diuji pada perangkat keras; implementasi baca NPK
sengaja berupa TODO karena protokol/register bergantung pada model sensornya.

# Endpoint API

Base URL lokal: `http://127.0.0.1:8000/api`. Kecuali register/login/SSO,
endpoint API memerlukan `Authorization: Bearer <token>` Sanctum. Semua
endpoint domain dibatasi 60 request per menit per pengguna. Respons list
menggunakan `data`, `links`, dan `meta`; validasi memakai status 422 dengan
`message` serta `errors`.

| Metode | URL | Token | Akses | Fungsi dan contoh body | Respons sukses |
|---|---|---:|---|---|---|
| POST | `/register` | Tidak | Publik bila flag aktif | Buat akun petani; `{ "name":"A", "email":"a@example.test", "password":"...", "password_confirmation":"..." }` | 201, user dan token |
| POST | `/login` | Tidak | Semua akun API | Login email/password | 200, user dan token |
| POST | `/auth/google` | Tidak | Google SSO | Kirim `{ "id_token":"..." }` | 200, user dan token |
| GET | `/user` | Ya | Semua pengguna | Profil akun | 200, user |
| POST | `/logout` | Ya | Semua pengguna | Cabut token saat ini | 200, message |
| GET | `/getuser` | Ya | Admin | Daftar pengguna | 200, data |
| POST | `/adduser` | Ya | Admin | Buat petani; name, email, password | 201, data |
| PUT | `/updateuser/{id}` | Ya | Admin | Ubah data petani | 200, data |
| DELETE | `/deleteuser/{id}` | Ya | Admin | Hapus pengguna selain diri sendiri | 200, message |
| GET | `/polybags?q=&block=&is_active=&per_page=` | Ya | Semua | Cari/filter polybag dan status sensor terakhir | 200, paginasi |
| POST | `/polybags` | Ya | Admin | `{ "code":"POT-09", "block":"A", "location":"Bedeng 9" }` | 201, polybag |
| GET | `/polybags/{id}` | Ya | Semua | Detail, pembacaan terakhir, status evaluasi | 200, polybag |
| PUT/PATCH | `/polybags/{id}` | Ya | Admin | Ubah code/block/location/is_active | 200, polybag |
| DELETE | `/polybags/{id}` | Ya | Admin | Hapus polybag dan pembacaan terkait | 204 |
| GET | `/polybags/{id}/readings?from=&to=&per_page=` | Ya | Semua | Riwayat pembacaan sensor | 200, paginasi |
| POST | `/polybags/{id}/readings` | Ya | Admin | `{ "soil_moisture":60,"nitrogen":40,"phosphorus":25,"potassium":140,"recorded_at":"2026-11-12T08:00:00+07:00" }` | 201, pembacaan |
| GET | `/climate?from=&to=&per_page=` | Ya | Semua | Riwayat suhu/kelembapan | 200, paginasi |
| GET | `/climate/latest` | Ya | Semua | Pembacaan iklim terbaru | 200, `data` atau null |
| POST | `/climate` | Ya | Admin | `{ "temperature":22.5,"humidity":80,"recorded_at":"2026-11-12T08:00:00+07:00" }` | 201, pembacaan |
| GET | `/diagnoses?type=&polybag_id=&kategori_id=&per_page=` | Ya | Semua | Daftar diagnosis, termasuk filter kategori | 200, paginasi |
| POST | `/diagnoses` | Ya | Semua | type, label, confidence (opsional), severity, scanned_at, optional kategori_id, image JPG/PNG, detections (array JSON atau string JSON multipart, maksimal 20 item), dan model_name | 201, diagnosis; user dari token |
| GET | `/diagnoses/{id}` | Ya | Semua | Detail diagnosis | 200, diagnosis |
| PUT/PATCH | `/diagnoses/{id}` | Ya | Admin | Ubah data diagnosis/foto | 200, diagnosis |
| DELETE | `/diagnoses/{id}` | Ya | Admin | Hapus diagnosis/foto | 204 |
| GET | `/ripeness-scans?polybag_id=&per_page=` | Ya | Semua | Riwayat estimasi kematangan, dapat difilter per pot | 200, paginasi |
| POST | `/ripeness-scans` | Ya | Semua | Multipart: `polybag_id`, `counts` JSON (nama kelas aktual ke jumlah non-negatif; boleh kosong bila model tidak menemukan objek), `scanned_at`, `image` JPG/PNG; `detections` dan `model_name` opsional | 201, pemindaian |
| GET | `/kategori?q=&per_page=` | Ya | Admin, petani | Cari kategori, pagination dan diagnoses_count | 200, paginasi |
| POST | `/kategori` | Ya | Admin | `{ "nama_kategori":"Penyakit Daun","deskripsi":"..." }` | 201, kategori |
| GET | `/kategori/{id}` | Ya | Admin, petani | Detail kategori dan diagnoses_count | 200, kategori |
| PUT/PATCH | `/kategori/{id}` | Ya | Admin | Ubah nama/deskripsi kategori | 200, kategori |
| DELETE | `/kategori/{id}` | Ya | Admin | Hapus jika belum digunakan diagnosis | 204 atau 409 |
| GET | `/alerts?status=&severity=&per_page=` | Ya | Semua | Daftar peringatan | 200, paginasi |
| POST | `/alerts` | Ya | Admin | `{ "type":"manual","severity":"warning","message":"..." }` | 201, peringatan manual |
| GET | `/alerts/{id}` | Ya | Semua | Detail peringatan | 200, alert |
| PATCH | `/alerts/{id}/resolve` | Ya | Semua | Tandai selesai; resolver dari token | 200, alert resolved |
| DELETE | `/alerts/{id}` | Ya | Admin | Hapus peringatan | 204 |
| GET | `/thresholds` | Ya | Semua | Daftar ambang batas | 200, data |
| PUT | `/thresholds` | Ya | Admin | `{ "thresholds":{"humidity_max":85,"soil_moisture_min":45} }` | 200, data |
| GET | `/dashboard/summary` | Ya | Semua | Ringkasan status kebun, alert, iklim, diagnosis, rerata air 7 hari, serta hitungan kematangan dari pemindaian terakhir tiap pot aktif dalam 7 hari | 200, data |

Validasi sensor: kadar air dan kelembapan 0–100; N/P/K 0–1000; suhu
-10–60 °C; timestamp maksimal lima menit di masa depan. Endpoint tulis
pembacaan lama kini hanya dapat dipakai admin; ingest perangkat memakai
`X-Device-Key` pada `POST /api/device/readings` dan tidak memakai token
Sanctum. Lihat `docs/perangkat/api-perangkat.md` untuk kontraknya.
Setiap item `detections` berisi `label` (maksimal 100 karakter),
`confidence` (0–100), dan `box` berupa empat koordinat ternormalisasi (0–1).
`detections` dan `model_name` bersifat opsional/null sehingga temuan manual
tetap kompatibel. Resource diagnosis juga mengembalikan `kategori_label`
(kategori tersimpan atau hasil pemetaan label), `recommendation` (saran
tindakan awal, nullable), dan `is_ai_assisted` untuk membedakan temuan yang
ditinjau dengan bantuan model dari input manual.
Pemindaian kematangan memakai kelas aktual yang tertanam pada model yang
dipilih; API tidak menetapkan kelas kematangan baku. `counts` adalah objek
JSON dengan nama kelas sebagai kunci dan jumlah bilangan bulat non-negatif
sebagai nilai (maksimal 20 kelas). Untuk multipart, kirim `counts` dan
`detections` sebagai string JSON. `detections` opsional, maksimal 100 item,
dengan bentuk yang sama seperti metadata kotak diagnosis. Foto wajib JPG/PNG
dan maksimal 5 MB. Pemindaian terhubung ke akun pengguna dari token.
Pemindaian kematangan yang tersimpan mencegah pot dihapus; nonaktifkan pot
sebagai gantinya. Ringkasan dashboard hanya menjumlahkan pemindaian terakhir
masing-masing pot aktif dalam jendela tujuh hari dan menyertakan
`polybag_count`, `counts`, serta `latest_scanned_at`.

Contoh multipart (ganti nilai placeholder dengan pot, waktu, foto, dan nama
kelas dari model yang digunakan):

```text
POST /api/ripeness-scans
Authorization: Bearer <sanctum-token>
Content-Type: multipart/form-data

polybag_id=5
counts={"<NAMA_KELAS_DARI_MODEL>":2}
scanned_at=<waktu-ISO-8601>
image=@<foto-jpg-atau-png>
```

Respons `201` mengikuti bentuk resource berikut:

```json
{
  "message": "Pemindaian kematangan berhasil disimpan.",
  "data": {
    "id": 0,
    "polybag_id": 0,
    "polybag_code": "POT-...",
    "counts": {},
    "detections": null,
    "model_name": null,
    "image_url": null,
    "scanned_at": "..."
  }
}
```

Angka `0`, string pot, dan waktu di atas hanya penanda bentuk respons,
bukan data pemindaian.
Endpoint yang
memerlukan entitas mengembalikan 404 JSON `{"message":"Data tidak ditemukan."}`.
Autentikasi gagal 401, akses peran ditolak 403 `{"message":"Akses ditolak."}`.
Kategori yang masih direferensikan oleh diagnosis mengembalikan 409. Detail
kontrak dan error API kategori tersedia di `docs/api/kategori.md`.

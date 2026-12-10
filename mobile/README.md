# Berry Care Field App

## Menjalankan aplikasi Android

Atur `API_URL` ke alamat dasar API Laravel yang dapat dijangkau perangkat.
Untuk emulator Android lokal, gunakan `http://10.0.2.2:8000/api`. Nilai
`GOOGLE_SERVER_CLIENT_ID` harus sama dengan OAuth Web client ID yang disetel
sebagai `GOOGLE_CLIENT_ID` di konfigurasi Laravel.

```powershell
cd mobile
flutter pub get
flutter run -d <android-device-id> `
  --dart-define=API_URL=http://10.0.2.2:8000/api `
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>
```

Tombol SSO tetap ditampilkan di Android, tetapi akan memberi pesan
“SSO belum dikonfigurasi.” jika `GOOGLE_SERVER_CLIENT_ID` kosong.

## Menjalankan di Chrome

Gunakan OAuth Web client ID yang sama untuk backend dan Flutter. Tambahkan
`http://localhost` dan origin port tetap `http://localhost:7357` sebagai
Authorized JavaScript origins di Google Cloud Console. API lokal mengizinkan
origin localhost; untuk deployment, atur `CORS_ALLOWED_ORIGINS` di Laravel.

```powershell
cd mobile
flutter run -d chrome --web-hostname localhost --web-port 7357 `
  --dart-define=API_URL=http://localhost:8000/api `
  --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>
```

Tombol di Chrome dirender oleh Google Identity Services SDK dan akan menerima
ID token melalui event autentikasi sebelum dikirim ke Laravel. Jangan gunakan
`serverClientId` pada web; aplikasi memakai nilai define yang sama sebagai
OAuth `clientId` web. Lihat [panduan SSO](../docs/sso-google.md) untuk
konfigurasi Google Cloud.

## Model deteksi stroberi

Scan dapat memakai model deteksi YOLO on-device setelah model TFLite hasil
pelatihan tersedia di `assets/models/strawberry_yolo.tflite`. Tanpa file
model, foto tetap bisa dicatat melalui form temuan manual. Ikuti
[kit pelatihan](../ml/README.md) untuk menyiapkan model dan
[panduan integrasi AI](../docs/ai/yolo-strawberry.md) untuk batasan serta
cara kerja saran deteksi. Paket `ultralytics_yolo` yang dipakai berlisensi
AGPL-3.0; tinjau kewajiban lisensinya sebelum distribusi komersial.

Paket versi 0.8.2 memerlukan Android `minSdk 24`, `compileSdk 36`, dan
`targetSdk 36`. Dokumentasinya menyatakan LiteRT/TFLite adalah runtime
Android bawaan dan tidak memerlukan konfigurasi `noCompress` tambahan.

## Estimasi kematangan

Mode **Kematangan** memakai model terpisah
`assets/models/strawberry_ripeness.tflite` dengan ambang confidence 0.35.
Jika model belum tersedia, operator tetap dapat memasukkan dan mengoreksi
jumlah kelas secara manual. Bila model menghasilkan deteksi, jumlah kelas
dihitung otomatis; pratinjau menyediakan pilihan simpan atau buang hasil.
Nama kelas mengikuti metadata model terlatih;
proyek tidak mengasumsikan kelas atau dataset kematangan tertentu. Ikuti
[`ml/ripeness/README.md`](../ml/ripeness/README.md) untuk menyiapkan training
di Colab, lalu gunakan API `/api/ripeness-scans` untuk menyimpan pemindaian.

# Ringkasan implementasi backend dan dashboard Berry Care

## Audit sumber data sebelum perubahan

| Area | Sumber sebelumnya | Kekurangan |
|---|---|---|
| Dashboard | `DummyDataService`, array angka tetap, waktu contoh | Statistik dan aktivitas tidak mencerminkan database |
| Lahan & Polybag | Array pot, blok tetap A/B/C, pembacaan dan grafik contoh | Tidak dapat mengelola pot atau mencatat pembacaan nyata |
| Early Warning & Alerts | Data service dan perubahan status di Alpine.js | Penyelesaian peringatan hanya lokal browser |
| Riwayat Diagnosis AI | Diagnosis dan foto Unsplash dari service | Bukan data dari tabel `diagnoses` |
| Konfigurasi Threshold | Nilai service/session dan tanggal statis | Tidak menggunakan tabel `thresholds` |
| Seeder | `BerryCareDemoSeeder` | Menambahkan data demo ke database kerja |

## Implementasi setelah perubahan

- Dashboard dan `/api/dashboard/summary` memakai `DashboardSummaryService`.
  Statistik dihitung dari polybag, pembacaan, alert, diagnosis, climate
  readings, serta threshold database.
- Panel Early Warning berada pada halaman Lahan & Polybag; aksi selesai
  memperbarui alert di database. `/alerts` memberi redirect permanen 301.
- Pot dapat ditambah dengan nomor 1–999 dan blok dinamis, diubah, dinonaktifkan,
  dan dihapus hanya tanpa riwayat. Endpoint `GET /api/blocks` memberikan blok
  unik beserta jumlah pot. API polybag menerima `code` lama atau `number`
  baru, dan respons pembuatan memuat ulang default `is_active`.
- Form web untuk pembacaan sensor dan iklim memakai `ThresholdEvaluator`;
  peringatan dibuat atau diselesaikan berdasarkan pembacaan yang disimpan.
- Riwayat diagnosis dan ambang batas dibaca dari database. Foto diagnosis
  memakai host request saat membentuk URL, bukan host statis `APP_URL`.
- `DummyDataService`, view alerts terpisah, dan `BerryCareDemoSeeder` dihapus.
  Threshold bawaan tetap dibuat oleh migrasi domain, sementara `DatabaseSeeder`
  tetap hanya menjalankan seeder admin.

## Data yang dahulu dibuat seeder demo

Seeder lama membuat pot `POT-01`–`POT-08` (blok A/B/C), 16 pembacaan sensor,
3 pembacaan iklim, 3 diagnosis, dan 2 alert manual. Threshold bawaan
ditanamkan oleh migrasi, bukan seeder demo. Seeder juga dapat membuat
`operator.demo@berrycare.test` hanya bila belum ada pengguna; cleanup sengaja
tidak menyentuh tabel pengguna atau token.

Perintah cleanup menarget kode pot tersebut dan awalan `POT-PM-` serta
`POT-CRUD-`, lalu memperlihatkan daftar beserta hitungan relasi. Karena
database tidak menyimpan penanda asal data, periksa dry-run untuk memastikan
pot dengan kode lama bukan data operasional sebelum memberi konfirmasi.

```powershell
php artisan app:hapus-data-demo
php artisan app:hapus-data-demo --hapus
```

Perintah kedua meminta teks persis `YA`; perintah menolak production dan
tidak pernah menghapus `users`, `personal_access_tokens`, atau `thresholds`.
Asisten tidak menjalankan perintah cleanup.

## Validasi yang dijalankan

```powershell
php artisan route:list
php artisan test
npm run build
```

Suite lulus dengan 135 tes dan 1.113 assertion. `vendor\bin\pint --test`
dijalankan pada semua file PHP yang berubah untuk pekerjaan ini dan lulus.
Pemeriksaan Pint seluruh repo masih menemukan format lama pada file PHP lain
yang tidak diubah oleh pekerjaan ini; file tersebut sengaja tidak disentuh.

Feature tests mencakup sumber data halaman, redirect lama, CRUD pot dan
normalisasi kode/blok, konflik hapus pot ber-riwayat, endpoint blocks,
pembacaan yang memicu alert, CRUD diagnosis/threshold API, serta dry-run,
konfirmasi, dan penolakan production pada command cleanup.

## Kontrak API tambahan

- `GET /api/blocks` (authenticated): `data` berisi `block` dan
  `polybags_count`.
- `POST /api/polybags` menerima `number` 1–999 selain `code` yang sudah ada.
- Penghapusan polybag yang sudah mempunyai pembacaan atau diagnosis
  mengembalikan HTTP 409; kontrak endpoint API yang sudah dipakai aplikasi
  mobile selain perilaku konflik tersebut tetap dipertahankan.

## Keterbatasan yang disengaja

- Belum ada koneksi perangkat sensor IoT atau inferensi model AI; pembacaan
  dan hasil diagnosis tetap datang dari endpoint atau input manual yang
  tersedia.
- Identifikasi data lama menggunakan kode dan nilai/timestamp tertentu karena
  baris lama tidak mempunyai penanda bahwa ia dibuat oleh seeder. Perintah
  karena itu dry-run secara default dan membutuhkan konfirmasi eksplisit.
- Akun demo yang mungkin pernah dibuat oleh seeder lama tidak dibersihkan,
  sesuai perlindungan tabel `users` dan `personal_access_tokens`.

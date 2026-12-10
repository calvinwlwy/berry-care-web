# Estimasi kematangan stroberi

Fitur kematangan adalah alur terpisah dari saran deteksi penyakit. Model
tidak menyatakan diagnosis final; hasil deteksi dan jumlah kelas ditampilkan
setelah inferensi. Pengguna memilih menyimpan ke riwayat atau membuang hasil
sementara.

```mermaid
flowchart LR
    A[Foto tanaman] --> B[Deteksi LiteRT di perangkat]
    B --> C[Aplikasi menghitung jumlah kelas]
    C --> D{Simpan riwayat?}
    D -->|Ya| E[POST /api/ripeness-scans]
    D -->|Hapus| G[Buang hasil sementara]
    E --> F[Riwayat dan ringkasan]
```

## Dataset dan kelas

Dataset kematangan belum dipilih atau diverifikasi. Isi workspace, project,
dan versi pada notebook dari sumber yang benar-benar akan digunakan. Sebelum
pelatihan, periksa lisensi, kutipan/atribusi, izin penggunaan, cakupan kondisi
foto, kualitas kotak anotasi, serta nama kelas pada halaman sumber. Jangan
menganggap kelas placeholder pada `ml/ripeness/data.yaml.example` sebagai
label dataset.

Model yang disimpan bersama aplikasi harus membawa metadata nama kelas.
Pemindaian menyimpan nama kelas aktual sebagai `counts` dan metadata kotak
opsional; tidak ada pemetaan warna/tingkat kematangan yang diasumsikan
sebelum dataset dan labelnya diverifikasi.

## Pelatihan dan ekspor

1. Ikuti [`ml/ripeness/README.md`](../../ml/ripeness/README.md) dan jalankan
   [`train_colab.ipynb`](../../ml/ripeness/train_colab.ipynb) dengan runtime
   GPU. Simpan `ROBOFLOW_API_KEY` di Colab Secrets.
2. Gunakan checkpoint di Drive untuk melanjutkan pelatihan. Tinjau metrik,
   confusion matrix, metadata kelas, dan inferensi contoh yang benar-benar
   dihasilkan notebook.
3. Perintah ekspor yang disiapkan sesuai dokumentasi
   `ultralytics_yolo 0.8.2` adalah:

   ```python
   model.export(format='litert', nms=None, imgsz=640)
   ```

4. Salin hasil TFLite ke
   `mobile/assets/models/strawberry_ripeness.tflite`. Aplikasi memakai
   threshold confidence 0.35 dan IoU 0.45 untuk mode ini; ini bukan metrik
   model.

| Metrik validasi (isi dari hasil Colab) | Hasil |
|---|---|
| mAP50 | — |
| mAP50-95 | — |
| Precision per kelas | — |
| Recall per kelas | — |
| Confusion matrix | — |

## Penyimpanan dan tampilan

`POST /api/ripeness-scans` menyimpan pot, pengguna, foto, waktu, jumlah per
kelas, serta metadata model/deteksi opsional. `GET /api/ripeness-scans`
menyediakan daftar berpaginasi dan filter pot. Ringkasan dashboard
menjumlahkan pemindaian terakhir tiap pot aktif dalam jendela tujuh hari;
riwayat pot menampilkan pemindaian terbaru. Pemindaian yang sudah tersimpan
mencegah pot dihapus, tetapi pot dapat dinonaktifkan.

Foto wajib JPG/PNG, maksimal 5 MB. `counts` adalah objek JSON dengan nama
kelas sebagai kunci dan jumlah bilangan bulat non-negatif sebagai nilai.
Model yang menemukan objek mengisi jumlah otomatis dari kotak deteksi dan
aplikasi menghitung jumlah secara otomatis. Pengguna dapat menyimpan hasil
atau membuangnya tanpa membuat riwayat. Jika tidak ada objek terdeteksi,
`counts` dan `detections` kosong dapat disimpan agar hasil nihil tercatat.
Input jumlah manual hanya menjadi fallback saat model tidak tersedia. Untuk
multipart, kirim `counts` dan `detections` sebagai string JSON.

## Batasan dan verifikasi

- Belum ada model kematangan yang dilatih atau file TFLite di repository.
- Nama kelas, kualitas anotasi, lisensi dataset, hasil ekspor, dan metrik
  belum dapat dipastikan sebelum dataset nyata dipilih dan notebook
  dijalankan.
- Data validasi dari dataset tidak mewakili otomatis kondisi kebun dan
  pencahayaan lapangan.
- Model hanya menghasilkan estimasi, bukan kepastian kondisi kebun. Simpan
  foto lapangan berizin dan evaluasi ulang sebelum
  mengandalkan hasil untuk keputusan operasional.
- Belum diuji pada perangkat fisik; ketersediaan model dan performa
  inferensi perangkat nyata masih perlu diverifikasi.

# Deteksi stroberi dengan YOLO on-device

Scan menjalankan model LiteRT/TFLite lokal bila file model tersedia. Keluaran
model tetap merupakan saran, bukan diagnosis final. Pada pemindaian penyakit,
hasil yang dipetakan aplikasi ditampilkan untuk ditinjau sebelum pengguna
memilih menyimpan atau membuangnya.

```mermaid
flowchart LR
    A[Foto tanaman] --> B[Deteksi YOLO di perangkat]
    B --> C[Aplikasi memetakan hasil model]
    C --> D{Simpan riwayat?}
    D -->|Ya| E[POST /api/diagnoses]
    D -->|Hapus| F[Buang hasil sementara]
    E --> G[Riwayat diagnosis]
```

## Dataset acuan

Sumber: [Strawberry Disease Detection Dataset di Roboflow
Universe](https://universe.roboflow.com/strawberry-disease/strawberry-disease-detection-dataset).
Notebook memakai ekspor YOLO object detection berupa kotak pembatas, bukan
segmentasi. Kelas yang diminta:

| Nama kelas dataset | Label Indonesia | Jenis | Tingkat awal |
|---|---|---|---|
| Angular Leafspot | Bercak Daun Bersudut | leaf | watch |
| Anthracnose Fruit Rot | Busuk Buah Antraknosa | fruit | action |
| Blossom Blight | Hawar Bunga | fruit | action |
| Gray Mold | Kapang Kelabu (Botrytis) | fruit | action |
| Leaf Spot | Bercak Daun | leaf | watch |
| Powdery Mildew Fruit | Embun Tepung pada Buah | fruit | watch |
| Powdery Mildew Leaf | Embun Tepung pada Daun | leaf | watch |

Terjemahan dan pemetaan tingkat keparahan adalah nilai awal, bukan penilaian
agronomis yang telah disahkan; verifikasi dengan literatur atau agronom.
Periksa lisensi dataset serta kewajiban kutipan pada halaman Roboflow dan
cantumkan informasi sebenarnya di laporan pelatihan.

## Pelatihan dan ekspor

Ikuti [kit Colab](../../ml/README.md). Notebook melatih `yolo26n.pt` pada
`imgsz=640`, menjalankan validasi dan inferensi contoh, lalu memakai perintah
ekspor yang didokumentasikan oleh `ultralytics_yolo` 0.8.2:

```python
YOLO("yolo26n.pt").export(format="litert", nms=None, imgsz=640)
```

Ekspor yang memakai model hasil pelatihan dijalankan dari notebook (bukan
checkpoint generik di atas). Periksa bahwa metadata memuat nama kelas dari
dataset, kemudian tempatkan file sebagai
`mobile/assets/models/strawberry_yolo.tflite`. Kelas yang tidak ada di label
map ditampilkan memakai nama model apa adanya dan tingkat `watch`.

Paket Flutter `ultralytics_yolo` versi 0.8.2 memiliki lisensi **AGPL-3.0**
(berdasarkan berkas LICENSE paket yang terpasang). README paket juga
menyebut opsi lisensi Enterprise untuk penggunaan komersial. Tinjau kewajiban
lisensi paket, model, dan dataset sebelum distribusi atau penggunaan
komersial.

## Alur mobile dan metadata API

Foto diputar mengikuti EXIF, diubah menjadi JPEG, dibatasi sisi terpanjang
maksimal 1600 piksel dan dikompresi agar tidak melebihi 5 MB. Model dimuat
saat pertama kali foto dipilih. Confidence minimum 0.70 dan IoU 0.45
digunakan untuk inferensi/NMS; maksimal 20 deteksi diteruskan ke API.
Pratinjau menghitung ulang letak kotak untuk `BoxFit.contain`.
Jika tidak ada deteksi yang lolos, aplikasi menampilkan `Sehat / Tidak
Terdeteksi Penyakit` dengan tingkat normal dan tanpa confidence diagnosis.
Bila deteksi ditemukan, label dari deteksi tertinggi, jenis, tingkat tertinggi,
confidence, dan ringkasan catatan diisi otomatis. Pengguna dapat menyimpan
hasil tersebut ke riwayat atau membuangnya. Form Temuan Lapangan tidak dibuka
untuk hasil AI.
Paket `ultralytics_yolo` menyediakan implementasi native Android dan iOS,
bukan web. Saat aplikasi dibuka di Chrome atau platform desktop, deteksi
dinonaktifkan dan pengguna diarahkan ke input temuan manual.

Form manual tetap tersedia bila model tidak tersedia atau operator memilih
jalur input manual. Jika hasil AI disimpan, `POST /api/diagnoses` menerima confidence utama (0–100),
`detections` sebagai JSON berisi label kelas asli, confidence, dan empat
koordinat ternormalisasi, serta `model_name`. Metadata ini nullable/opsional
agar temuan manual tetap bekerja.

## Metrik untuk diisi dari Colab

Jangan mengisi tabel ini sebelum menjalankan pelatihan dan menyimpan hasil
validasi yang sebenarnya.

| Kelas | mAP50 | mAP50-95 | Precision | Recall |
|---|---:|---:|---:|---:|
| Keseluruhan |  |  |  |  |
| Angular Leafspot |  |  |  |  |
| Anthracnose Fruit Rot |  |  |  |  |
| Blossom Blight |  |  |  |  |
| Gray Mold |  |  |  |  |
| Leaf Spot |  |  |  |  |
| Powdery Mildew Fruit |  |  |  |  |
| Powdery Mildew Leaf |  |  |  |  |

## Keterbatasan

- Dataset publik dapat berasal dari varietas, kamera, pencahayaan, dan kondisi
  berbeda dari kebun pengguna.
- Kumpulan kelas acuan tidak menyediakan kelas tanaman sehat; tidak adanya
  deteksi bukan bukti tanaman sehat.
- Metrik pada data uji dataset tidak mewakili kinerja di lapangan. Uji dan
  kumpulkan foto kebun sendiri sebelum menyimpulkan kegunaan model.
- Hasil model hanya saran. Operator wajib meninjau dan mengonfirmasi atau
  mengubah temuan sebelum menyimpan.
- Model belum dilatih atau diuji pada perangkat dalam perubahan ini.

# Kit pelatihan estimasi kematangan

Folder ini menyiapkan training model deteksi kematangan stroberi yang
terpisah dari model penyakit. Model dan nama kelas aktual belum tersedia.
Pilih sumber dataset dan periksa lisensi, atribusi, kelas, serta format
anotasinya sebelum mulai; jangan memakai contoh placeholder sebagai kelas
model.

## Melatih dan melanjutkan di Google Colab

1. Unggah `train_colab.ipynb` ke Google Colab dan pilih runtime GPU.
2. Pada panel **Secrets**, simpan API key sumber dataset sebagai
   `ROBOFLOW_API_KEY` dan izinkan notebook membacanya. Jangan tulis kunci
   tersebut pada sel atau file.
3. Isi workspace, project, dan versi dataset pada sel konfigurasi dengan
   nilai yang benar-benar dipilih. Placeholder `TODO_*` sengaja belum diisi.
4. Jalankan sel berurutan. Dataset dan checkpoint ditempatkan di Google
   Drive agar pelatihan dapat dilanjutkan setelah runtime terputus.
5. Setelah validasi dan pemeriksaan metadata berhasil, unduh file LiteRT /
   TFLite dan letakkan sebagai
   `mobile/assets/models/strawberry_ripeness.tflite`.

Notebook memakai YOLO26 nano, ukuran gambar 640, dan melanjutkan dari
`last.pt` di Drive bila checkpoint ditemukan. Dataset tidak memiliki nama
kelas baku dalam proyek ini; kelas, metrik, dan hasil inferensi hanya
ditampilkan dari dataset/model yang benar-benar dipilih dan dilatih.

`data.yaml.example` hanya templat format Ultralytics. Ganti jalur serta
placeholder kelas dengan metadata dataset nyata sebelum menjalankan
pelatihan manual.

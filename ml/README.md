# Kit pelatihan YOLO stroberi

Folder ini menyiapkan alur pelatihan; model belum dilatih dan tidak
disertakan. Sumber acuan adalah
[Strawberry Disease Detection Dataset](https://universe.roboflow.com/strawberry-disease/strawberry-disease-detection-dataset)
di Roboflow Universe dengan kelas:

1. Angular Leafspot
2. Anthracnose Fruit Rot
3. Blossom Blight
4. Gray Mold
5. Leaf Spot
6. Powdery Mildew Fruit
7. Powdery Mildew Leaf

Sebelum memakai dataset, periksa lisensi dan persyaratan atribusi/kutipan
langsung pada halaman dataset, lalu cantumkan sumber dan kutipannya di
laporan Anda. Pilih ekspor **YOLO untuk object detection** (kotak pembatas,
bukan segmentasi).

## Melatih di Google Colab

1. Buka `train_colab.ipynb` di Google Colab dan pilih runtime GPU.
2. Pada panel **Secrets** Colab, tambahkan secret `ROBOFLOW_API_KEY` dan
   aktifkan akses notebook. Jangan tulis kunci ke sel atau file.
3. Isi `TODO_WORKSPACE`, `TODO_PROJECT`, dan `TODO_DATASET_VERSION` dari
   proyek/versi dataset yang benar-benar Anda pilih di Roboflow. Jangan
   menebak slug atau nomor versi.
4. Jalankan sel notebook dari atas secara berurutan. Unduh evaluasi,
   visualisasi confusion matrix, dan model ekspor sesudah pemeriksaan
   selesai.
5. Salin model `.tflite` hasil ekspor ke
   `mobile/assets/models/strawberry_yolo.tflite`. Jangan salin checkpoint
   `.pt` sebagai aset aplikasi.

Notebook melatih YOLO26 nano pada ukuran 640 piksel, memvalidasi metrik,
mengekspor ke LiteRT/TFLite, memeriksa metadata kelas, dan menjalankan satu
inferensi pada gambar validasi. Ambang aplikasi (confidence 0.35 dan IoU
0.45) bukan metrik model; evaluasi tetap harus dilaporkan dari hasil
Colab yang nyata.

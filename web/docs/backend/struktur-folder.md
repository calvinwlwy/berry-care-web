# Struktur folder backend

```text
web/
├── app/
│   ├── Console/Commands/            # Perintah review/cleanup data terpilih
│   ├── Http/
│   │   ├── Controllers/Api/          # Endpoint JSON: auth dan domain Berry Care
│   │   ├── Middleware/               # Security headers, admin, dan cache web
│   │   ├── Requests/                 # Validasi dan otorisasi request
│   │   └── Resources/                # Bentuk JSON resource API
│   ├── Models/                      # User dan entitas monitoring
│   ├── Policies/                    # Hak akses admin/petani per entitas
│   ├── Providers/AppServiceProvider.php
│   └── Services/                    # Evaluasi threshold dan ringkasan dashboard
├── bootstrap/app.php                # Routing, middleware, dan respons exception API
├── config/                          # Konfigurasi aplikasi
├── database/
│   ├── factories/                   # Factory model untuk pengujian
│   ├── migrations/                  # Skema additif dan threshold bawaan
│   └── seeders/                     # Seeder admin dan kategori
├── resources/
│   ├── views/                       # Dashboard Blade dan halaman manajemen
│   └── js/                          # Alpine.js dan Chart.js
├── routes/
│   ├── api.php                      # API Sanctum dan autentikasi
│   └── web.php                      # Rute dashboard Blade
└── tests/Feature/                   # Tes API, autentikasi, dan dashboard
```

Dashboard web membaca data operasional dari database. Seeder demo sudah
dihapus; threshold bawaan tetap dibuat oleh migrasi domain. Perintah
`app:hapus-data-demo` tersedia untuk meninjau dan, setelah konfirmasi
eksplisit, membersihkan data demo lama.

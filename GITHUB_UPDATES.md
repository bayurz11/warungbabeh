# Pembaruan aplikasi dari GitHub Releases

Aplikasi membaca rilis publik terbaru dari `bayurz11/warungbabeh`. Tidak memerlukan perubahan API. Repositori ini sudah publik, sehingga aplikasi dapat menggunakan GitHub Releases tanpa token.

## Yang perlu disiapkan

1. Repositori GitHub harus publik agar aplikasi dapat membaca Releases tanpa token.
2. Versi mengikuti SemVer `MAJOR.MINOR.PATCH`: `MAJOR` untuk perubahan yang tidak kompatibel, `MINOR` untuk fitur baru yang kompatibel, dan `PATCH` untuk perbaikan kompatibel. Tag GitHub harus `v` + versi aplikasi, misalnya `v1.1.0` untuk aplikasi `1.1.0`.
3. Angka setelah `+` adalah nomor build internal dan harus selalu naik. Jangan gunakan ulang nomor ini, khususnya untuk Android karena menjadi `versionCode`.
4. Unggah APK Android universal dan installer Windows `.exe` ke aset rilis. Gunakan nama yang mudah dikenali, misalnya `WarungBabeh-1.1.0.apk` dan `WarungBabeh-Setup-x64-1.1.0.exe`.
5. Installer Windows menampilkan versi SemVer dan build number di properti berkas.
6. Installer Windows harus dibuat ulang dari folder Windows hasil build yang sama dengan versi rilis. Skrip NSIS akan menutup aplikasi lama sebelum menimpa berkasnya.

## Build

Alamat repositori sudah dikonfigurasi. Jalankan dari `apps/mobile`:

```powershell
flutter pub get
flutter build apk --release
flutter build windows --release
```

Buat GitHub Release bertag `v1.1.0`, lalu unggah APK universal dan installer Windows dengan ekstensi `.exe`. Pemeriksaan aplikasi memakai API GitHub `releases/latest`, sehingga hanya rilis stabil terbaru yang digunakan. Pengguna membuka **Pengaturan → Pembaruan Aplikasi** untuk mengecek dan memasang versi tersebut.

## Perilaku pemasangan

- Android mengunduh APK lalu membuka pemasang sistem. Pengguna perlu menyetujui izin pemasangan dari aplikasi Warung Babeh jika Android memintanya.
- Windows mengunduh installer dan membukanya. Installer memasang untuk pengguna yang sedang masuk, menutup aplikasi versi lama, lalu mengganti berkas aplikasi.
- Menu hanya mengambil rilis stabil terbaru (bukan prerelease). Repositori privat memerlukan layanan perantara tepercaya; jangan menyimpan token GitHub di dalam aplikasi.
- Jika source code ini dipindahkan ke fork, ganti nilai default `GITHUB_REPOSITORY` di `app_update_screen.dart` atau berikan `--dart-define=GITHUB_REPOSITORY=pemilik/repo` saat build.

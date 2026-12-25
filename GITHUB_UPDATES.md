# Pembaruan aplikasi dari GitHub Releases

Aplikasi membaca rilis publik terbaru dari GitHub. Tidak memerlukan perubahan API.

## Yang perlu disiapkan

1. Repositori GitHub harus publik agar aplikasi dapat membaca Releases tanpa token.
2. Versi mengikuti SemVer `MAJOR.MINOR.PATCH`: `MAJOR` untuk perubahan yang tidak kompatibel, `MINOR` untuk fitur baru yang kompatibel, dan `PATCH` untuk perbaikan kompatibel. Tag GitHub harus `v` + versi aplikasi, misalnya `v1.1.0` untuk aplikasi `1.1.0`.
3. Angka setelah `+` adalah nomor build internal dan harus selalu naik. Jangan gunakan ulang nomor ini, khususnya untuk Android karena menjadi `versionCode`.
4. Unggah APK Android universal dan installer Windows `.exe` ke aset rilis. Gunakan nama yang mudah dikenali, misalnya `WarungBabeh-1.1.0.apk` dan `WarungBabeh-Setup-x64-1.1.0.exe`.
5. Installer Windows menampilkan versi SemVer dan build number di properti berkas.
6. Installer Windows harus dibuat ulang dari folder Windows hasil build yang sama dengan versi rilis. Skrip NSIS akan menutup aplikasi lama sebelum menimpa berkasnya.

## Build

Ganti `pemilik/repo` dengan alamat repositori GitHub publik. Jalankan dari `apps/mobile`:

```powershell
flutter pub get
flutter build apk --release --dart-define=GITHUB_REPOSITORY=pemilik/repo
flutter build windows --release --dart-define=GITHUB_REPOSITORY=pemilik/repo
```

Salin APK release dan installer Windows hasil build ke sebuah GitHub Release bertag `v1.1.0`. Pengguna lalu dapat membuka **Pengaturan → Pembaruan Aplikasi** untuk mengecek dan memasang versi tersebut.

## Perilaku pemasangan

- Android mengunduh APK lalu membuka pemasang sistem. Pengguna perlu menyetujui izin pemasangan dari aplikasi Warung Babeh jika Android memintanya.
- Windows mengunduh installer dan membukanya. Installer memasang untuk pengguna yang sedang masuk, menutup aplikasi versi lama, lalu mengganti berkas aplikasi.
- Menu hanya mengambil rilis stabil terbaru (bukan prerelease). Repositori privat memerlukan layanan perantara tepercaya; jangan menyimpan token GitHub di dalam aplikasi.

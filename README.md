> Semua skrip dan berkas proyek ada di folder [Kas INF](Kas%20INF/).

# Basis Data Kas Informatika (INF209 - Final Database Engineering Project)

Basis data Oracle untuk pengelolaan kas angkatan dan kas himpunan Program Studi Informatika:
iuran per periode, denda keterlambatan, pengeluaran, riwayat bendahara, dan penyajian informasi
(saldo, tunggakan, arus kas). Seluruh data bersifat sintetis.

## Aturan bisnis
- Dua kas (angkatan dan himpunan); iuran ditetapkan per periode (bulan) untuk tiap kas.
- Jatuh tempo setiap tanggal 25 pada bulan periode; boleh membayar di muka; tidak boleh dicicil.
- Denda = Rp10.000 x CEIL(MONTHS_BETWEEN(tanggal bayar, jatuh tempo)) bila dibayar setelah jatuh tempo.
- Kas sebuah transaksi ditelusuri lewat bendahara pencatat (tabel penugasan_bendahara).
- Saldo kas = iuran + denda yang sudah dibayar - pengeluaran; saldo tidak boleh negatif.

## Versi dan dependensi
- Oracle Database: **[ISI: hasil `SELECT banner FROM v$version;`]** (membutuhkan 23ai atau lebih baru untuk `DROP TABLE IF EXISTS`).
- Editor: Visual Studio Code dengan Oracle SQL Developer Extension (atau SQL Developer / SQLcl).
- Tidak ada dependensi lain. Jangan menyimpan password atau connection string di repositori.

## Struktur folder (di dalam folder `Kas INF`)
```
00_drop.sql                  hapus objek (agar bisa dijalankan ulang)
01_ddl.sql                   7 tabel, PK, FK, CHECK, UNIQUE, index unik bersyarat
02_seed.sql                  data uji sintetis
03_views.sql                 vw_rincian_pembayaran, vw_saldo_kas, vw_tunggakan
04_queries.sql               8 business question, rincian via view, validasi V1-V4
05_dml_transaksi.sql         INSERT/UPDATE/DELETE, COMMIT, ROLLBACK, SAVEPOINT
06_view_lanjut.sql           updatable view, WITH CHECK OPTION, WITH READ ONLY, DROP VIEW
07_plsql.sql                 fungsi denda, 3 trigger, prosedur, cursor, exception handling
08_index_explain.sql         index dan EXPLAIN PLAN sebelum-sesudah
09_integritas_security.sql   uji integritas, privilege, pemulihan
run_all.sql                  menjalankan 00-09 berurutan
D08_Test_Plan.xlsx           test plan dan bukti uji (68 kasus)
erd_kas_informatika.png      ERD (7 tabel, notasi kaki gagak)
```

## Cara setup dan menjalankan ulang
1. Buat koneksi ke Oracle dengan akun Anda sendiri (skema kosong disarankan).
2. Buka folder `Kas INF`, lalu jalankan skrip dengan urutan 00 sampai 09 (atau `@run_all.sql`
   dengan SQLcl / Run Script di VS Code; perintah `@` memakai path relatif ke folder ini).
3. Pemeriksaan cepat setelah 02: jumlah baris mahasiswa, kas, penugasan_bendahara, periode_iuran,
   pembayaran, detail_pembayaran, pengeluaran adalah 11, 2, 3, 8, 15, 20, 5.
4. Hasil kunci: saldo Kas Angkatan 155000 dan Kas Himpunan 40000 (`SELECT * FROM vw_saldo_kas`).
5. Skrip 05 sampai 09 mengembalikan data ke kondisi seed (uji di-ROLLBACK atau dibersihkan).
6. Hasil BQ2 (tunggakan) bergantung tanggal eksekusi karena memakai SYSDATE.
7. Catatan keamanan: akun uji tidak punya hak CREATE ROLE, sehingga CREATE ROLE/GRANT di skrip 09
   gagal (ORA-01031 / ORA-01917). Ini dicatat apa adanya; dengan akun ber-hak penuh skrip berjalan utuh.

## Anggota dan kontribusi
| Anggota | Kontribusi |
|---|---|
| Andre Hidayatullah Putra | Implementasi dan pengujian: DDL, seed data, view, transaksi, PL/SQL, index, keamanan, test plan |
| Keisya Nezilia Moebarrak | Analisis dan desain: dokumen kebutuhan, ERD, data dictionary, portofolio query, laporan teknis |
| Bersama | Presentasi dan live demo, artikel, paket akhir |

## Publikasi
- Artikel kelompok (Medium): https://medium.com/@andrehidayatullahputra/dari-buku-kas-ke-database-oracle-merancang-sistem-kas-angkatan-dan-himpunan-informatika-23cd9cb2572a (tayang: 21 Desember 2026)
- LinkedIn Andre: **[ISI URL]**
- LinkedIn Keisya: **[ISI URL]**
- Repositori: https://github.com/AndreHidayatullah/kas-informatika-oracle

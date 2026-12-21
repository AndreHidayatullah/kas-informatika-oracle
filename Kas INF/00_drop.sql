-- =====================================================================
-- 00_drop.sql : menghapus seluruh objek proyek agar skrip bisa dijalankan ulang
-- Proyek  : Pengelolaan Kas Angkatan dan Kas Himpunan Informatika (INF209)
-- Catatan : DROP TABLE IF EXISTS membutuhkan Oracle 23ai atau lebih baru (termasuk 26ai)
-- =====================================================================

DROP TABLE IF EXISTS detail_pembayaran   CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS pembayaran          CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS pengeluaran         CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS periode_iuran       CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS penugasan_bendahara CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS kas                 CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS mahasiswa           CASCADE CONSTRAINTS PURGE;
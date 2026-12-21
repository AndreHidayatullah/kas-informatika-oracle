-- =====================================================================
-- 05_dml_transaksi.sql : DML (INSERT, UPDATE, DELETE) dan kontrol transaksi (D04, D06)
-- Jalankan SETELAH 00 - 04. Semua data uji dihapus di akhir, sehingga kondisi
-- akhir sama dengan seed (11, 2, 3, 8, 15, 20, 5 baris; saldo 155000 dan 40000).
-- Jalankan per langkah (blok yang diseleksi) dan screenshot hasilnya.
-- Pastikan semua langkah dijalankan di SATU sesi koneksi dan AUTOCOMMIT mati.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. DML
-- ---------------------------------------------------------------------

-- A0 Kondisi awal
SELECT id_kas, nama_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;       -- Angkatan 155000, Himpunan 40000

-- A1 INSERT mahasiswa baru
INSERT INTO mahasiswa (nim, nama, tanggal_masuk)
VALUES ('2024071013', 'Kartika Dewi', DATE '2026-12-01');
SELECT nim, nama, tanggal_masuk, tanggal_keluar FROM mahasiswa WHERE nim = '2024071013';

-- A2 UPDATE nama
UPDATE mahasiswa SET nama = 'Kartika Dewi Lestari' WHERE nim = '2024071013';
SELECT nim, nama FROM mahasiswa WHERE nim = '2024071013';

-- A3 INSERT pembayaran dan detail (Kas Angkatan, periode Desember, dibayar sebelum tanggal 25 sehingga denda 0)
INSERT INTO pembayaran (nim, id_penugasan, tanggal_bayar)
VALUES ('2024071013', 1, DATE '2026-12-14');
INSERT INTO detail_pembayaran (id_bayar, id_periode, denda)
SELECT b.id_bayar, p.id_periode, 0
FROM   pembayaran b, periode_iuran p
WHERE  b.nim = '2024071013'
AND    p.id_kas = 1
AND    p.bulan_periode = DATE '2026-12-01';
SELECT id_kas, nama_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;       -- Angkatan 175000 (naik 20000)

-- A4 Uji negatif: mahasiswa yang sudah punya pembayaran tidak boleh dihapus
-- Harapan: ORA-02292 (integrity constraint violated - child record found)
DELETE FROM mahasiswa WHERE nim = '2024071013';

-- A5 DELETE dengan urutan benar (anak dahulu, lalu induk)
DELETE FROM detail_pembayaran WHERE id_bayar IN (SELECT id_bayar FROM pembayaran WHERE nim = '2024071013');
DELETE FROM pembayaran WHERE nim = '2024071013';
DELETE FROM mahasiswa  WHERE nim = '2024071013';
COMMIT;
SELECT COUNT(*) AS mahasiswa_kartika FROM mahasiswa WHERE nim = '2024071013';   -- 0

-- ---------------------------------------------------------------------
-- B. Kontrol transaksi (COMMIT, ROLLBACK, SAVEPOINT) pada tabel pengeluaran
-- Indikator: jumlah baris pengeluaran dan saldo Kas Angkatan (id_kas = 1)
-- ---------------------------------------------------------------------

-- B0 Sebelum
SELECT COUNT(*) AS jumlah_pengeluaran FROM pengeluaran;                  -- 5
SELECT saldo FROM vw_saldo_kas WHERE id_kas = 1;                         -- 155000

-- B1 COMMIT: perubahan menjadi permanen
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar)
VALUES (1, DATE '2026-12-15', 'Uji transaksi COMMIT', 10000);
COMMIT;
SELECT COUNT(*) AS jumlah_pengeluaran FROM pengeluaran;                  -- 6
SELECT saldo FROM vw_saldo_kas WHERE id_kas = 1;                         -- 145000

-- B2 ROLLBACK: perubahan dibatalkan
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar)
VALUES (1, DATE '2026-12-15', 'Uji transaksi ROLLBACK', 20000);
SELECT COUNT(*) AS sebelum_rollback FROM pengeluaran;                    -- 7
SELECT saldo FROM vw_saldo_kas WHERE id_kas = 1;                         -- 125000
ROLLBACK;
SELECT COUNT(*) AS sesudah_rollback FROM pengeluaran;                    -- 6
SELECT saldo FROM vw_saldo_kas WHERE id_kas = 1;                         -- 145000

-- B3 SAVEPOINT: batalkan sebagian transaksi
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar)
VALUES (1, DATE '2026-12-15', 'Uji SAVEPOINT satu', 5000);
SAVEPOINT sp_satu;
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar)
VALUES (1, DATE '2026-12-15', 'Uji SAVEPOINT dua', 7000);
SELECT COUNT(*) AS sebelum_rollback_to FROM pengeluaran;                 -- 8
ROLLBACK TO SAVEPOINT sp_satu;
SELECT COUNT(*) AS sesudah_rollback_to FROM pengeluaran;                 -- 7
SELECT keperluan FROM pengeluaran WHERE keperluan LIKE 'Uji SAVEPOINT%'; -- hanya 'Uji SAVEPOINT satu'
COMMIT;

-- B4 Pembersihan data uji
DELETE FROM pengeluaran WHERE keperluan LIKE 'Uji %';
COMMIT;

-- ---------------------------------------------------------------------
-- C. Pemeriksaan akhir: harus kembali sama dengan seed
-- ---------------------------------------------------------------------
SELECT 'MAHASISWA' tabel, COUNT(*) jumlah FROM mahasiswa UNION ALL
SELECT 'KAS', COUNT(*) FROM kas UNION ALL
SELECT 'PENUGASAN_BENDAHARA', COUNT(*) FROM penugasan_bendahara UNION ALL
SELECT 'PERIODE_IURAN', COUNT(*) FROM periode_iuran UNION ALL
SELECT 'PEMBAYARAN', COUNT(*) FROM pembayaran UNION ALL
SELECT 'DETAIL_PEMBAYARAN', COUNT(*) FROM detail_pembayaran UNION ALL
SELECT 'PENGELUARAN', COUNT(*) FROM pengeluaran;                         -- 11, 2, 3, 8, 15, 20, 5
SELECT id_kas, nama_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;       -- 155000 dan 40000

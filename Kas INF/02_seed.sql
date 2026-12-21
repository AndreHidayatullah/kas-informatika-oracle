-- =====================================================================
-- 02_seed.sql : data sintetis (D04)
-- Jalankan SETELAH 00_drop.sql dan 01_ddl.sql (id identity dimulai dari 1).
-- Semua nama dan NIM adalah data sintetis, bukan data pribadi nyata.
-- Perhitungan denda: 10000 x CEIL(MONTHS_BETWEEN(tanggal_bayar, tanggal 25 bulan_periode)),
-- 0 jika dibayar sampai tanggal 25.
-- =====================================================================

-- MAHASISWA (11) ------------------------------------------------------
INSERT INTO mahasiswa (nim, nama, tanggal_masuk, tanggal_keluar) VALUES
 ('2024071001', 'Rani Putri',      DATE '2024-09-01', NULL),
 ('2024071002', 'Budi Santoso',    DATE '2024-09-01', NULL),
 ('2024071003', 'Dimas Aditya',    DATE '2024-09-01', NULL),
 ('2024071004', 'Salsa Amalia',    DATE '2024-09-01', NULL),
 ('2024071005', 'Citra Lestari',   DATE '2024-09-01', NULL),
 ('2024071006', 'Eko Prasetyo',    DATE '2024-09-01', NULL),
 ('2024071007', 'Fajar Nugroho',   DATE '2024-09-01', NULL),
 ('2024071008', 'Gita Maharani',   DATE '2024-09-01', NULL),
 ('2024071010', 'Hana Safitri',    DATE '2024-09-01', NULL),
 ('2024071011', 'Indra Wijaya',    DATE '2024-09-01', DATE '2026-08-31'),
 ('2024071012', 'Joko Susilo',     DATE '2024-09-01', NULL);

-- KAS (id 1 = angkatan, 2 = himpunan) ---------------------------------
INSERT INTO kas (nama_kas, jenis_kas) VALUES
 ('Kas Angkatan', 'ANGKATAN'),
 ('Kas Himpunan', 'HIMPUNAN');

-- PENUGASAN_BENDAHARA (id 1 = Dimas/angkatan, 2 = Salsa/himpunan, 3 = Eko/angkatan lama)
INSERT INTO penugasan_bendahara (nim, id_kas, tgl_mulai, tgl_selesai) VALUES
 ('2024071003', 1, DATE '2026-01-01', NULL),
 ('2024071004', 2, DATE '2026-01-01', NULL),
 ('2024071006', 1, DATE '2025-01-01', DATE '2025-12-31');

-- PERIODE_IURAN (id 1-4 = angkatan Sep-Des, id 5-8 = himpunan Sep-Des) -
INSERT INTO periode_iuran (id_kas, bulan_periode, nominal_iuran) VALUES
 (1, DATE '2026-09-01', 20000),
 (1, DATE '2026-10-01', 20000),
 (1, DATE '2026-11-01', 20000),
 (1, DATE '2026-12-01', 20000),
 (2, DATE '2026-09-01', 15000),
 (2, DATE '2026-10-01', 15000),
 (2, DATE '2026-11-01', 15000),
 (2, DATE '2026-12-01', 15000);

-- PEMBAYARAN (id 1-15) ------------------------------------------------
INSERT INTO pembayaran (nim, id_penugasan, tanggal_bayar) VALUES
 ('2024071001', 1, DATE '2026-09-10'),  -- 1  Rani, angkatan, bayar Sep + Okt (di muka)
 ('2024071002', 2, DATE '2026-10-05'),  -- 2  Budi, himpunan Sep, terlambat 1 bulan
 ('2024071001', 2, DATE '2026-10-12'),  -- 3  Rani, himpunan Okt, tepat waktu
 ('2024071005', 1, DATE '2026-09-20'),  -- 4  Citra, angkatan Sep
 ('2024071005', 1, DATE '2026-10-30'),  -- 5  Citra, angkatan Okt, terlambat 1 bulan
 ('2024071006', 1, DATE '2026-11-26'),  -- 6  Eko, angkatan Nov, terlambat 1 bulan
 ('2024071007', 1, DATE '2026-12-02'),  -- 7  Fajar, angkatan Sep + Okt, terlambat 3 dan 2 bulan
 ('2024071008', 2, DATE '2026-09-22'),  -- 8  Gita, himpunan Sep + Okt + Nov (di muka)
 ('2024071010', 1, DATE '2026-11-20'),  -- 9  Hana, angkatan Nov + Des (di muka)
 ('2024071003', 1, DATE '2026-09-05'),  -- 10 Dimas, angkatan Sep
 ('2024071004', 2, DATE '2026-09-08'),  -- 11 Salsa, himpunan Sep
 ('2024071002', 1, DATE '2026-09-12'),  -- 12 Budi, angkatan Sep
 ('2024071001', 1, DATE '2026-11-10'),  -- 13 Rani, angkatan Nov
 ('2024071001', 2, DATE '2026-11-15'),  -- 14 Rani, himpunan Nov
 ('2024071002', 2, DATE '2026-11-28');  -- 15 Budi, himpunan Okt, terlambat 2 bulan

-- DETAIL_PEMBAYARAN (id_bayar, id_periode, denda) ---------------------
INSERT INTO detail_pembayaran (id_bayar, id_periode, denda) VALUES
 (1, 1, 0), (1, 2, 0),
 (2, 5, 10000),
 (3, 6, 0),
 (4, 1, 0),
 (5, 2, 10000),
 (6, 3, 10000),
 (7, 1, 30000), (7, 2, 20000),
 (8, 5, 0), (8, 6, 0), (8, 7, 0),
 (9, 3, 0), (9, 4, 0),
 (10, 1, 0),
 (11, 5, 0),
 (12, 1, 0),
 (13, 3, 0),
 (14, 7, 0),
 (15, 6, 20000);

-- PENGELUARAN (urut tanggal; saldo kas tidak pernah negatif) -----------
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar) VALUES
 (1, DATE '2026-09-30', 'Konsumsi rapat angkatan',         70000),
 (2, DATE '2026-10-20', 'Hadiah lomba internal',           50000),
 (1, DATE '2026-10-31', 'Cetak spanduk dies natalis',      40000),
 (2, DATE '2026-11-18', 'Sewa sound system seminar',       60000),
 (1, DATE '2026-11-30', 'Fotokopi materi orientasi',       45000);

COMMIT;

-- Pemeriksaan jumlah baris: 11, 2, 3, 8, 15, 20, 5
SELECT 'MAHASISWA' tabel, COUNT(*) jumlah FROM mahasiswa UNION ALL
SELECT 'KAS', COUNT(*) FROM kas UNION ALL
SELECT 'PENUGASAN_BENDAHARA', COUNT(*) FROM penugasan_bendahara UNION ALL
SELECT 'PERIODE_IURAN', COUNT(*) FROM periode_iuran UNION ALL
SELECT 'PEMBAYARAN', COUNT(*) FROM pembayaran UNION ALL
SELECT 'DETAIL_PEMBAYARAN', COUNT(*) FROM detail_pembayaran UNION ALL
SELECT 'PENGELUARAN', COUNT(*) FROM pengeluaran;

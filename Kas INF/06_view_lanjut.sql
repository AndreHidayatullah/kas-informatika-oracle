-- =====================================================================
-- 06_view_lanjut.sql : simple/join/aggregate VIEW, updatable VIEW,
--                      WITH CHECK OPTION, WITH READ ONLY, DROP VIEW (D06)
-- Jalankan SETELAH 00 - 05. Semua uji DML di-ROLLBACK, jadi data tidak berubah.
-- Jalankan per blok dan screenshot hasilnya (termasuk pesan error yang diharapkan).
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. Jenis view
-- ---------------------------------------------------------------------
-- A1 SIMPLE VIEW (satu tabel, ada filter) dengan WITH CHECK OPTION
CREATE OR REPLACE VIEW vw_mahasiswa_aktif AS
SELECT nim, nama, tanggal_masuk, tanggal_keluar
FROM   mahasiswa
WHERE  tanggal_keluar IS NULL
WITH CHECK OPTION;

SELECT * FROM vw_mahasiswa_aktif ORDER BY nim;       -- 10 baris (Indra yang sudah keluar tidak tampil)

-- A2 JOIN VIEW (sudah dibuat di 03_views.sql): rincian pembayaran
SELECT id_bayar, nama_mahasiswa, nama_kas, bulan_periode, denda, total_dibayar
FROM   vw_rincian_pembayaran
WHERE  ROWNUM <= 5;

-- A3 AGGREGATE VIEW (sudah dibuat di 03_views.sql): saldo per kas
SELECT * FROM vw_saldo_kas ORDER BY id_kas;           -- 155000 dan 40000

-- ---------------------------------------------------------------------
-- B. Updatable VIEW: perubahan lewat view mengubah tabel dasar
-- ---------------------------------------------------------------------
-- B1 UPDATE lewat view (valid)
SELECT nim, nama FROM mahasiswa WHERE nim = '2024071012';                -- Joko Susilo
UPDATE vw_mahasiswa_aktif SET nama = 'Joko Susilo (uji view)' WHERE nim = '2024071012';
SELECT nim, nama FROM mahasiswa WHERE nim = '2024071012';                -- nama berubah di tabel dasar
ROLLBACK;
SELECT nim, nama FROM mahasiswa WHERE nim = '2024071012';                -- kembali Joko Susilo

-- B2 INSERT lewat view (valid)
INSERT INTO vw_mahasiswa_aktif (nim, nama, tanggal_masuk)
VALUES ('2024071014', 'Uji View', DATE '2026-12-01');
SELECT nim, nama FROM mahasiswa WHERE nim = '2024071014';                -- 1 baris di tabel dasar
ROLLBACK;
SELECT COUNT(*) AS jumlah FROM mahasiswa WHERE nim = '2024071014';       -- 0

-- ---------------------------------------------------------------------
-- C. WITH CHECK OPTION: perubahan yang membuat baris keluar dari view ditolak
-- ---------------------------------------------------------------------
-- C1 INSERT baris yang tidak memenuhi filter view (tanggal_keluar terisi)
-- Harapan: ORA-01402 (view WITH CHECK OPTION where-clause violation)
INSERT INTO vw_mahasiswa_aktif (nim, nama, tanggal_masuk, tanggal_keluar)
VALUES ('2024071015', 'Uji Check', DATE '2026-12-01', DATE '2026-12-10');

-- C2 UPDATE yang membuat baris tidak lagi memenuhi filter view
-- Harapan: ORA-01402
UPDATE vw_mahasiswa_aktif SET tanggal_keluar = DATE '2026-12-10' WHERE nim = '2024071012';

-- C3 Pembanding: view yang sama TANPA WITH CHECK OPTION menerima perubahan tersebut
CREATE OR REPLACE VIEW vw_mhs_aktif_tanpa_check AS
SELECT nim, nama, tanggal_masuk, tanggal_keluar
FROM   mahasiswa
WHERE  tanggal_keluar IS NULL;

UPDATE vw_mhs_aktif_tanpa_check SET tanggal_keluar = DATE '2026-12-10' WHERE nim = '2024071012';   -- 1 row updated
SELECT COUNT(*) AS jumlah_di_view FROM vw_mhs_aktif_tanpa_check;         -- 9 (Joko hilang dari view)
ROLLBACK;
SELECT COUNT(*) AS jumlah_di_view FROM vw_mhs_aktif_tanpa_check;         -- 10

-- ---------------------------------------------------------------------
-- D. WITH READ ONLY: view tidak boleh diubah
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_kas_ro AS
SELECT id_kas, nama_kas, jenis_kas
FROM   kas
WITH READ ONLY;

SELECT * FROM vw_kas_ro ORDER BY id_kas;
-- Harapan: ORA-42399 (cannot perform a DML operation on a read-only view)
UPDATE vw_kas_ro SET nama_kas = 'Kas Uji' WHERE id_kas = 1;

-- ---------------------------------------------------------------------
-- E. View agregat tidak dapat diubah (tidak updatable)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_jumlah_bayar_mhs AS
SELECT nim, COUNT(*) AS jumlah_pembayaran
FROM   pembayaran
GROUP  BY nim;

SELECT * FROM vw_jumlah_bayar_mhs ORDER BY nim;
-- Harapan: ditolak, ORA-01732 (data manipulation operation not legal on this view)
UPDATE vw_jumlah_bayar_mhs SET jumlah_pembayaran = 99 WHERE nim = '2024071001';

-- ---------------------------------------------------------------------
-- F. DROP VIEW
-- ---------------------------------------------------------------------
SELECT view_name FROM user_views ORDER BY view_name;                     -- 7 view
DROP VIEW vw_jumlah_bayar_mhs;
DROP VIEW vw_kas_ro;
DROP VIEW vw_mhs_aktif_tanpa_check;
SELECT view_name FROM user_views ORDER BY view_name;                     -- 4 view: vw_mahasiswa_aktif, vw_rincian_pembayaran, vw_saldo_kas, vw_tunggakan

-- Pemeriksaan akhir: data tidak berubah
SELECT COUNT(*) AS jumlah_mahasiswa FROM mahasiswa;                      -- 11
SELECT id_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;                 -- 155000 dan 40000
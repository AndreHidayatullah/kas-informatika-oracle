-- =====================================================================
-- 08_index_explain.sql : index dan perbandingan execution plan sebelum-sesudah (D07)
-- Jalankan SETELAH 00 - 07. Tabel proyek hanya berisi belasan baris, sehingga optimizer
-- tidak butuh index. Karena itu perbandingan plan memakai tabel uji UJI_BAYAR (100.000 baris)
-- yang dibuat lalu dihapus. Index pada FK tabel proyek dibuat sebagai praktik desain.
-- Jalankan per blok dan screenshot plan "SEBELUM" dan "SESUDAH".
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A. Tabel uji bervolume besar
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS uji_bayar PURGE;

CREATE TABLE uji_bayar AS
SELECT LEVEL                              AS id_uji,
       MOD(LEVEL, 500) + 1                AS id_mhs,
       DATE '2026-01-01' + MOD(LEVEL, 330) AS tanggal,
       20000                              AS nominal
FROM   dual
CONNECT BY LEVEL <= 100000;

BEGIN DBMS_STATS.GATHER_TABLE_STATS(USER, 'UJI_BAYAR'); END;
/
SELECT COUNT(*) AS jumlah_baris FROM uji_bayar;                          -- 100000

-- ---------------------------------------------------------------------
-- B. SEBELUM optimasi (belum ada index): harapan TABLE ACCESS FULL
-- ---------------------------------------------------------------------
EXPLAIN PLAN FOR
SELECT COUNT(*) AS jumlah, SUM(nominal) AS total
FROM   uji_bayar
WHERE  id_mhs = 123 AND tanggal >= DATE '2026-06-01';
SELECT PLAN_TABLE_OUTPUT FROM TABLE(DBMS_XPLAN.DISPLAY);

-- ---------------------------------------------------------------------
-- C. Optimasi 1: index satu kolom pada id_mhs: harapan INDEX RANGE SCAN (atau mirip)
-- ---------------------------------------------------------------------
CREATE INDEX idx_uji_mhs ON uji_bayar (id_mhs);
BEGIN DBMS_STATS.GATHER_TABLE_STATS(USER, 'UJI_BAYAR'); END;
/
EXPLAIN PLAN FOR
SELECT COUNT(*) AS jumlah, SUM(nominal) AS total
FROM   uji_bayar
WHERE  id_mhs = 123 AND tanggal >= DATE '2026-06-01';
SELECT PLAN_TABLE_OUTPUT FROM TABLE(DBMS_XPLAN.DISPLAY);

-- ---------------------------------------------------------------------
-- D. Optimasi 2: index gabungan (id_mhs, tanggal) mendukung filter dan urutan sekaligus
-- ---------------------------------------------------------------------
CREATE INDEX idx_uji_mhs_tgl ON uji_bayar (id_mhs, tanggal);
BEGIN DBMS_STATS.GATHER_TABLE_STATS(USER, 'UJI_BAYAR'); END;
/
EXPLAIN PLAN FOR
SELECT COUNT(*) AS jumlah, SUM(nominal) AS total
FROM   uji_bayar
WHERE  id_mhs = 123 AND tanggal >= DATE '2026-06-01';
SELECT PLAN_TABLE_OUTPUT FROM TABLE(DBMS_XPLAN.DISPLAY);

-- Hasil query sama sebelum dan sesudah optimasi (validasi): hanya cara aksesnya yang berubah
SELECT COUNT(*) AS jumlah, SUM(nominal) AS total
FROM   uji_bayar
WHERE  id_mhs = 123 AND tanggal >= DATE '2026-06-01';

-- ---------------------------------------------------------------------
-- E. Index pada foreign key tabel proyek (Oracle tidak membuat index FK otomatis)
--    id_bayar pada detail_pembayaran dan id_kas pada periode_iuran/penugasan sudah
--    tercakup UNIQUE composite yang diawali kolom tersebut.
-- ---------------------------------------------------------------------
CREATE INDEX idx_bayar_nim         ON pembayaran (nim);
CREATE INDEX idx_bayar_penugasan   ON pembayaran (id_penugasan);
CREATE INDEX idx_detail_periode    ON detail_pembayaran (id_periode);
CREATE INDEX idx_keluar_penugasan  ON pengeluaran (id_penugasan);
CREATE INDEX idx_penugasan_kas     ON penugasan_bendahara (id_kas);

SELECT table_name, index_name, column_name
FROM   user_ind_columns
WHERE  table_name IN ('PEMBAYARAN', 'DETAIL_PEMBAYARAN', 'PENGELUARAN', 'PENUGASAN_BENDAHARA')
ORDER  BY table_name, index_name, column_position;

-- Plan query bisnis pada tabel proyek (data kecil, optimizer boleh tetap memakai full scan)
EXPLAIN PLAN FOR
SELECT m.nim, m.nama, SUM(d.denda) AS total_denda
FROM   mahasiswa m
JOIN   pembayaran b        ON b.nim = m.nim
JOIN   detail_pembayaran d ON d.id_bayar = b.id_bayar
GROUP  BY m.nim, m.nama
HAVING SUM(d.denda) > 30000;
SELECT PLAN_TABLE_OUTPUT FROM TABLE(DBMS_XPLAN.DISPLAY);

-- ---------------------------------------------------------------------
-- F. Pembersihan tabel uji (index tabel proyek tetap dipertahankan)
-- ---------------------------------------------------------------------
DROP TABLE uji_bayar PURGE;
SELECT table_name FROM user_tables ORDER BY table_name;                  -- kembali 7 tabel

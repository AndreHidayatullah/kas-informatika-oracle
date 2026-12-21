-- =====================================================================
-- 03_views.sql : VIEW untuk penyajian informasi (Week 15 dan D06)
-- Kas pada transaksi ditelusuri lewat PENUGASAN_BENDAHARA (3NF, Opsi A).
-- =====================================================================

-- 1. Rincian pembayaran: satu baris per periode yang dibayar
CREATE OR REPLACE VIEW vw_rincian_pembayaran AS
SELECT b.id_bayar,
       b.tanggal_bayar,
       m.nim,
       m.nama                         AS nama_mahasiswa,
       k.nama_kas,
       p.bulan_periode,
       p.bulan_periode + 24           AS jatuh_tempo,
       p.nominal_iuran,
       d.denda,
       p.nominal_iuran + d.denda      AS total_dibayar,
       bd.nama                        AS nama_bendahara
FROM   detail_pembayaran d
JOIN   pembayaran          b  ON b.id_bayar     = d.id_bayar
JOIN   mahasiswa           m  ON m.nim          = b.nim
JOIN   periode_iuran       p  ON p.id_periode   = d.id_periode
JOIN   penugasan_bendahara pn ON pn.id_penugasan = b.id_penugasan
JOIN   kas                 k  ON k.id_kas       = pn.id_kas
JOIN   mahasiswa           bd ON bd.nim         = pn.nim;

-- 2. Saldo tiap kas = iuran + denda - pengeluaran
-- (ditulis dengan subquery, tanpa WITH, agar tidak terpotong oleh pemisah perintah di VS Code)
CREATE OR REPLACE VIEW vw_saldo_kas AS
SELECT k.id_kas,
       k.nama_kas,
       NVL(m.total_iuran, 0)  AS total_iuran,
       NVL(m.total_denda, 0)  AS total_denda,
       NVL(o.total_keluar, 0) AS total_pengeluaran,
       NVL(m.total_iuran, 0) + NVL(m.total_denda, 0) - NVL(o.total_keluar, 0) AS saldo
FROM   kas k
LEFT   JOIN (SELECT pn.id_kas,
                    SUM(p.nominal_iuran) AS total_iuran,
                    SUM(d.denda)         AS total_denda
             FROM   detail_pembayaran d
             JOIN   pembayaran          b  ON b.id_bayar      = d.id_bayar
             JOIN   penugasan_bendahara pn ON pn.id_penugasan = b.id_penugasan
             JOIN   periode_iuran       p  ON p.id_periode    = d.id_periode
             GROUP  BY pn.id_kas) m ON m.id_kas = k.id_kas
LEFT   JOIN (SELECT pn.id_kas,
                    SUM(x.nominal_keluar) AS total_keluar
             FROM   pengeluaran x
             JOIN   penugasan_bendahara pn ON pn.id_penugasan = x.id_penugasan
             GROUP  BY pn.id_kas) o ON o.id_kas = k.id_kas;

-- 3. Tunggakan berjalan: mahasiswa aktif yang belum membayar periode yang sudah lewat jatuh tempo
CREATE OR REPLACE VIEW vw_tunggakan AS
SELECT m.nim,
       m.nama                          AS nama_mahasiswa,
       k.nama_kas,
       p.bulan_periode,
       p.bulan_periode + 24            AS jatuh_tempo,
       p.nominal_iuran,
       CEIL(MONTHS_BETWEEN(TRUNC(SYSDATE), p.bulan_periode + 24))        AS bulan_terlambat,
       10000 * CEIL(MONTHS_BETWEEN(TRUNC(SYSDATE), p.bulan_periode + 24)) AS denda_berjalan
FROM   mahasiswa m
CROSS  JOIN periode_iuran p
JOIN   kas k ON k.id_kas = p.id_kas
WHERE  p.bulan_periode + 24 < TRUNC(SYSDATE)
AND    m.tanggal_masuk <= LAST_DAY(p.bulan_periode)
AND    (m.tanggal_keluar IS NULL OR m.tanggal_keluar >= p.bulan_periode)
AND    NOT EXISTS (
         SELECT 1
         FROM   detail_pembayaran d
         JOIN   pembayaran b ON b.id_bayar = d.id_bayar
         WHERE  b.nim = m.nim
         AND    d.id_periode = p.id_periode
       );

SELECT view_name FROM user_views ORDER BY view_name;
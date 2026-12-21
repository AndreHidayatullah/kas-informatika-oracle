-- =====================================================================
-- 04_queries.sql : portofolio query (D05) dan validasi (Week 15)
-- Jalankan setelah 00 - 03. Jalankan tiap query satu per satu (Run Statement)
-- agar hasilnya bisa di-screenshot per nomor.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Q1 (BQ1) Berapa saldo saat ini untuk tiap kas?   [VIEW + JOIN + agregasi]
-- Hasil yang diharapkan: Kas Angkatan 155000, Kas Himpunan 40000
-- ---------------------------------------------------------------------
SELECT * FROM vw_saldo_kas ORDER BY id_kas;

-- ---------------------------------------------------------------------
-- Q2 (BQ2) Siapa yang menunggak per kas, berapa bulan, berapa total tunggakan dan denda berjalan?
-- [VIEW + GROUP BY]
-- ---------------------------------------------------------------------
SELECT nim,
       nama_mahasiswa,
       nama_kas,
       COUNT(*)                                AS jumlah_bulan_menunggak,
       SUM(nominal_iuran)                      AS total_iuran_tertunggak,
       SUM(denda_berjalan)                     AS total_denda_berjalan,
       SUM(nominal_iuran + denda_berjalan)     AS total_tagihan
FROM   vw_tunggakan
GROUP  BY nim, nama_mahasiswa, nama_kas
ORDER  BY total_tagihan DESC, nim;

-- ---------------------------------------------------------------------
-- Q3 (BQ3) Mahasiswa mana yang total denda terbayarnya lebih dari Rp30.000?   [JOIN + GROUP BY + HAVING]
-- Hasil yang diharapkan: Fajar Nugroho (50000)
-- ---------------------------------------------------------------------
SELECT m.nim,
       m.nama,
       SUM(d.denda) AS total_denda
FROM   mahasiswa m
JOIN   pembayaran b         ON b.nim = m.nim
JOIN   detail_pembayaran d  ON d.id_bayar = b.id_bayar
GROUP  BY m.nim, m.nama
HAVING SUM(d.denda) > 30000
ORDER  BY total_denda DESC;

-- ---------------------------------------------------------------------
-- Q4 (BQ4) Total pemasukan dan pengeluaran tiap kas tiap bulan.   [JOIN + UNION ALL + GROUP BY]
-- ---------------------------------------------------------------------
SELECT k.nama_kas,
       t.bulan,
       SUM(t.pemasukan)   AS pemasukan,
       SUM(t.pengeluaran) AS pengeluaran
FROM (
    SELECT pn.id_kas,
           TO_CHAR(b.tanggal_bayar, 'YYYY-MM') AS bulan,
           p.nominal_iuran + d.denda           AS pemasukan,
           0                                   AS pengeluaran
    FROM   detail_pembayaran d
    JOIN   pembayaran          b  ON b.id_bayar       = d.id_bayar
    JOIN   penugasan_bendahara pn ON pn.id_penugasan  = b.id_penugasan
    JOIN   periode_iuran       p  ON p.id_periode     = d.id_periode
    UNION ALL
    SELECT pn.id_kas,
           TO_CHAR(x.tanggal_pengeluaran, 'YYYY-MM'),
           0,
           x.nominal_keluar
    FROM   pengeluaran x
    JOIN   penugasan_bendahara pn ON pn.id_penugasan = x.id_penugasan
) t
JOIN kas k ON k.id_kas = t.id_kas
GROUP  BY k.nama_kas, t.bulan
ORDER  BY k.nama_kas, t.bulan;

-- ---------------------------------------------------------------------
-- Q5 (BQ5) Siapa yang membayar di muka dan sampai periode berapa?   [JOIN + GROUP BY + MAX]
-- Di muka = periode yang dibayar lebih akhir daripada bulan saat membayar.
-- Hasil yang diharapkan: Rani (Okt), Gita (Nov), Hana (Des)
-- ---------------------------------------------------------------------
SELECT m.nim,
       m.nama,
       k.nama_kas,
       COUNT(*)                                  AS jumlah_periode_di_muka,
       TO_CHAR(MAX(p.bulan_periode), 'YYYY-MM')  AS sampai_periode
FROM   detail_pembayaran d
JOIN   pembayaran          b  ON b.id_bayar      = d.id_bayar
JOIN   mahasiswa           m  ON m.nim           = b.nim
JOIN   periode_iuran       p  ON p.id_periode    = d.id_periode
JOIN   kas                 k  ON k.id_kas        = p.id_kas
WHERE  p.bulan_periode > TRUNC(b.tanggal_bayar, 'MM')
GROUP  BY m.nim, m.nama, k.nama_kas
ORDER  BY m.nim, k.nama_kas;

-- ---------------------------------------------------------------------
-- Q6 (BQ6) Pengeluaran terbesar pada tiap kas.   [JOIN + subquery berkorelasi]
-- Hasil yang diharapkan: Angkatan 70000 (konsumsi rapat), Himpunan 60000 (sound system)
-- ---------------------------------------------------------------------
SELECT k.nama_kas,
       x.tanggal_pengeluaran,
       x.keperluan,
       x.nominal_keluar
FROM   pengeluaran x
JOIN   penugasan_bendahara pn ON pn.id_penugasan = x.id_penugasan
JOIN   kas k                  ON k.id_kas = pn.id_kas
WHERE  x.nominal_keluar = (
         SELECT MAX(x2.nominal_keluar)
         FROM   pengeluaran x2
         JOIN   penugasan_bendahara pn2 ON pn2.id_penugasan = x2.id_penugasan
         WHERE  pn2.id_kas = pn.id_kas
       )
ORDER  BY k.nama_kas;

-- ---------------------------------------------------------------------
-- Q7 (BQ8) Mahasiswa yang belum pernah membayar iuran sama sekali.   [subquery NOT EXISTS]
-- Hasil yang diharapkan: Indra Wijaya (sudah keluar), Joko Susilo
-- ---------------------------------------------------------------------
SELECT m.nim, m.nama, m.tanggal_keluar
FROM   mahasiswa m
WHERE  NOT EXISTS (SELECT 1 FROM pembayaran b WHERE b.nim = m.nim)
ORDER  BY m.nim;

-- ---------------------------------------------------------------------
-- Q8 Riwayat bendahara tiap kas.   [JOIN]
-- ---------------------------------------------------------------------
SELECT k.nama_kas,
       m.nama AS bendahara,
       pn.tgl_mulai,
       NVL(TO_CHAR(pn.tgl_selesai, 'YYYY-MM-DD'), 'masih menjabat') AS tgl_selesai
FROM   penugasan_bendahara pn
JOIN   kas k       ON k.id_kas = pn.id_kas
JOIN   mahasiswa m ON m.nim = pn.nim
ORDER  BY k.nama_kas, pn.tgl_mulai;

-- ---------------------------------------------------------------------
-- Q9 Rincian semua pembayaran lewat VIEW (contoh penyajian informasi)
-- ---------------------------------------------------------------------
SELECT * FROM vw_rincian_pembayaran ORDER BY tanggal_bayar, id_bayar, bulan_periode;

-- =====================================================================
-- VALIDASI HASIL (semua pemeriksaan V1-V3 harus menghasilkan 0 baris)
-- =====================================================================

-- V1: denda yang tersimpan harus sama dengan hitungan ulang dari rumus aturan bisnis
SELECT d.id_detail, d.denda AS denda_tersimpan,
       CASE WHEN b.tanggal_bayar > p.bulan_periode + 24
            THEN 10000 * CEIL(MONTHS_BETWEEN(b.tanggal_bayar, p.bulan_periode + 24))
            ELSE 0 END AS denda_hitung_ulang
FROM   detail_pembayaran d
JOIN   pembayaran    b ON b.id_bayar   = d.id_bayar
JOIN   periode_iuran p ON p.id_periode = d.id_periode
WHERE  d.denda <> CASE WHEN b.tanggal_bayar > p.bulan_periode + 24
                       THEN 10000 * CEIL(MONTHS_BETWEEN(b.tanggal_bayar, p.bulan_periode + 24))
                       ELSE 0 END;

-- V2: tidak boleh ada mahasiswa yang membayar periode yang sama lebih dari sekali
SELECT b.nim, d.id_periode, COUNT(*) AS jumlah
FROM   detail_pembayaran d
JOIN   pembayaran b ON b.id_bayar = d.id_bayar
GROUP  BY b.nim, d.id_periode
HAVING COUNT(*) > 1;

-- V3: kas periode yang dibayar harus sama dengan kas milik bendahara pencatat
SELECT d.id_detail, p.id_kas AS kas_periode, pn.id_kas AS kas_bendahara
FROM   detail_pembayaran d
JOIN   pembayaran          b  ON b.id_bayar      = d.id_bayar
JOIN   periode_iuran       p  ON p.id_periode    = d.id_periode
JOIN   penugasan_bendahara pn ON pn.id_penugasan = b.id_penugasan
WHERE  p.id_kas <> pn.id_kas;

-- V4: saldo tidak boleh negatif untuk kas mana pun (harus 0 baris)
SELECT * FROM vw_saldo_kas WHERE saldo < 0;
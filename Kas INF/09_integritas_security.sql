-- =====================================================================
-- 09_integritas_security.sql : uji integritas, privilege/keamanan, pemulihan dasar (D07, D08)
-- Jalankan SETELAH 00 - 08 dengan Run Statement per blok. Semua DML di-ROLLBACK.
-- Pesan error di komentar adalah yang diharapkan; screenshot error-nya sebagai bukti uji negatif.
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- A. Uji integritas (negatif): setiap perintah harus ditolak
-- ---------------------------------------------------------------------
-- A1 PRIMARY KEY ganda -> ORA-00001
INSERT INTO mahasiswa (nim, nama, tanggal_masuk) VALUES ('2024071001', 'Duplikat', DATE '2026-12-01');
-- A2 FOREIGN KEY tidak ada induknya -> ORA-02291
INSERT INTO pembayaran (nim, id_penugasan, tanggal_bayar) VALUES ('9999999999', 1, DATE '2026-12-01');
-- A3 CHECK format NIM -> ORA-02290 (ck_mhs_nim)
INSERT INTO mahasiswa (nim, nama, tanggal_masuk) VALUES ('ABC', 'NIM Salah', DATE '2026-12-01');
-- A4 CHECK nominal iuran harus positif -> ORA-02290 (ck_periode_nominal)
INSERT INTO periode_iuran (id_kas, bulan_periode, nominal_iuran) VALUES (1, DATE '2027-01-01', -5000);
-- A5 CHECK bulan periode harus tanggal 1 -> ORA-02290 (ck_periode_bulan)
INSERT INTO periode_iuran (id_kas, bulan_periode, nominal_iuran) VALUES (1, DATE '2027-01-15', 20000);
-- A6 CHECK jenis kas -> ORA-02290 (ck_kas_jenis)
INSERT INTO kas (nama_kas, jenis_kas) VALUES ('Kas Uji', 'LAINNYA');
-- A7 UNIQUE periode per kas -> ORA-00001 (uq_periode)
INSERT INTO periode_iuran (id_kas, bulan_periode, nominal_iuran) VALUES (1, DATE '2026-09-01', 20000);
-- A8 NOT NULL -> ORA-01400
INSERT INTO mahasiswa (nim, nama, tanggal_masuk) VALUES ('2024071016', NULL, DATE '2026-12-01');
-- A9 Dua bendahara aktif untuk satu kas -> ORA-00001 (uq_penugasan_aktif)
INSERT INTO penugasan_bendahara (nim, id_kas, tgl_mulai, tgl_selesai) VALUES ('2024071001', 1, DATE '2026-12-01', NULL);
-- A10 Hapus induk yang masih dipakai -> ORA-02292
DELETE FROM kas WHERE id_kas = 1;
-- A11 Tanggal keluar sebelum tanggal masuk -> ORA-02290 (ck_mhs_tgl_keluar)
UPDATE mahasiswa SET tanggal_keluar = DATE '2020-01-01' WHERE nim = '2024071001';
ROLLBACK;
-- Pemeriksaan: tidak ada data yang berubah
SELECT COUNT(*) AS jumlah_mahasiswa FROM mahasiswa;                      -- 11
SELECT COUNT(*) AS jumlah_periode   FROM periode_iuran;                  -- 8

-- ---------------------------------------------------------------------
-- B. Privilege dan keamanan
-- ---------------------------------------------------------------------
-- B1 Hak akses akun saat ini
SELECT USER AS pemilik_skema FROM dual;
SELECT privilege FROM session_privs ORDER BY privilege;
SELECT * FROM user_role_privs;

-- B2 Lapisan akses lewat view (prinsip least privilege): view read-only tanpa kolom sensitif
CREATE OR REPLACE VIEW vw_anggota_publik AS
SELECT nim, nama, CASE WHEN tanggal_keluar IS NULL THEN 'AKTIF' ELSE 'KELUAR' END AS status
FROM   mahasiswa
WITH READ ONLY;

CREATE OR REPLACE VIEW vw_pengurus_saldo AS
SELECT id_kas, nama_kas, total_iuran, total_denda, total_pengeluaran, saldo
FROM   vw_saldo_kas
WITH READ ONLY;

SELECT * FROM vw_anggota_publik ORDER BY nim;
SELECT * FROM vw_pengurus_saldo ORDER BY id_kas;
-- Harapan: ORA-42399 (view read-only tidak dapat diubah)
UPDATE vw_pengurus_saldo SET saldo = 0 WHERE id_kas = 1;

-- B3 Role dan GRANT (hanya berhasil jika akun memiliki hak CREATE ROLE; jika tidak, pesan ditampilkan)
BEGIN
    EXECUTE IMMEDIATE 'CREATE ROLE r_bendahara';
    DBMS_OUTPUT.PUT_LINE('Role r_bendahara dibuat');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('r_bendahara: ' || SQLERRM);
END;
/
BEGIN
    EXECUTE IMMEDIATE 'CREATE ROLE r_pengurus';
    DBMS_OUTPUT.PUT_LINE('Role r_pengurus dibuat');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('r_pengurus: ' || SQLERRM);
END;
/
BEGIN
    EXECUTE IMMEDIATE 'CREATE ROLE r_anggota';
    DBMS_OUTPUT.PUT_LINE('Role r_anggota dibuat');
EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('r_anggota: ' || SQLERRM);
END;
/
BEGIN
    FOR g IN (SELECT 'GRANT SELECT, INSERT ON pembayaran TO r_bendahara' AS s FROM dual UNION ALL
              SELECT 'GRANT SELECT, INSERT ON detail_pembayaran TO r_bendahara' FROM dual UNION ALL
              SELECT 'GRANT SELECT, INSERT ON pengeluaran TO r_bendahara' FROM dual UNION ALL
              SELECT 'GRANT EXECUTE ON sp_catat_pembayaran TO r_bendahara' FROM dual UNION ALL
              SELECT 'GRANT SELECT ON vw_pengurus_saldo TO r_pengurus' FROM dual UNION ALL
              SELECT 'GRANT SELECT ON vw_tunggakan TO r_pengurus' FROM dual UNION ALL
              SELECT 'GRANT SELECT ON vw_anggota_publik TO r_anggota' FROM dual UNION ALL
              SELECT 'GRANT SELECT ON vw_rincian_pembayaran TO r_anggota' FROM dual) LOOP
        BEGIN
            EXECUTE IMMEDIATE g.s;
            DBMS_OUTPUT.PUT_LINE('OK    : ' || g.s);
        EXCEPTION WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('GAGAL : ' || g.s || ' -> ' || SQLERRM);
        END;
    END LOOP;
END;
/
-- Bukti grant yang diberikan akun ini
SELECT grantee, table_name, privilege FROM user_tab_privs_made ORDER BY grantee, table_name, privilege;

-- ---------------------------------------------------------------------
-- C. Skenario pemulihan dasar
-- ---------------------------------------------------------------------
-- C1 Pemulihan data uji dengan ROLLBACK: kesalahan hapus massal dibatalkan
SELECT COUNT(*) AS sebelum FROM pengeluaran;                             -- 5
DELETE FROM pengeluaran;
SELECT COUNT(*) AS setelah_salah_hapus FROM pengeluaran;                 -- 0
ROLLBACK;
SELECT COUNT(*) AS setelah_pemulihan FROM pengeluaran;                   -- 5

-- C2 Pemulihan penuh: bangun ulang dari skema kosong dengan menjalankan skrip berurutan
--    00_drop.sql, 01_ddl.sql, 02_seed.sql, 03_views.sql, 04_queries.sql (lalu 05 - 09 bila perlu)
--    Setelah itu cek jumlah baris seed: 11, 2, 3, 8, 15, 20, 5 dan saldo 155000 dan 40000.
SELECT id_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;

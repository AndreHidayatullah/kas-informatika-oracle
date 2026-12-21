-- =====================================================================
-- 07_plsql.sql : PL/SQL (fungsi, trigger, cursor, exception handling) dan pengujiannya (D07)
-- Jalankan SETELAH 00 - 06 dengan Run Script. Jika ada blok yang terpotong, seleksi blok
-- sampai baris "/" lalu jalankan. Semua uji data di-ROLLBACK; JANGAN COMMIT di tengah pengujian.
-- Aturan bisnis yang dijaga di sini:
--   BR6 denda otomatis      -> fn_hitung_denda dan trg_detail_denda
--   BR3 satu bayar/periode  -> trg_detail_unik
--   Kas periode = kas bendahara pencatat -> trg_detail_denda
--   BR8 saldo tidak negatif -> trg_pengeluaran_saldo
-- =====================================================================
SET SERVEROUTPUT ON

-- ---------------------------------------------------------------------
-- 1. Fungsi denda: Rp10.000 x CEIL(MONTHS_BETWEEN(tanggal bayar, jatuh tempo tanggal 25))
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_hitung_denda (
    p_tanggal_bayar IN DATE,
    p_bulan_periode IN DATE
) RETURN NUMBER DETERMINISTIC
IS
    c_denda_per_bulan CONSTANT NUMBER := 10000;
    v_jatuh_tempo     DATE;
BEGIN
    IF p_tanggal_bayar IS NULL OR p_bulan_periode IS NULL THEN
        RAISE_APPLICATION_ERROR(-20001, 'Tanggal bayar dan bulan periode wajib diisi');
    END IF;
    v_jatuh_tempo := TRUNC(p_bulan_periode, 'MM') + 24;
    IF TRUNC(p_tanggal_bayar) > v_jatuh_tempo THEN
        RETURN c_denda_per_bulan * CEIL(MONTHS_BETWEEN(TRUNC(p_tanggal_bayar), v_jatuh_tempo));
    END IF;
    RETURN 0;
END fn_hitung_denda;
/

-- ---------------------------------------------------------------------
-- 2. Trigger baris: validasi kas dan hitung denda otomatis (denda tidak bisa diketik manual)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_detail_denda
BEFORE INSERT OR UPDATE ON detail_pembayaran
FOR EACH ROW
DECLARE
    v_tanggal DATE;
    v_id_pen  NUMBER;
    v_kas_pen NUMBER;
    v_kas_per NUMBER;
    v_bulan   DATE;
BEGIN
    SELECT b.tanggal_bayar, b.id_penugasan
    INTO   v_tanggal, v_id_pen
    FROM   pembayaran b
    WHERE  b.id_bayar = :NEW.id_bayar;

    SELECT pn.id_kas INTO v_kas_pen
    FROM   penugasan_bendahara pn
    WHERE  pn.id_penugasan = v_id_pen;

    SELECT p.id_kas, p.bulan_periode
    INTO   v_kas_per, v_bulan
    FROM   periode_iuran p
    WHERE  p.id_periode = :NEW.id_periode;

    IF v_kas_pen <> v_kas_per THEN
        RAISE_APPLICATION_ERROR(-20002, 'Kas periode tidak sama dengan kas bendahara pencatat');
    END IF;

    :NEW.denda := fn_hitung_denda(v_tanggal, v_bulan);
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20004, 'Data pembayaran, penugasan, atau periode tidak ditemukan');
END trg_detail_denda;
/

-- ---------------------------------------------------------------------
-- 3. Trigger statement: satu mahasiswa hanya boleh membayar satu kali per periode (BR3)
--    (dibuat tingkat statement agar tidak terkena ORA-04091 mutating table)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_detail_unik
AFTER INSERT OR UPDATE ON detail_pembayaran
DECLARE
    v_ganda NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_ganda
    FROM (SELECT b.nim, d.id_periode
          FROM   detail_pembayaran d
          JOIN   pembayaran b ON b.id_bayar = d.id_bayar
          GROUP  BY b.nim, d.id_periode
          HAVING COUNT(*) > 1);
    IF v_ganda > 0 THEN
        RAISE_APPLICATION_ERROR(-20003, 'Mahasiswa sudah membayar periode tersebut');
    END IF;
END trg_detail_unik;
/

-- ---------------------------------------------------------------------
-- 4. Trigger statement: pengeluaran tidak boleh membuat saldo kas negatif (BR8)
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_pengeluaran_saldo
AFTER INSERT OR UPDATE ON pengeluaran
DECLARE
    v_negatif NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_negatif FROM vw_saldo_kas WHERE saldo < 0;
    IF v_negatif > 0 THEN
        RAISE_APPLICATION_ERROR(-20005, 'Pengeluaran melebihi saldo kas');
    END IF;
END trg_pengeluaran_saldo;
/

-- ---------------------------------------------------------------------
-- 5. Prosedur pencatatan pembayaran dengan exception handling dan SAVEPOINT
--    (tidak melakukan COMMIT; pemanggil yang menentukan COMMIT atau ROLLBACK)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_catat_pembayaran (
    p_nim          IN VARCHAR2,
    p_id_penugasan IN NUMBER,
    p_tanggal      IN DATE,
    p_id_periode   IN NUMBER
) IS
    v_keluar   DATE;
    v_id_bayar NUMBER;
BEGIN
    SAVEPOINT sp_awal;

    BEGIN
        SELECT tanggal_keluar INTO v_keluar FROM mahasiswa WHERE nim = p_nim;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20007, 'Mahasiswa tidak ditemukan: ' || p_nim);
    END;

    IF v_keluar IS NOT NULL AND v_keluar < p_tanggal THEN
        RAISE_APPLICATION_ERROR(-20006, 'Mahasiswa sudah keluar pada ' || TO_CHAR(v_keluar, 'YYYY-MM-DD'));
    END IF;

    INSERT INTO pembayaran (nim, id_penugasan, tanggal_bayar)
    VALUES (p_nim, p_id_penugasan, p_tanggal)
    RETURNING id_bayar INTO v_id_bayar;

    INSERT INTO detail_pembayaran (id_bayar, id_periode, denda)
    VALUES (v_id_bayar, p_id_periode, 0);   -- nilai denda dihitung ulang oleh trg_detail_denda
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO SAVEPOINT sp_awal;
        RAISE;
END sp_catat_pembayaran;
/

-- ---------------------------------------------------------------------
-- 6. Cursor: rekap tunggakan (cursor FOR loop) dan daftar pengeluaran (OPEN/FETCH/CLOSE berparameter)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_rekap_tunggakan IS
    CURSOR c_tunggak IS
        SELECT nama_kas, nim, nama_mahasiswa,
               COUNT(*)                          AS bulan,
               SUM(nominal_iuran + denda_berjalan) AS total
        FROM   vw_tunggakan
        GROUP  BY nama_kas, nim, nama_mahasiswa
        ORDER  BY nama_kas, total DESC, nim;
    v_kas_lama    VARCHAR2(50) := '#';
    v_total_semua NUMBER := 0;
    v_jumlah      PLS_INTEGER := 0;
BEGIN
    FOR r IN c_tunggak LOOP
        IF r.nama_kas <> v_kas_lama THEN
            DBMS_OUTPUT.PUT_LINE('== ' || r.nama_kas || ' ==');
            v_kas_lama := r.nama_kas;
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(r.nim, 12) || RPAD(r.nama_mahasiswa, 20)
            || LPAD(r.bulan, 2) || ' bulan  Rp' || TO_CHAR(r.total, 'FM999G999G990'));
        v_total_semua := v_total_semua + r.total;
        v_jumlah := v_jumlah + 1;
    END LOOP;
    IF v_jumlah = 0 THEN
        DBMS_OUTPUT.PUT_LINE('Tidak ada tunggakan');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Total ' || v_jumlah || ' tunggakan, Rp' || TO_CHAR(v_total_semua, 'FM999G999G990'));
    END IF;
END sp_rekap_tunggakan;
/

CREATE OR REPLACE PROCEDURE sp_daftar_pengeluaran (p_id_kas IN NUMBER) IS
    CURSOR c_keluar (cp_kas NUMBER) IS
        SELECT x.tanggal_pengeluaran, x.keperluan, x.nominal_keluar
        FROM   pengeluaran x
        JOIN   penugasan_bendahara pn ON pn.id_penugasan = x.id_penugasan
        WHERE  pn.id_kas = cp_kas
        ORDER  BY x.tanggal_pengeluaran;
    v_tgl   DATE;
    v_ket   VARCHAR2(200);
    v_nom   NUMBER;
    v_total NUMBER := 0;
BEGIN
    OPEN c_keluar(p_id_kas);
    LOOP
        FETCH c_keluar INTO v_tgl, v_ket, v_nom;
        EXIT WHEN c_keluar%NOTFOUND;
        DBMS_OUTPUT.PUT_LINE(TO_CHAR(v_tgl, 'YYYY-MM-DD') || '  ' || RPAD(v_ket, 30)
            || TO_CHAR(v_nom, 'FM999G999G990'));
        v_total := v_total + v_nom;
    END LOOP;
    CLOSE c_keluar;
    DBMS_OUTPUT.PUT_LINE('Total pengeluaran: ' || TO_CHAR(v_total, 'FM999G999G990'));
END sp_daftar_pengeluaran;
/

-- ---------------------------------------------------------------------
-- 7. Pemeriksaan kompilasi (harapan: semua VALID dan user_errors kosong)
-- ---------------------------------------------------------------------
SELECT object_type, object_name, status
FROM   user_objects
WHERE  object_type IN ('FUNCTION', 'PROCEDURE', 'TRIGGER')
ORDER  BY object_type, object_name;

SELECT name, type, line, text FROM user_errors ORDER BY name, sequence;   -- 0 baris

-- =====================================================================
-- PENGUJIAN (positif dan negatif)
-- =====================================================================

-- U1 Fungsi denda (harapan: 30000, 10000, 0, 0)
SELECT fn_hitung_denda(DATE '2026-12-02', DATE '2026-09-01') AS bayar_2_des_periode_sep,   -- 3 bulan
       fn_hitung_denda(DATE '2026-10-05', DATE '2026-09-01') AS bayar_5_okt_periode_sep,   -- 1 bulan
       fn_hitung_denda(DATE '2026-09-25', DATE '2026-09-01') AS bayar_tepat_tanggal_25,    -- 0
       fn_hitung_denda(DATE '2026-09-10', DATE '2026-10-01') AS bayar_di_muka              -- 0
FROM dual;

-- U2 Konsistensi denda seluruh data seed dengan fungsi (harapan: 0)
SELECT COUNT(*) AS denda_tidak_sesuai
FROM   detail_pembayaran d
JOIN   pembayaran    b ON b.id_bayar   = d.id_bayar
JOIN   periode_iuran p ON p.id_periode = d.id_periode
WHERE  d.denda <> fn_hitung_denda(b.tanggal_bayar, p.bulan_periode);

-- U3 Positif: catat pembayaran terlambat lewat prosedur (Joko, Kas Angkatan, periode September, 16 Des)
SELECT id_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;                  -- 155000 dan 40000
BEGIN
    sp_catat_pembayaran('2024071012', 1, DATE '2026-12-16', 1);
    DBMS_OUTPUT.PUT_LINE('Pembayaran tercatat');
END;
/
SELECT b.nim, p.bulan_periode, d.denda            -- harapan denda 30000 (dihitung otomatis oleh trigger)
FROM   pembayaran b
JOIN   detail_pembayaran d ON d.id_bayar = b.id_bayar
JOIN   periode_iuran p     ON p.id_periode = d.id_periode
WHERE  b.nim = '2024071012';
SELECT id_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;                  -- Angkatan 205000 (naik 20000 + 30000)

-- U4 Negatif: bayar periode yang sama lagi (harapan: Ditolak ... ORA-20003; tetap 1 pembayaran)
BEGIN
    sp_catat_pembayaran('2024071012', 1, DATE '2026-12-16', 1);
    DBMS_OUTPUT.PUT_LINE('TIDAK SEHARUSNYA BERHASIL');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Ditolak: ' || SQLERRM);
END;
/
SELECT COUNT(*) AS jumlah_pembayaran_joko FROM pembayaran WHERE nim = '2024071012';   -- 1

-- U5 Negatif: kas periode berbeda dengan kas bendahara (harapan: ORA-20002)
BEGIN
    sp_catat_pembayaran('2024071001', 2, DATE '2026-12-16', 1);   -- penugasan Kas Himpunan, periode Kas Angkatan
    DBMS_OUTPUT.PUT_LINE('TIDAK SEHARUSNYA BERHASIL');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Ditolak: ' || SQLERRM);
END;
/

-- U6 Negatif: mahasiswa sudah keluar (harapan: ORA-20006)
BEGIN
    sp_catat_pembayaran('2024071011', 1, DATE '2026-12-16', 2);
    DBMS_OUTPUT.PUT_LINE('TIDAK SEHARUSNYA BERHASIL');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Ditolak: ' || SQLERRM);
END;
/

-- U7 Negatif: mahasiswa tidak ditemukan (harapan: ORA-20007)
BEGIN
    sp_catat_pembayaran('9999999999', 1, DATE '2026-12-16', 2);
    DBMS_OUTPUT.PUT_LINE('TIDAK SEHARUSNYA BERHASIL');
EXCEPTION
    WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Ditolak: ' || SQLERRM);
END;
/

-- U8 Negatif: denda tidak bisa diketik manual (nilai 90000 dikembalikan ke hasil hitung = 0)
UPDATE detail_pembayaran SET denda = 90000 WHERE id_detail = 1;
SELECT id_detail, denda FROM detail_pembayaran WHERE id_detail = 1;      -- 0

-- U9 Negatif: pengeluaran melebihi saldo (harapan: ORA-20005; jumlah baris pengeluaran tetap 5)
INSERT INTO pengeluaran (id_penugasan, tanggal_pengeluaran, keperluan, nominal_keluar)
VALUES (2, DATE '2026-12-16', 'Uji melebihi saldo', 999999);
SELECT COUNT(*) AS jumlah_pengeluaran FROM pengeluaran;                  -- 5

-- U10 Cursor
BEGIN sp_rekap_tunggakan; END;
/
BEGIN sp_daftar_pengeluaran(1); END;
/

-- Pembersihan: batalkan semua perubahan uji
ROLLBACK;
SELECT COUNT(*) AS pembayaran FROM pembayaran;                           -- 15
SELECT COUNT(*) AS detail_pembayaran FROM detail_pembayaran;             -- 20
SELECT id_kas, saldo FROM vw_saldo_kas ORDER BY id_kas;                  -- 155000 dan 40000
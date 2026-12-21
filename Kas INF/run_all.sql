-- =====================================================================
-- run_all.sql : menjalankan seluruh skrip secara berurutan (uji deployment dari skema kosong)
-- Jalankan dari folder sql/ dengan SQLcl atau Run Script di VS Code (perintah @ memakai path relatif).
-- Jika perintah @ tidak berjalan di lingkungan Anda, buka dan jalankan tiap file secara manual
-- dengan urutan yang sama.
-- =====================================================================
@00_drop.sql
@01_ddl.sql
@02_seed.sql
@03_views.sql
@04_queries.sql
@05_dml_transaksi.sql
@06_view_lanjut.sql
@07_plsql.sql
@08_index_explain.sql
@09_integritas_security.sql

-- ============================================================================
-- LAB 03: DATABASE FAILURE MODES & PRODUCTION TROUBLESHOOTING
-- Tương ứng lý thuyết: more-ab-db/03_database_failure_modes.md
-- Môi trường chạy: PostgreSQL 17
-- ============================================================================

-- ============================================================================
-- PHẦN 1: TRUY TÌM GIAO DỊCH "QUÊN COMMIT" (IDLE IN TRANSACTION) & CONNECTION LEAKS
-- Kịch bản: Code ứng dụng mở connection, chạy BEGIN, SELECT xong... quên COMMIT hoặc CLOSE.
-- Connection bị treo vĩnh viễn, giữ lock ngầm, làm cạn kiệt Connection Pool (HikariCP Timeout).
-- ============================================================================

-- [SESSION 1] Giả lập một tiến trình bị lỗi code (treo ngầm):
BEGIN;
SELECT * FROM bank_accounts WHERE id = 1 FOR UPDATE;
-- (Không COMMIT, không ROLLBACK -> Treo ở trạng thái 'idle in transaction')


-- [SESSION 2] Đóng vai trò DBA / SRE / Senior Backend đi cứu hỏa:
-- 1.1. Truy vấn các tiến trình đang bị kẹt quá 1 phút:
SELECT 
    pid, 
    usename, 
    client_addr, 
    state, 
    now() - state_change AS idle_duration,
    query 
FROM pg_stat_activity 
WHERE state = 'idle in transaction'
ORDER BY idle_duration DESC;

-- 1.2. Xem tiến trình nào đang BLOCK tiến trình khác (Lock Tree):
SELECT 
    blocked_locks.pid     AS blocked_pid,
    blocked_activity.usename  AS blocked_user,
    blocking_locks.pid    AS blocking_pid,
    blocking_activity.usename AS blocking_user,
    blocked_activity.query    AS blocked_statement,
    blocking_activity.query   AS current_statement_in_blocking_process
FROM  pg_catalog.pg_locks         blocked_locks
JOIN pg_catalog.pg_stat_activity blocked_activity ON blocked_activity.pid = blocked_locks.pid
JOIN pg_catalog.pg_locks         blocking_locks 
    ON blocking_locks.locktype = blocked_locks.locktype
    AND blocking_locks.database IS NOT DISTINCT FROM blocked_locks.database
    AND blocking_locks.relation IS NOT DISTINCT FROM blocked_locks.relation
    AND blocking_locks.page IS NOT DISTINCT FROM blocked_locks.page
    AND blocking_locks.tuple IS NOT DISTINCT FROM blocked_locks.tuple
    AND blocking_locks.virtualxid IS NOT DISTINCT FROM blocked_locks.virtualxid
    AND blocking_locks.transactionid IS NOT DISTINCT FROM blocked_locks.transactionid
    AND blocking_locks.classid IS NOT DISTINCT FROM blocked_locks.classid
    AND blocking_locks.objid IS NOT DISTINCT FROM blocked_locks.objid
    AND blocking_locks.objsubid IS NOT DISTINCT FROM blocked_locks.objsubid
    AND blocking_locks.pid != blocked_locks.pid
JOIN pg_catalog.pg_stat_activity blocking_activity ON blocking_activity.pid = blocking_locks.pid
WHERE NOT blocked_locks.granted;

-- 1.3. Cứu hộ khẩn cấp: Hủy câu lệnh hoặc Giết kết nối
-- Cách 1 (Nhẹ nhàng): Hủy câu lệnh đang chạy nhưng giữ kết nối (chỉ tác dụng nếu query đang ACTIVE):
-- SELECT pg_cancel_backend(<pid_thủ_phạm>);

-- Cách 2 (Quyết liệt - Khuyên dùng khi idle in transaction): Đóng hẳn kết nối socket TCP:
-- Điền PID của Session 1 tìm được ở trên (ví dụ pid = 85):
-- SELECT pg_terminate_backend(85);

-- [SESSION 1] Quan sát: Session 1 sẽ lập tức văng thông báo:
-- FATAL: terminating connection due to administrator command!


-- ============================================================================
-- PHẦN 2: THẢM HỌA KHÓA BẢNG DO DDL (ALTER TABLE CỦA MIGRATION)
-- Kịch bản kinh điển: Chạy Migration thêm cột trên bảng triệu dòng mà không set lock_timeout.
-- Làm sập toàn bộ các query SELECT thông thường của người dùng!
-- ============================================================================
DROP TABLE IF EXISTS ddl_disaster_demo CASCADE;
CREATE TABLE ddl_disaster_demo (id SERIAL PRIMARY KEY, data TEXT);
INSERT INTO ddl_disaster_demo (data) VALUES ('test data 1'), ('test data 2');

-- [SESSION 1] Chạy 1 câu SELECT chậm hoặc transaction đang mở:
BEGIN;
SELECT * FROM ddl_disaster_demo;
-- (Chưa commit, đang giữ   )

    -- [SESSION 2] Chạy Migration thêm cột (yêu cầu AccessExclusiveLock):
    -- ALTER TABLE ddl_disaster_demo ADD COLUMN created_by VARCHAR(50);
    -- ⏳ SESSION 2 BỊ TREO: Đang xếp hàng đợi Session 1 commit.

        -- [SESSION 3] Một người dùng bình thường vào xem trang web (chỉ SELECT đơn giản):
        -- SELECT * FROM ddl_disaster_demo WHERE id = 1;
        -- 💥 THẢM HỌA: SESSION 3 CŨNG BỊ TREO NỐT!
        -- Lý do: PostgreSQL xếp hàng đợi công bằng (FIFO queue). Session 2 đòi Exclusive Lock đứng trước,
        -- nên TẤT CẢ các câu SELECT tới sau Session 2 đều bị chặn lại! Hệ thống chính thức "sập"!

-- 🛡️ BÀI HỌC VÀ CÁCH PHÒNG CHỐNG:
-- Luôn luôn thiết lập lock_timeout trước khi chạy bất kỳ câu lệnh DDL nào!
SET lock_timeout = '2s';
ALTER TABLE ddl_disaster_demo ADD COLUMN created_by VARCHAR(50);
-- Nếu sau 2 giây không lấy được khóa, lệnh DDL sẽ tự động hủy ngay mà không kéo sập hệ thống:
-- ❌ ERROR: canceling statement due to lock timeout


-- ============================================================================
-- PHẦN 3: BỆNH BLOAT BẢNG DO DEAD TUPLES & VAI TRÒ CỦA VACUUM
-- ============================================================================
DROP TABLE IF EXISTS bloat_demo CASCADE;
CREATE TABLE bloat_demo (id INT PRIMARY KEY, val TEXT);
INSERT INTO bloat_demo SELECT i, 'initial value ' || i FROM generate_series(1, 10000) AS i;

-- Kiểm tra dung lượng bảng ban đầu:
SELECT pg_size_pretty(pg_total_relation_size('bloat_demo')) AS initial_size;

-- Chạy UPDATE liên tục 5 lần trên toàn bộ bảng:
-- Do cơ chế MVCC, Postgres không ghi đè mà tạo ra dòng mới (Tuple mới) và đánh dấu dòng cũ là "Dead Tuple"!
UPDATE bloat_demo SET val = 'updated value ' || id;
UPDATE bloat_demo SET val = 'updated value ' || id;
UPDATE bloat_demo SET val = 'updated value ' || id;
UPDATE bloat_demo SET val = 'updated value ' || id;
UPDATE bloat_demo SET val = 'updated value ' || id;

-- Kiểm tra số lượng Dead Tuples:
SELECT 
    relname, 
    n_live_tup, 
    n_dead_tup, 
    round(n_dead_tup * 100.0 / nullif(n_live_tup + n_dead_tup, 0), 2) AS dead_tuple_percent
FROM pg_stat_user_tables 
WHERE relname = 'bloat_demo';
-- 👉 Quan sát: n_dead_tup lên tới 50.000 dòng!

-- Kiểm tra dung lượng sau UPDATE:
SELECT pg_size_pretty(pg_total_relation_size('bloat_demo')) AS bloated_size;
-- 👉 Dung lượng phình to gấp 5 lần dù số dòng hữu dụng không đổi!

-- Dọn dẹp với VACUUM thường:
VACUUM VERBOSE bloat_demo;
-- ✅ VACUUM thường dọn dẹp các dead tuples để tái sử dụng không gian cho các lệnh INSERT/UPDATE sau này,
-- không khóa bảng, nhưng KHÔNG trả lại dung lượng đĩa cho Hệ điều hành!

-- Để thu hồi triệt để dung lượng đĩa (yêu cầu Exclusive Lock toàn bảng):
VACUUM FULL bloat_demo;
SELECT pg_size_pretty(pg_total_relation_size('bloat_demo')) AS shrunk_size;

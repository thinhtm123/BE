-- ============================================================================
-- LAB 04: PROFILING PERFORMANCE, EXPLAIN ANALYZE & PG_STAT_STATEMENTS
-- Tương ứng lý thuyết: more-ab-db/04_profiling_performance.md
-- Môi trường chạy: PostgreSQL 17
-- ============================================================================

-- ============================================================================
-- BƯỚC 1: SINH 1.000.000 BẢN GHI DỮ LIỆU MẪU TRONG VÒNG 5 GIÂY
-- ============================================================================
DROP TABLE IF EXISTS profiling_orders CASCADE;
DROP TABLE IF EXISTS profiling_customers CASCADE;

CREATE TABLE profiling_customers (
    customer_id SERIAL PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL,
    country VARCHAR(50) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE profiling_orders (
    order_id SERIAL PRIMARY KEY,
    customer_id INT REFERENCES profiling_customers(customer_id),
    status VARCHAR(20) NOT NULL,
    total_amount NUMERIC(10, 2) NOT NULL,
    order_date DATE NOT NULL
);

-- Sinh 50.000 khách hàng mẫu:
INSERT INTO profiling_customers (full_name, email, country, created_at)
SELECT 
    'Customer ' || i,
    'user_' || i || '@example.com',
    (ARRAY['Vietnam', 'USA', 'Japan', 'Germany', 'Singapore'])[floor(random() * 5 + 1)],
    NOW() - (random() * 365 || ' days')::INTERVAL
FROM generate_series(1, 50000) AS i;

-- Sinh 1.000.000 đơn hàng mẫu (1 Million Rows):
INSERT INTO profiling_orders (customer_id, status, total_amount, order_date)
SELECT 
    floor(random() * 50000 + 1)::INT,
    (ARRAY['COMPLETED', 'PENDING', 'CANCELLED', 'REFUNDED'])[floor(random() * 4 + 1)],
    (random() * 500 + 10)::NUMERIC(10, 2),
    (CURRENT_DATE - (random() * 365)::INT)
FROM generate_series(1, 1000000);

-- Cập nhật thống kê cho Query Planner:
ANALYZE profiling_customers;
ANALYZE profiling_orders;


-- ============================================================================
-- BƯỚC 2: MỔ XẺ EXPLAIN (ANALYZE, BUFFERS) - CÁC LOẠI QUÉT DỮ LIỆU (SCANS)
-- ============================================================================

-- 🔍 2.1. SEQUENTIAL SCAN (Quét tuần tự toàn bộ bảng - Chậm nhất khi dữ liệu lớn)
-- Tìm các đơn hàng ngày '2026-05-15' (Chưa có Index trên cột order_date):
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM profiling_orders 
WHERE order_date = '2026-05-15';

-- 👉 QUAN SÁT KẾT QUẢ:
-- Node Type: "Seq Scan on profiling_orders"
-- Filter: (order_date = '2026-05-15'::date)
-- Rows Removed by Filter: ~997.000 dòng! (Quét 1 triệu dòng chỉ để lấy vài nghìn dòng)
-- Buffers: shared hit / read: ~6300+ blocks (Đọc toàn bộ data pages từ đĩa/RAM)
-- Execution Time: ~50ms - 120ms.


-- 🔍 2.2. TẠO B-TREE INDEX & THỬ LẠI INDEX SCAN (Nhanh gấp 100 lần)
CREATE INDEX idx_orders_date ON profiling_orders(order_date);

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM profiling_orders 
WHERE order_date = '2026-05-15';

-- 👉 QUAN SÁT KẾT QUẢ MỚI:
-- Node Type: "Bitmap Index Scan on idx_orders_date" -> "Bitmap Heap Scan"
-- Buffers: shared hit giảm mạnh từ 6300 xuống chỉ còn vài chục blocks!
-- Execution Time: < 1ms! Tốc độ tăng hơn 50 lần!


-- 🔍 2.3. COVERING INDEX & INDEX ONLY SCAN (Cảnh giới tối thượng: 0 lần đọc bảng)
-- Giả sử hệ thống có câu query triệu lượt gọi mỗi ngày:
-- "Lấy tổng tiền các đơn hàng trong ngày cụ thể"
EXPLAIN (ANALYZE, BUFFERS)
SELECT order_date, total_amount FROM profiling_orders 
WHERE order_date = '2026-05-15';
-- 👉 Dù có index trên order_date, Postgres vẫn phải nhảy vào Table Heap để lấy cột total_amount (Index Scan / Bitmap Heap Scan).

-- Tạo Covering Index sử dụng mệnh đề INCLUDE:
CREATE INDEX idx_orders_date_covering ON profiling_orders(order_date) INCLUDE (total_amount);

-- Thử lại câu query:
EXPLAIN (ANALYZE, BUFFERS)
SELECT order_date, total_amount FROM profiling_orders 
WHERE order_date = '2026-05-15';

-- 🚀 QUAN SÁT:
-- Node Type: "Index Only Scan using idx_orders_date_covering"
-- Heap Fetches: 0! Toàn bộ dữ liệu nằm sẵn trong cây B-Tree Index, hoàn toàn không cần chạm vào Table!


-- ============================================================================
-- BƯỚC 3: SĂN LÙNG SLOW QUERIES VỚI PG_STAT_STATEMENTS
-- ============================================================================
-- Bật extension thống kê truy vấn toàn server:
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- Xóa lịch sử cũ để đo sạch:
SELECT pg_stat_statements_reset();

-- Chạy thử một vài câu query nặng nhẹ khác nhau:
SELECT country, count(*) FROM profiling_customers GROUP BY country;
SELECT count(*) FROM profiling_orders WHERE status = 'PENDING';
SELECT * FROM profiling_orders ORDER BY total_amount DESC LIMIT 10;

-- 🎯 TOP 5 CÂU QUERY TIÊU TỐN NHIỀU THỜI GIAN NHẤT CỦA TOÀN BỘ SERVER:
SELECT 
    round(total_exec_time::numeric, 2) AS total_time_ms,
    calls,
    round(mean_exec_time::numeric, 2) AS avg_time_ms,
    round((100 * total_exec_time / sum(total_exec_time) OVER ())::numeric, 2) AS percentage_of_all_cpu,
    rows,
    shared_blks_hit,
    shared_blks_read,
    query
FROM pg_stat_statements
WHERE query NOT LIKE '%pg_stat_statements%'
ORDER BY total_exec_time DESC
LIMIT 5;

-- 💡 Đây chính là bảng vàng giúp các kỹ sư Backend phát hiện câu lệnh nào đang âm thầm
-- "hút cạn" CPU của hệ thống để tiến hành đánh index hoặc cache Redis ngay lập tức!

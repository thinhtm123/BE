-- ============================================================================
-- LAB 02: DATABASE NORMALIZATION & THE ART OF DENORMALIZATION
-- Tương ứng lý thuyết: more-ab-db/02_database_normalization.md
-- Môi trường chạy: PostgreSQL 17
-- ============================================================================

-- ============================================================================
-- PHẦN 1: TÁI HIỆN 3 THẢM HỌA DỮ LIỆU TRÊN BẢNG CHƯA CHUẨN HÓA (UNF / 1NF LỖI)
-- ============================================================================
DROP TABLE IF EXISTS student_course_unf CASCADE;

CREATE TABLE student_course_unf (
    student_id INT,
    student_name VARCHAR(50),
    course_code VARCHAR(10),
    course_name VARCHAR(100),
    instructor_name VARCHAR(50),
    instructor_email VARCHAR(50),
    PRIMARY KEY (student_id, course_code)
);

INSERT INTO student_course_unf VALUES
(101, 'Nguyen Van A', 'CS101', 'Intro to Computer Science', 'Dr. Smith', 'smith@univ.edu'),
(102, 'Tran Thi B',   'CS101', 'Intro to Computer Science', 'Dr. Smith', 'smith@univ.edu'),
(103, 'Le Van C',     'DB201', 'Database Systems',         'Dr. Grace', 'grace@univ.edu');

-- 💥 1. INSERTION ANOMALY (Bất thường khi chèn):
-- Trường đại học mở môn mới 'AI301' (Trí tuệ nhân tạo) do 'Dr. Alan' dạy,
-- nhưng chưa có sinh viên nào đăng ký.
-- Thử chèn môn mới:
INSERT INTO student_course_unf (course_code, course_name, instructor_name, instructor_email)
VALUES ('AI301', 'Artificial Intelligence', 'Dr. Alan', 'alan@univ.edu');
-- ❌ THẤT BẠI NGAY LẬP TỨC:
-- ERROR: null value in column "student_id" violates not-null constraint!
-- Vì student_id là một phần của Primary Key, ta KHÔNG THỂ lưu thông tin môn học nếu chưa có ai học!

-- 💥 2. UPDATE ANOMALY (Bất thường khi cập nhật):
-- Giảng viên Dr. Smith đổi email thành 'smith_new@univ.edu'.
-- Lập trình viên vô tình chỉ UPDATE ở dòng của sinh viên 101:
UPDATE student_course_unf 
SET instructor_email = 'smith_new@univ.edu' 
WHERE student_id = 101 AND course_code = 'CS101';

-- Kiểm tra lại:
SELECT * FROM student_course_unf WHERE course_code = 'CS101';
-- ❌ DỮ LIỆU BẤT NHẤT: Cùng là môn CS101 và thầy Smith, nhưng sinh viên 101 thấy email mới,
-- còn sinh viên 102 vẫn thấy email cũ!

-- 💥 3. DELETION ANOMALY (Bất thường khi xóa):
-- Sinh viên Le Van C (103) xin bảo lưu và rút khỏi môn DB201:
DELETE FROM student_course_unf WHERE student_id = 103;

-- Kiểm tra lại thông tin môn DB201:
SELECT * FROM student_course_unf WHERE course_code = 'DB201';
-- ❌ MẤT TÍCH DỮ LIỆU: Môn DB201 và giảng viên Dr. Grace đã bị xóa sổ hoàn toàn khỏi hệ thống!


-- ============================================================================
-- PHẦN 2: TÁCH SCHEMA CHUẨN HÓA 3NF (Bảo vệ toàn vẹn tuyệt đối)
-- ============================================================================
DROP TABLE IF EXISTS enrollments CASCADE;
DROP TABLE IF EXISTS courses CASCADE;
DROP TABLE IF EXISTS instructors CASCADE;
DROP TABLE IF EXISTS students CASCADE;

-- 1. Bảng Sinh viên (3NF)
CREATE TABLE students (
    student_id SERIAL PRIMARY KEY,
    student_name VARCHAR(50) NOT NULL
);

-- 2. Bảng Giảng viên (3NF - Loại bỏ Transitive Dependency)
CREATE TABLE instructors (
    instructor_id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    email VARCHAR(50) UNIQUE NOT NULL
);

-- 3. Bảng Môn học (3NF)
CREATE TABLE courses (
    course_code VARCHAR(10) PRIMARY KEY,
    course_name VARCHAR(100) NOT NULL,
    instructor_id INT REFERENCES instructors(instructor_id)
);

-- 4. Bảng Đăng ký học (Bảng liên kết Nhiều-Nhiều)
CREATE TABLE enrollments (
    student_id INT REFERENCES students(student_id) ON DELETE CASCADE,
    course_code VARCHAR(10) REFERENCES courses(course_code) ON DELETE CASCADE,
    enrolled_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (student_id, course_code)
);

-- Nạp dữ liệu chuẩn:
INSERT INTO instructors (instructor_id, name, email) VALUES
(1, 'Dr. Smith', 'smith@univ.edu'),
(2, 'Dr. Grace', 'grace@univ.edu'),
(3, 'Dr. Alan',  'alan@univ.edu');

INSERT INTO courses (course_code, course_name, instructor_id) VALUES
('CS101', 'Intro to Computer Science', 1),
('DB201', 'Database Systems', 2),
('AI301', 'Artificial Intelligence', 3); -- ✅ Giải quyết Insertion Anomaly: Thêm môn chưa ai học bình thường!

INSERT INTO students (student_id, name) VALUES
(101, 'Nguyen Van A'),
(102, 'Tran Thi B');

INSERT INTO enrollments (student_id, course_code) VALUES
(101, 'CS101'),
(102, 'CS101');

-- ✅ Giải quyết Update Anomaly: Đổi email thầy Smith đúng 1 chỗ duy nhất!
UPDATE instructors SET email = 'smith_fixed@univ.edu' WHERE instructor_id = 1;

-- ✅ Giải quyết Deletion Anomaly: Xóa sinh viên không làm mất môn học
DELETE FROM students WHERE student_id = 101;
SELECT * FROM courses WHERE course_code = 'CS101'; -- Vẫn nguyên vẹn!


-- ============================================================================
-- PHẦN 3: BENCHMARK HIỆU NĂNG - 3NF VS DENORMALIZATION (100.000 RECORDS)
-- Khám phá lý do tại sao các hệ thống High-Read lại chấp nhận Denormalization!
-- ============================================================================
DROP TABLE IF EXISTS perf_order_items_3nf CASCADE;
DROP TABLE IF EXISTS perf_orders_3nf CASCADE;
DROP TABLE IF EXISTS perf_orders_denorm CASCADE;

-- 1. Mô hình Chuẩn 3NF (Tách Orders và Items)
CREATE TABLE perf_orders_3nf (
    order_id INT PRIMARY KEY,
    customer_id INT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE perf_order_items_3nf (
    item_id SERIAL PRIMARY KEY,
    order_id INT REFERENCES perf_orders_3nf(order_id),
    product_name VARCHAR(50),
    quantity INT,
    unit_price NUMERIC(10, 2)
);

-- 2. Mô hình Denormalized (Lưu sẵn total_amount tính trước + danh sách item dưới dạng JSONB)
CREATE TABLE perf_orders_denorm (
    order_id INT PRIMARY KEY,
    customer_id INT,
    total_amount NUMERIC(12, 2), -- Precomputed field
    items JSONB,                 -- Embedded document
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Sinh 50.000 Orders và 200.000 Order Items:
INSERT INTO perf_orders_3nf (order_id, customer_id)
SELECT i, (random() * 1000)::INT FROM generate_series(1, 50000) AS i;

INSERT INTO perf_order_items_3nf (order_id, product_name, quantity, unit_price)
SELECT 
    (random() * 49999 + 1)::INT,
    'Product ' || (random() * 100)::INT,
    (random() * 5 + 1)::INT,
    (random() * 100 + 10)::NUMERIC(10, 2)
FROM generate_series(1, 200000);

-- Đồng bộ dữ liệu sang bảng Denormalized:
INSERT INTO perf_orders_denorm (order_id, customer_id, total_amount, items)
SELECT 
    o.order_id,
    o.customer_id,
    COALESCE(SUM(i.quantity * i.unit_price), 0),
    COALESCE(jsonb_agg(jsonb_build_object('name', i.product_name, 'qty', i.quantity, 'price', i.unit_price)), '[]'::jsonb)
FROM perf_orders_3nf o
LEFT JOIN perf_order_items_3nf i ON o.order_id = i.order_id
GROUP BY o.order_id, o.customer_id;

-- 🚀 THỬ NGHIỆM TRUY VẤN: "Lấy báo cáo top 100 khách hàng chi tiêu nhiều nhất"

-- Truy vấn trên 3NF (Cần JOIN 2 bảng lớn + GROUP BY + SUM):
EXPLAIN ANALYZE
SELECT o.customer_id, SUM(i.quantity * i.unit_price) AS total_spent
FROM perf_orders_3nf o
JOIN perf_order_items_3nf i ON o.order_id = i.order_id
GROUP BY o.customer_id
ORDER BY total_spent DESC
LIMIT 100;

-- Truy vấn trên Denormalized (Chỉ quét 1 bảng đơn giản, không JOIN):
EXPLAIN ANALYZE
SELECT customer_id, SUM(total_amount) AS total_spent
FROM perf_orders_denorm
GROUP BY customer_id
ORDER BY total_spent DESC
LIMIT 100;

-- 💡 KẾT LUẬN: Bảng Denormalized chạy nhanh hơn từ 3x - 10x, ít tốn Shared Buffer!
-- Đó là lý do trong kiến trúc Data Warehouse / Reporting / E-Commerce Feed, 
-- ta chủ động "phá chuẩn" có kiểm soát!

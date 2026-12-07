-- ============================================================================
-- LAB 01: ADVANCED TRANSACTIONS, ISOLATION LEVELS, LOCKING & DEADLOCKS
-- Tương ứng lý thuyết: more-ab-db/01_database_transactions_advanced.md
-- Môi trường chạy: PostgreSQL 17 (qua docker-compose hoặc psql)
-- ============================================================================

-- ============================================================================
-- BƯỚC 0: DỌN DẸP & KHỞI TẠO BẢNG DỮ LIỆU
-- (Chạy phần này một lần duy nhất trước khi bắt đầu bài lab)
-- ============================================================================
DROP TABLE IF EXISTS bank_accounts CASCADE;

CREATE TABLE bank_accounts (
    id SERIAL PRIMARY KEY,
    owner_name VARCHAR(50) NOT NULL,
    balance NUMERIC(12, 2) NOT NULL CHECK (balance >= 0),
    version INT NOT NULL DEFAULT 1 -- Dành cho Optimistic Locking
);

INSERT INTO bank_accounts (id, owner_name, balance, version) VALUES
(1, 'Alice', 1000.00, 1),
(2, 'Bob',   1000.00, 1),
(3, 'Charlie', 500.00, 1);

SELECT * FROM bank_accounts;


-- ============================================================================
-- THỰC HÀNH 1: NON-REPEATABLE READ TRONG "READ COMMITTED" (Mặc định của Postgres)
-- Chuẩn bị: Mở 2 cửa sổ Terminal psql đặt cạnh nhau (Session 1 và Session 2).
-- ============================================================================

-- [SESSION 1] Bước 1.1: Bắt đầu giao dịch với mức READ COMMITTED
BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- Đọc số dư của Alice lần 1:
SELECT balance FROM bank_accounts WHERE id = 1;
-- 👉 Kết quả: 1000.00 (Chưa commit, Session 1 vẫn đang giữ transaction)

    -- [SESSION 2] Bước 1.2: Session khác cập nhật và commit ngay
    BEGIN;
    UPDATE bank_accounts SET balance = balance + 500 WHERE id = 1;
    COMMIT;
    -- 👉 Session 2 đã tăng số dư Alice lên 1500.00 và hoàn tất commit.

-- [SESSION 1] Bước 1.3: Session 1 đọc lại cùng dòng dữ liệu đó:
SELECT balance FROM bank_accounts WHERE id = 1;
-- 💥 HIỆN TƯỢNG NON-REPEATABLE READ XẢY RA:
-- Trong cùng một transaction của Session 1, hai lần đọc trả về 2 kết quả khác nhau (1000.00 rồi 1500.00)!
COMMIT;


-- ============================================================================
-- THỰC HÀNH 2: KHẮC PHỤC BẰNG "REPEATABLE READ" (MVCC Snapshot Isolation)
-- ============================================================================

-- [SESSION 1] Bước 2.1: Mở transaction với mức REPEATABLE READ
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT balance FROM bank_accounts WHERE id = 1;
-- 👉 Kết quả đọc lần 1: 1500.00. Postgres chụp ngay Snapshot tại thời điểm này!

    -- [SESSION 2] Bước 2.2: Session 2 trừ bớt 200 và commit
    BEGIN;
    UPDATE bank_accounts SET balance = balance - 200 WHERE id = 1;
    COMMIT;
    -- 👉 Dữ liệu thực tế trên đĩa đã đổi thành 1300.00.

-- [SESSION 1] Bước 2.3: Session 1 đọc lại:
SELECT balance FROM bank_accounts WHERE id = 1;
-- 🛡️ KẾT QUẢ ĐÃ ĐƯỢC BẢO VỆ:
-- Session 1 VẪN NHÌN THẤY 1500.00! MVCC của Postgres đọc từ Snapshot cũ.
COMMIT; 

-- Sau khi COMMIT xong, Session 1 đọc lại sẽ thấy số dư mới nhất:
SELECT balance FROM bank_accounts WHERE id = 1; -- 1300.00


-- ============================================================================
-- THỰC HÀNH 3: PESSIMISTIC LOCKING (Khóa bi quan với SELECT FOR UPDATE)
-- Ngăn ngừa Race Condition khi chuyển tiền / trừ kho hàng.
-- ============================================================================

-- [SESSION 1] Bước 3.1: Khóa dòng của Alice để kiểm tra số dư và trừ tiền
BEGIN;
SELECT * FROM bank_accounts WHERE id = 1 FOR UPDATE;
-- 👉 Dòng id = 1 hiện tại bị gắn khóa Exclusive Row-level Lock (X-Lock).

    -- [SESSION 2] Bước 3.2: Thử cập nhật dòng id = 1 cùng lúc
 
    -- ⏳ QUAN SÁT: Lệnh này bị TREO NGAY LẬP TỨC (Waiting for lock...)
    -- PostgreSQL không cho Session 2 đụng vào dòng đang bị khóa bởi Session 1.

-- [SESSION 1] Bước 3.3: Session 1 hoàn tất giao dịch
UPDATE bank_accounts SET balance = balance - 300 WHERE id = 1;
COMMIT;

    -- [SESSION 2] Bước 3.4: Ngay sau khi Session 1 COMMIT, Sess   BEGIN;
    UPDATE bank_accounts SET balance = balance + 100 WHERE id = 1;ion 2 TỰ ĐỘNG CHẠY TIẾP!
    COMMIT;

-- Kiểm tra kết quả: Cả 2 phép toán đều được thực thi tuần tự an toàn tuyệt đối, không mất mát tiền!
SELECT * FROM bank_accounts WHERE id = 1;


-- ============================================================================
-- THỰC HÀNH 4: TÁI HIỆN DEADLOCK 100% THÀNH CÔNG (Tranh chấp tài nguyên chéo)
-- ============================================================================
-- Kịch bản: 
-- Session 1: Chuyển tiền từ Alice (id=1) sang Bob (id=2).
-- Session 2: Chuyển tiền từ Bob (id=2) sang Alice (id=1).
-- Nếu code không sắp xếp thứ tự ID khi khóa, Deadlock sẽ bùng nổ!

-- [SESSION 1] Khóa Alice trước:
BEGIN;
UPDATE bank_accounts SET balance = balance - 50 WHERE id = 1;
-- (Thành công, Alice bị khóa)

    -- [SESSION 2] Khóa Bob trước:
    BEGIN;
    UPDATE bank_accounts SET balance = balance - 50 WHERE id = 2;
    -- (Thành công, Bob bị khóa)

    -- [SESSION 2] Tiếp tục đòi trừ tiền của Alice (id=1):
    UPDATE bank_accounts SET balance = balance + 50 WHERE id = 1;
    -- ⏳ Session 2 bị BLOCK vì Alice đang bị Session 1 giữ khóa!

-- [SESSION 1] Tiếp tục đòi cộng tiền cho Bob (id=2):
UPDATE bank_accounts SET balance = balance + 50 WHERE id = 2;

-- 💥 BÙNG NỔ DEADLOCK!
-- Sau đúng 1 giây (deadlock_timeout), PostgreSQL phát hiện chu trình phụ thuộc (Cycle):
-- Session 1 chờ Session 2, và Session 2 chờ Session 1.
-- Postgres sẽ hy sinh (abort) 1 trong 2 transaction và bắn lỗi:
-- ❌ ERROR: deadlock detected
-- ❌ DETAIL: Process 123 waits for ShareLock on transaction 456; blocked by process 789...
-- ❌ HINT: See server log for query details.

-- Dọn dẹp cả 2 session:
ROLLBACK; -- Ở session bị abort
COMMIT;   -- Ở session còn lại sống sót


-- ============================================================================
-- THỰC HÀNH 5: OPTIMISTIC LOCKING (Khóa lạc quan với cột Version)
-- Giải pháp hiệu năng cao không làm block database.
-- ============================================================================

-- Reset dữ liệu Alice
UPDATE bank_accounts SET balance = 1000.00, version = 1 WHERE id = 1;

-- Ứng dụng đọc dữ liệu về bộ nhớ:
-- Thread A & Thread B cùng đọc: id = 1, balance = 1000.00, version = 1

-- Thread A muốn trừ 100:
UPDATE bank_accounts 
SET balance = 900.00, version = version + 1 
WHERE id = 1 AND version = 1;
-- 👉 UPDATE 1 (Thành công! version nhảy lên 2)

-- Thread B chạy chậm hơn 5ms, cũng muốn trừ 200 dựa trên dữ liệu cũ (version = 1):
UPDATE bank_accounts 
SET balance = 800.00, version = version + 1 
WHERE id = 1 AND version = 1;
-- 👉 UPDATE 0 (Thất bại! Số dòng ảnh hưởng là 0 vì version hiện tại đã là 2)

-- Backend kiểm tra: Nếu rows_affected == 0 -> Bắn OptimisticLockException và cho retry!
SELECT * FROM bank_accounts WHERE id = 1;

# 🧪 Database Hands-on Labs & Battleground (Phòng Thực Hành CSDL)

Thư mục này chứa toàn bộ các kịch bản thực hành (Hands-on SQL Labs) tương ứng với 4 chuyên đề nâng cao trong [`more-ab-db/`](../). Mỗi bài lab được thiết kế để bạn có thể copy-paste và chạy trực tiếp, tái hiện 100% các lỗi kinh điển trong hệ thống Backend (Deadlock, Read Phenomena, Lock Contention, Slow Queries).

---

## 🚀 Hướng Dẫn Chuẩn Bị Môi Trường (Setup in 1 Minute)

Toàn bộ các bài lab sử dụng container **PostgreSQL 17** có sẵn trong thư mục [`docker-practice`](../../docker-practice).

### Bước 1: Khởi động PostgreSQL Container
Mở terminal tại thư mục gốc của repository:
```bash
# Khởi động PostgreSQL chạy ngầm
docker compose -f docker-practice/docker-compose.yml up -d
```

### Bước 2: Kết nối vào Database
Có 2 cách kết nối:

#### Cách 1: Sử dụng Terminal psql (Khuyên dùng cho bài Deadlock)
Mở 2 cửa sổ Terminal cạnh nhau (chia đôi màn hình):
```bash
# Terminal 1 (Session 1):
docker exec -it dev_postgres_app psql -U postgres -d shop_db

# Terminal 2 (Session 2):
docker exec -it dev_postgres_app psql -U postgres -d shop_db
```

#### Cách 2: Sử dụng GUI Client (DBeaver, DataGrip, TablePlus, Navicat)
- **Host**: `localhost`
- **Port**: `5433` (được ánh xạ từ 5432 trong docker-compose)
- **User**: `postgres`
- **Password**: `mysecretpassword`
- **Database**: `shop_db`

---

## 📚 Danh Mục Các Bài Lab

```
┌────────────────────────────────────────────────────────────────────────┐
│                        BẢN ĐỒ THỰC HÀNH CSDL                           │
├────────────────────────────────┬───────────────────────────────────────┤
│ 🧪 File Script                 │ Mục Tiêu Thực Hành Cốt Lõi             │
├────────────────────────────────┼───────────────────────────────────────┤
│ 1. lab01_transactions_...sql  │ Tái hiện Dirty/Phantom Read, Deadlock, │
│                                │ Pessimistic vs Optimistic Locking     │
│ 2. lab02_normalization_...sql  │ Tái hiện 3 Anomalies, Chuẩn hóa 3NF,  │
│                                │ Benchmark Normal vs Denormalized      │
│ 3. lab03_failure_...sql        │ Truy tìm connection kẹt, Kill backend, │
│                                │ Khóa bảng do DDL, Xử lý Bloat & VACUUM│
│ 4. lab04_profiling_...sql      │ Sinh 1.000.000 records, Mổ xẻ EXPLAIN │
│                                │ ANALYZE, Bật pg_stat_statements       │
└────────────────────────────────┴───────────────────────────────────────┘
```

1. ⚡ **[`lab01_transactions_and_deadlocks.sql`](./lab01_transactions_and_deadlocks.sql)**:
   - Tái hiện **Non-Repeatable Read** và **Serialization Anomaly**.
   - Chứng minh cơ chế bảo vệ snapshot của `REPEATABLE READ`.
   - Cố tình tạo **Deadlock giữa 2 Session** và quan sát PostgreSQL ngắt kết nối với mã lỗi `40P01`.
   - Thực hành **Pessimistic Locking** (`SELECT FOR UPDATE`) và **Optimistic Locking** (`version` column).

2. 📐 **[`lab02_normalization_vs_denorm.sql`](./lab02_normalization_vs_denorm.sql)**:
   - Tái hiện 3 thảm họa dữ liệu trên bảng chưa chuẩn hóa (UNF): **Insertion**, **Update**, **Deletion Anomaly**.
   - Thực thi phân rã schema đạt chuẩn **3NF** với toàn vẹn tham chiếu.
   - **Benchmark thực chiến**: So sánh hiệu năng câu query phân tích giữa schema 3NF (`JOIN` 4 bảng) và schema Denormalized (`JSONB` / precomputed fields) trên tập dữ liệu 100.000 bản ghi.

3. 🛡️ **[`lab03_failure_troubleshooting.sql`](./lab03_failure_troubleshooting.sql)**:
   - Chẩn đoán tình trạng **Connection Pool Exhaustion** do các giao dịch bị kẹt `idle in transaction`.
   - Sử dụng bảng hệ thống `pg_stat_activity` và `pg_locks` để truy lùng PID đang giữ khóa.
   - Phân biệt giải cứu bằng `pg_cancel_backend(pid)` và `pg_terminate_backend(pid)`.
   - Tái hiện thảm họa: Một câu `ALTER TABLE` chờ khóa làm tắc nghẽn toàn bộ các câu `SELECT` theo sau.

4. 📊 **[`lab04_profiling_explain_analyze.sql`](./lab04_profiling_explain_analyze.sql)**:
   - Sinh **1.000.000 bản ghi mẫu** trong vòng 5 giây bằng hàm `generate_series()`.
   - Mổ xẻ từng chỉ số của `EXPLAIN (ANALYZE, BUFFERS)`: Cost, Execution Time, Shared Hit Blocks.
   - So sánh trực quan tốc độ giữa: `Seq Scan`, `Index Scan`, `Bitmap Heap Scan` và `Index Only Scan`.
   - Kích hoạt extension `pg_stat_statements` để tìm **Top Slow Queries** của database.

---

## 🧹 Dọn Dẹp Sau Khi Thực Hành
Mỗi file lab đều có sẵn lệnh `DROP TABLE IF EXISTS ...` ở đầu file để bạn có thể chạy lại từ đầu bất cứ lúc nào. Nếu muốn làm sạch toàn bộ dữ liệu container:
```bash
docker compose -f docker-practice/docker-compose.yml down -v
docker compose -f docker-practice/docker-compose.yml up -d
```

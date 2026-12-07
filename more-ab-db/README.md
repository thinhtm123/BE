# 🗄️ Chuyên Đề: Database Nâng Cao (More About Databases)

Thư mục này tập hợp các kiến thức chuyên sâu về cơ sở dữ liệu quan hệ (RDBMS) và hệ thống phân tán dành cho Backend Engineer, kết hợp chặt chẽ giữa **Lý thuyết kiến trúc cốt lõi** và **Phòng thực hành chiến đấu (Hands-on Labs)**.

---

## 📚 Danh Mục Tài Liệu Lý Thuyết

1. ⚡ **[01. Database Transactions (Nâng Cao)](./01_database_transactions_advanced.md)**
   - ACID, 4 cấp độ Transaction Isolation (Read Uncommitted ➔ Serializable).
   - Các hiện tượng tranh chấp (Dirty Read, Non-repeatable Read, Phantom Read, Serialization Anomaly).
   - Pessimistic vs Optimistic Locking, Deadlock Detection & Graph.
   - Giao dịch phân tán (2PC, SAGA Pattern, Outbox Pattern).

2. 📐 **[02. Database Normalization & Nghệ Thuật Denormalization](./02_database_normalization.md)**
   - 3 Thảm họa dữ liệu trên bảng chưa chuẩn hóa (Insertion, Update, Deletion Anomaly).
   - Các dạng chuẩn cốt lõi (1NF ➔ 2NF ➔ 3NF ➔ BCNF) và Functional Dependencies.
   - Khi nào và tại sao cần Denormalization? Trade-offs giữa Data Integrity và Read Throughput.

3. 🛡️ **[03. Database Failure Modes (Các Chế Độ Lỗi CSDL)](./03_database_failure_modes.md)**
   - Phân loại 4 nhóm sự cố: Connection Exhaustion, Lock Contention, Data Corruption / Storage Full, Crash / Partitioning.
   - Chiến lược RPO / RTO và kiến trúc dự phòng (Replication, Auto-failover, Quorum).

4. 📊 **[04. Profiling Performance (Phân Tích & Đo Lường Hiệu Năng CSDL)](./04_profiling_performance.md)**
   - Phân biệt Monitoring vs Tracing vs Profiling.
   - 4 Trụ cột tài nguyên: CPU, RAM, Disk I/O, Network.
   - Mổ xẻ `EXPLAIN (ANALYZE, BUFFERS)` và cách đọc Flame Graph.
   - Quy trình tối ưu truy vấn chuẩn mực.

---

## 🧪 Phòng Thực Hành Thực Chiến (Hands-on Labs)

👉 Toàn bộ mã nguồn thực hành có thể copy-paste và chạy trực tiếp trên PostgreSQL tại: **[`more-ab-db/labs/`](./labs/README.md)**

* 🔬 **[Lab 01: Transactions, Isolation Levels & Deadlocks](./labs/lab01_transactions_and_deadlocks.sql)**: Tái hiện Read Phenomena và Deadlock giữa 2 Session.
* 🔬 **[Lab 02: Normalization & Benchmark Denormalization](./labs/lab02_normalization_vs_denorm.sql)**: Tái hiện 3 Anomalies và benchmark 100.000 dòng dữ liệu.
* 🔬 **[Lab 03: Failure Troubleshooting & Lock Contention](./labs/lab03_failure_troubleshooting.sql)**: Săn lùng kết nối kẹt, hủy câu lệnh, xử lý thảm họa khóa do DDL.
* 🔬 **[Lab 04: Profiling 1.000.000 Records & Slow Query Hunting](./labs/lab04_profiling_explain_analyze.sql)**: Mổ xẻ chi tiết các kỹ thuật quét dữ liệu và kích hoạt `pg_stat_statements`.

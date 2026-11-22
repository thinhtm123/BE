# 🌊 Apache Kafka: Kiến Trúc Distributed Event Log, Partition & Consumer Group

> **Apache Kafka** không phải là một hàng đợi xóa-sau-khi-đọc truyền thống — bản chất của Kafka là một **Distributed Commit Log (Nhật ký ghi nối đuôi phân tán)** siêu tốc.  
> Nhờ cơ chế ghi tuần tự trên đĩa (Sequential Disk I/O) và giao thức **Zero-Copy**, Kafka có thể xử lý hàng triệu sự kiện mỗi giây và cho phép nhiều hệ thống đọc lại dữ liệu lịch sử độc lập nhau.

---

## 🏛️ 1. Các Khái Niệm Cốt Lõi: Topic, Partition & Offset

1. **Topic:** Tên luồng sự kiện logic (tương tự như tên bảng trong DB, ví dụ: `orders.events`, `user.clicks`).
2. **Partition:** Một Topic được chia nhỏ thành nhiều **Partition** nằm rải rác trên nhiều máy chủ (**Brokers**) để **Scale chiều ngang**.
   - Mỗi Partition là một mảng ghi nối đuôi bất biến (**Append-only Log**).
   - Thứ tự sự kiện (**Ordering**) chỉ được đảm bảo tuyệt đối **bên trong 1 Partition**.
   - Khi Producer gửi tin có `Message Key` (ví dụ `user_id = 101`), Kafka băm Key đó (`hash(key) % num_partitions`) để **mọi sự kiện của cùng 1 user luôn rơi vào đúng 1 Partition**, giữ nguyên thứ tự!
3. **Offset:** Số thứ tự tăng dần (`0, 1, 2, 3...`) gán cho từng bản ghi trong một Partition. Consumer tự nhớ mình đang đọc tới Offset nào.

```
================================================================================
              CẤU TRÚC TOPIC, PARTITION & OFFSET TRONG APACHE KAFKA
================================================================================

 Topic: "order_events" (3 Partitions)
 ┌─────────────────────────────────────────────────────────────────────────┐
 │ Partition 0:  [ 0 ]──[ 1 ]──[ 2 ]──[ 3 ]──[ 4 ]──► (Append Only)       │
 │ Partition 1:  [ 0 ]──[ 1 ]──[ 2 ]──►                                   │
 │ Partition 2:  [ 0 ]──[ 1 ]──[ 2 ]──[ 3 ]──►                            │
 └─────────────────────────────────────────────────────────────────────────┘
                   ▲                    ▲
                   │ (Offset = 0)       │ (Offset = 3 - Consumer đang đọc)
```

---

## 👥 2. Consumer Group & Quy Tắc Scale Song Song

**Consumer Group** là tập hợp các instance Consumer cùng chia nhau xử lý một Topic:
- **Trong cùng 1 Consumer Group:** Mỗi Partition tại một thời điểm chỉ được đọc bởi **tối đa 1 Consumer** trong nhóm đó.
  - *Quy tắc vàng:* Nếu Topic có **3 Partitions**, bạn chỉ scale được tối đa **3 Consumers** chạy song song trong cùng 1 Group. Consumer thứ 4 thêm vào sẽ bị ngồi chơi (Idle)!
- **Khác Consumer Group:** Nhóm A (Email Service) và Nhóm B (Analytics Service) có **Offset độc lập hoàn toàn** — cả 2 nhóm đều đọc được toàn bộ dữ liệu của cùng một Topic mà không ảnh hưởng nhau.

```mermaid
flowchart LR
    classDef prod fill:#1e293b,stroke:#475569,stroke-width:2px,color:#fff;
    classDef part fill:#b45309,stroke:#f59e0b,stroke-width:2px,color:#fff;
    classDef grpA fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;
    classDef grpB fill:#1d4ed8,stroke:#3b82f6,stroke-width:2px,color:#fff;

    Prod["⚙️ Order Service (Key: order_id)"]:::prod
    P0["📜 Partition 0"]:::part
    P1["📜 Partition 1"]:::part
    P2["📜 Partition 2"]:::part

    A1["👷 Group A - Consumer 1"]:::grpA
    A2["👷 Group A - Consumer 2"]:::grpA
    B1["📊 Group B - Analytics (Đọc cả 3)"]:::grpB

    Prod --> P0
    Prod --> P1
    Prod --> P2

    P0 --> A1
    P1 --> A1
    P2 --> A2

    P0 -.-> B1
    P1 -.-> B1
    P2 -.-> B1
```

---

## ⚡ 3. Tại Sao Kafka Nhanh Đáng Kinh Ngạc?

1. **Sequential Disk I/O:** Ghi nối đuôi vào cuối file trên ổ đĩa (SSD/HDD) nhanh tương đương truy cập RAM ngẫu nhiên vì đầu đọc không phải nhảy tìm vị trí (No random seek).
2. **OS Page Cache:** Kafka không tự quản lý cache trên JVM Heap (tránh GC Pause) mà tận dụng thẳng Page Cache của nhân Linux.
3. **Zero-Copy (`sendfile` system call):** Chuyển dữ liệu trực tiếp từ Page Cache sang Network Socket Card mà không cần copy qua bộ nhớ User Space của ứng dụng.
4. **Batching & Compression:** Gom hàng trăm message nhỏ thành 1 Batch rồi nén (`lz4`, `zstd`, `snappy`) trước khi gửi qua mạng.

---

## 🛡️ 4. Độ Tin Cậy & Cấu Hình Sống Còn (Production Settings)

```mermaid
sequenceDiagram
    autonumber
    participant Prod as ⚙️ Producer (acks=all)
    participant Lead as 👑 Partition Leader (Broker 1)
    participant Fol1 as 👥 Follower 1 (ISR)
    participant Fol2 as 👥 Follower 2 (ISR)

    Prod->>Lead: Gửi Batch Message (Partition 0)
    Lead->>Lead: Ghi vào Local Log (Offset 105)
    Lead->>Fol1: Replicate dữ liệu sang Follower 1
    Lead->>Fol2: Replicate dữ liệu sang Follower 2
    Fol1-->>Lead: Xác nhận đã ghi xong
    Fol2-->>Lead: Xác nhận đã ghi xong
    Note over Lead,Fol2: Đạt đủ min.insync.replicas (ISR)
    Lead-->>Prod: Trả về ACK thành công (Không mất tin nếu Broker 1 chết)
```

- **`acks=all` (hoặc `-1`) + `min.insync.replicas=2`:** Producer chỉ nhận thông báo thành công khi cả Leader và ít nhất 1 Follower trong tập **ISR (In-Sync Replicas)** đã ghi xong dữ liệu. Đảm bảo không mất tin ngay cả khi Broker Leader sập nguồn đột ngột.
- **`enable.idempotence=true`:** Tránh ghi trùng tin nhắn khi Producer tự động Retry do rớt mạng lúc chờ ACK.
- **Consumer Offset Commit:** Nên Commit Offset **sau khi đã xử lý xong nghiệp vụ & lưu DB** (Manual Commit) thay vì Auto-Commit định kỳ để tránh mất dữ liệu khi Consumer crash giữa chừng.

---

## 📚 5. Tài Liệu Liên Quan
- [Message Brokers Overview](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/01_message_brokers_overview.md)
- [RabbitMQ Architecture](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/02_rabbitmq_architecture.md)
- [Database Transactions & Outbox Pattern](file:///Users/thinhnguyen/DEVELOP/BE/more-ab-db/01_database_transactions_advanced.md)

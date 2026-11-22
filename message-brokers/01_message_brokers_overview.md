# 📬 Message Brokers: Giao Tiếp Bất Đồng Bộ, Mô Hình Queue vs Pub/Sub & Độ Tin Cậy

> **Message Broker** là thành phần trung gian giúp các dịch vụ Backend giao tiếp **bất đồng bộ (Asynchronous)** và **tách rời phụ thuộc (Decoupling)**.  
> Thay vì gọi HTTP trực tiếp và bắt người dùng chờ đợi xử lý nặng (gửi email, xuất PDF, xử lý thanh toán), Producer đẩy sự kiện vào Broker rồi phản hồi ngay lập tức, để Consumer xử lý nền theo tốc độ chịu tải của mình.

---

## 🏛️ 1. Tại Sao Hệ Thống Backend Cần Message Broker?

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                  4 GIÁ TRỊ CỐT LÕI CỦA MESSAGE BROKER                        │
├──────────────────────────────────────┬───────────────────────────────────────┤
│ 1. ASYNC & GIẢM LATENCY              │ 2. DECOUPLING (Tách Rời Phụ Thuộc)    │
│ • API Đặt hàng trả về 200 OK sau     │ • Order Service không cần biết có     │
│   20ms thay vì chờ 3s gửi Mail/SMS.  │   bao nhiêu service đang nghe sự kiện.│
├──────────────────────────────────────┼───────────────────────────────────────┤
│ 3. TRAFFIC SPIKE BUFFERING           │ 4. FAULT TOLERANCE & RETRY            │
│ • Flash Sale 100.000 req/s đổ vào    │ • Consumer sập vẫn không mất tin;     │
│   Queue làm bộ đệm, DB xử lý từ từ   │   khi sống lại tự lấy tin xử lý tiếp. │
│   không bị sập (Load Leveling).      │                                       │
└──────────────────────────────────────┴───────────────────────────────────────┘
```

---

## 🔀 2. Hai Mô Hình Truyền Tin Cốt Lõi: Point-to-Point (Queue) vs Pub/Sub

### 2.1. Point-to-Point (Message Queue)
- **Cơ chế:** Một tin nhắn chỉ được xử lý bởi **DUY NHẤT 1 Consumer** trong nhóm Worker.
- **Ứng dụng:** Chia việc nặng (Resize ảnh, gửi hóa đơn điện tử, trừ kho) để tăng tốc xử lý song song (Competing Consumers).

### 2.2. Publish / Subscribe (Pub/Sub)
- **Cơ chế:** Producer phát 1 sự kiện (`OrderCreated`), **NHIỀU Subscriber khác nhau** cùng nhận được bản sao của sự kiện đó để làm các việc độc lập (Email Service gửi mail, Analytics Service ghi log, Loyalty Service cộng điểm).

```
================================================================================
              POINT-TO-POINT (QUEUE) VS PUBLISH-SUBSCRIBE (PUB/SUB)
================================================================================

 [ POINT-TO-POINT QUEUE ]                 [ PUBLISH / SUBSCRIBE ]
                                                    ┌──► [ 📧 Email Service ]
 [ Producer ] ──► [ 📦 Queue ] ──┬──► Worker 1      │
                 (1 tin / 1 máy) └──► Worker 2   [ Topic ] ──► [ 📊 Analytics ]
                                                    │
                                                    └──► [ 🎁 Loyalty Service ]
```

```mermaid
flowchart LR
    classDef prod fill:#1e293b,stroke:#475569,stroke-width:2px,color:#fff;
    classDef broker fill:#b45309,stroke:#f59e0b,stroke-width:2px,color:#fff;
    classDef cons fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;

    P["⚙️ Order Service (Producer)"]:::prod
    Topic["📬 Topic: OrderCreated"]:::broker
    C1["📧 Email Worker"]:::cons
    C2["🎁 Loyalty Worker"]:::cons
    C3["📊 Analytics Worker"]:::cons

    P -->|"Publish 1 Event"| Topic
    Topic -->|"Nhận bản sao"| C1
    Topic -->|"Nhận bản sao"| C2
    Topic -->|"Nhận bản sao"| C3
```

---

## 🛡️ 3. Delivery Guarantees & Cơ Chế Xử Lý Lỗi (DLQ, Backpressure)

### 3.1. 3 Cấp độ đảm bảo giao nhận (Delivery Guarantees)
1. **At-Most-Once (Tối đa 1 lần):** Bắn rồi quên (*Fire and Forget*). Nhanh nhất nhưng có thể **mất tin** nếu mạng rớt (phù hợp log không quan trọng, metrics).
2. **At-Least-Once (Ít nhất 1 lần — Tiêu chuẩn thực chiến):** Đảm bảo **không bao giờ mất tin** nhờ cơ chế Retry & Acknowledgement (`Ack`). Nhược điểm: Có thể gửi trùng tin khi rớt mạng lúc trả Ack ➔ **Bắt buộc Consumer phải thiết kế Idempotent** (xử lý 2 lần cho kết quả như 1 lần).
3. **Exactly-Once (Đúng 1 lần):** Khó và đắt đỏ nhất (thường kết hợp Idempotent Producer + Transaction nội bộ như Kafka Transactions).

### 3.2. Dead Letter Queue (DLQ) & Backpressure
- **Dead Letter Queue (Hàng đợi thư chết):** Khi 1 message bị lỗi dữ liệu (Poison Pill) và Consumer retry 3–5 lần vẫn thất bại, thay vì kẹt mãi chặn các tin phía sau, Broker sẽ đẩy tin lỗi đó sang **DLQ** để Dev kiểm tra và xử lý riêng.
- **Backpressure (Áp lực ngược):** Khi Producer bắn 50.000 tin/s nhưng Consumer chỉ xử lý được 5.000 tin/s, Consumer phải dùng cơ chế giới hạn lượng tin kéo về (`Prefetch Count` trong RabbitMQ hoặc `Pull` chủ động trong Kafka) để tránh tràn RAM (OOM).

---

## ⚖️ 4. So Sánh Nhanh: Khi Nào Chọn RabbitMQ vs Apache Kafka?

| Tiêu Chí | 🐇 RabbitMQ (Traditional Message Broker) | 🌊 Apache Kafka (Distributed Event Log) |
| :--- | :--- | :--- |
| **Triết lý thiết kế** | **Smart Broker / Dumb Consumer:** Broker lo toàn bộ routing phức tạp, đẩy tin (Push) cho Consumer. | **Dumb Broker / Smart Consumer:** Broker chỉ ghi nối đuôi vào Log siêu nhanh, Consumer tự kéo (Pull) theo Offset. |
| **Vòng đời tin nhắn** | Consumer xử lý xong + `Ack` ➔ **Xóa khỏi Queue**. | Lưu trữ trên đĩa theo thời gian (ví dụ 7 ngày) ➔ **Có thể đọc lại (Replay)**. |
| **Thứ tự (Ordering)** | Đảm bảo trong 1 Queue với 1 Consumer (dễ mất thứ tự nếu nhiều Consumer). | Đảm bảo **tuyệt đối trong từng Partition**. |
| **Thông lượng (Throughput)** | Vài chục nghìn msg/giây (ổn cho đa số web app). | **Hàng trăm nghìn đến hàng triệu msg/giây**. |
| **Trường hợp dùng chuẩn** | Task Queue (gửi mail, tạo file), cần **Routing phức tạp**, Retry delay, Priority Queue. | **Event Streaming**, Log Aggregation, CDC (Debezium), Event-Driven Microservices quy mô lớn. |

---

## 📚 5. Tài Liệu Liên Quan
- [RabbitMQ Architecture](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/02_rabbitmq_architecture.md)
- [Apache Kafka Architecture](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/03_kafka_architecture.md)
- [Database Transactions & Outbox Pattern](file:///Users/thinhnguyen/DEVELOP/BE/more-ab-db/01_database_transactions_advanced.md)

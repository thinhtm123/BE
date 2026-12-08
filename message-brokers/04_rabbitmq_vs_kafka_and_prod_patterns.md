# ⚔️ RabbitMQ vs Apache Kafka & Các Mẫu Kiến Trúc Production (Idempotency, DLQ, Outbox)

> Sau khi đã hiểu cơ chế bên trong của **RabbitMQ** (Bài 2) và **Apache Kafka** (Bài 3), câu hỏi quan trọng nhất trong các buổi phỏng vấn Backend Senior & thiết kế hệ thống là:
> 1. **Khi nào chọn RabbitMQ, khi nào chọn Kafka?**
> 2. **Làm sao đảm bảo KHÔNG mất tin nhắn và KHÔNG xử lý trùng (ví dụ: trừ tiền khách 2 lần) khi mạng chập chờn hoặc Server sập?**

---

## 🥊 1. Triết Lý Kiến Trúc: Smart Broker (RabbitMQ) vs Dumb Broker (Kafka)

Sự khác biệt lớn nhất giữa hai "ông lớn" này không nằm ở tốc độ, mà nằm ở **triết lý thiết kế**:

```
┌──────────────────────────────────────────┐   ┌──────────────────────────────────────────┐
│     🐇 RABBITMQ: SMART BROKER            │   │       🌊 KAFKA: DUMB BROKER              │
│        (DUMB CONSUMER)                   │   │         (SMART CONSUMER)                 │
├──────────────────────────────────────────┤   ├──────────────────────────────────────────┤
│ • Broker rất "thông minh": tự định tuyến │   │ • Broker cực "đơn giản": chỉ ghi nối     │
│   phức tạp qua Exchange, tự theo dõi     │   │   đuôi tuần tự vào Partition Log.        │
│   trạng thái từng tin nhắn (Ack/Nack).   │   │ • Consumer tự quyết định tốc độ kéo      │
│ • Cơ chế PUSH: Broker chủ động đẩy tin   │   │   tin (PULL) và tự nhớ vị trí Offset.    │
│   xuống Consumer.                        │   │ • Đọc xong KHÔNG XÓA: lưu theo thời gian │
│ • Đọc xong (Ack) ➔ XÓA khỏi Queue!       │   │   (7 ngày / vĩnh viễn) ➔ Đọc lại được!   │
└──────────────────────────────────────────┘   └──────────────────────────────────────────┘
```

```mermaid
graph LR
    classDef prod fill:#1e293b,stroke:#64748b,stroke-width:2px,color:#fff,font-weight:bold
    classDef rabbit fill:#9a3412,stroke:#f97316,stroke-width:2px,color:#fff,font-weight:bold
    classDef kafka fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef cons fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    subgraph RABBIT_FLOW ["🐇 MÔ HÌNH RABBITMQ (PUSH & XÓA SAU ACK)"]
        RP["⚙️ Producer"]:::prod
        RB["🔀 Smart Broker<br/>(Exchange + Queue Tracking)"]:::rabbit
        RC["👷 Consumer<br/>(Nhận tin ➔ Ack ➔ Xóa tin)"]:::cons
        RP -->|"Publish + Routing Key"| RB
        RB -->|"PUSH Tin nhắn"| RC
    end

    subgraph KAFKA_FLOW ["🌊 MÔ HÌNH APACHE KAFKA (PULL & LƯU LOG)"]
        KP["⚙️ Producer"]:::prod
        KB["📚 Dumb Broker<br/>(Append-only Partition Log)"]:::kafka
        KC["👷 Smart Consumer<br/>(Tự PULL & Quản lý Offset)"]:::cons
        KP -->|"Append + Key"| KB
        KC -->|"PULL theo tốc độ riêng"| KB
    end
```

### 📊 Bảng So Sánh Quyết Định Kiến Trúc

| Tiêu chí | 🐇 RabbitMQ | 🌊 Apache Kafka |
| :--- | :--- | :--- |
| **Mô hình cốt lõi** | Message Queue (Hàng đợi truyền thống) | Distributed Event Log (Nhật ký sự kiện) |
| **Cơ chế phân phối** | **Push** (Broker đẩy xuống Consumer) | **Pull** (Consumer chủ động kéo về theo batch) |
| **Lưu trữ tin nhắn** | Xóa ngay sau khi Consumer gửi `ACK` | Giữ lại theo chính sách (VD: 7 ngày, 100GB) — **Replay được!** |
| **Định tuyến (Routing)** | Cực kỳ mạnh (`Direct`, `Topic`, `Fanout`, `Headers`) | Đơn giản (Gửi thẳng vào `Topic` + `Partition Key`) |
| **Thông lượng (Throughput)** | Hàng chục nghìn msg/giây (~20k – 50k/s) | Hàng triệu msg/giây (~1M+/s nhờ Zero-Copy) |
| **Thứ tự (Ordering)** | Chỉ giữ tốt khi có 1 Consumer (dễ vỡ nếu retry) | Đảm bảo tuyệt đối **trong cùng 1 Partition** |
| **Tình huống chọn chuẩn** | Gửi Email/SMS, xử lý job nền nặng, cần định tuyến phức tạp, ưu tiên tin nhắn (Priority Queue), Delay Queue | Event Streaming thời gian thực, Log/Metrics tập trung, Event Sourcing, CDC (Debezium), nhiều service cùng đọc lại lịch sử |

---

## 🛡️ 2. Bài Toán Production Số 1: Idempotent Consumer (Chống Xử Lý Trùng)

Trong hệ thống phân tán thực tế, gần như mọi Broker đều chạy ở mức **At-Least-Once Delivery** (đảm bảo ít nhất 1 lần). Nghĩa là **tin nhắn CHẮC CHẮN SẼ CÓ LÚC BỊ GỬI TRÙNG** (ví dụ: Consumer trừ tiền xong, chuẩn bị gửi `ACK` thì rớt mạng ➔ Broker gửi lại tin đó lần 2!).

### Giải pháp: Idempotency Key (Bảng `processed_events`)

Một Consumer đạt chuẩn **Idempotent** nghĩa là: *Dù nhận cùng 1 tin nhắn `event_id = evt_999` một lần hay 10 lần, kết quả trong Database vẫn chỉ thay đổi đúng 1 lần duy nhất.*

```
[ 📬 Broker ] ──(1. Gửi event_id: evt_999)──▶ [ ⚙️ Payment Consumer ]
                                                       │
                                                       ▼ (2. Mở 1 Transaction DB duy nhất)
                                              ┌────────────────────────────────────────┐
                                              │ BEGIN;                                 │
                                              │ INSERT INTO processed_events(evt_999)  │
                                              │ -- Nếu trùng PRIMARY KEY -> BỎ QUA!    │
                                              │ UPDATE accounts SET balance = ...      │
                                              │ COMMIT;                                │
                                              └────────────────────────────────────────┘
                                                       │
                                                       ▼ (3. Chỉ gửi ACK sau khi COMMIT xong)
[ 📬 Broker ] ◀────────────(ACK)────────────── [ ⚙️ Payment Consumer ]
```

```mermaid
sequenceDiagram
    autonumber
    participant Broker as 📬 Message Broker
    participant Cons as ⚙️ Payment Consumer
    participant DB as 🗄️ PostgreSQL

    Note over Broker,DB: LẦN 1: XỬ LÝ THÀNH CÔNG NHƯNG RỚT MẠNG TRƯỚC KHI ACK
    Broker->>Cons: Gửi Message (event_id = evt_999, amount = 500)
    Cons->>DB: BEGIN và INSERT INTO processed_events VALUES (evt_999)
    Cons->>DB: UPDATE accounts SET balance = balance - 500
    DB-->>Cons: COMMIT Thành công
    Note over Broker,Cons: Mạng đứt đột ngột, Broker KHÔNG nhận được ACK!

    Note over Broker,DB: LẦN 2: BROKER GỬI LẠI CÙNG TIN NHẮN (DUPLICATE)
    Broker->>Cons: Gửi lại Message (event_id = evt_999, amount = 500)
    Cons->>DB: INSERT INTO processed_events VALUES (evt_999)
    DB-->>Cons: Lỗi Unique Constraint (evt_999 đã tồn tại!)
    Note over Cons: Phát hiện tin trùng ➔ KHÔNG trừ tiền nữa!
    Cons-->>Broker: Gửi ACK để xóa tin nhắn trùng an toàn
```

---

## ☠️ 3. Bài Toán Production Số 2: Poison Pill, Retry & Dead Letter Queue (DLQ)

**Poison Pill (Viên thuốc độc)** là một tin nhắn bị lỗi dữ liệu (ví dụ: JSON sai cú pháp, `user_id` không tồn tại) khiến Consumer cứ đọc là văng Exception.
- ❌ **Cách làm ngây thơ**: Ném lại vào đầu hàng đợi để xử lý ngay lập tức ➔ Tạo vòng lặp vô tận (Infinite Retry Loop), ăn 100% CPU và làm **tắc nghẽn toàn bộ các tin nhắn hợp lệ phía sau**!
- ✅ **Kiến trúc chuẩn Production**: **Exponential Backoff Retry + Dead Letter Queue (DLQ / DLT)**.

```
[ Main Queue ] ──▶ [ Consumer ] ──(Lỗi lần 1)──▶ [ Retry Queue 1 (Đợi 5s) ]  ──┐
                        ▲                                                      │
                        ├──────────(Lỗi lần 2)──▶ [ Retry Queue 2 (Đợi 30s) ] ─┤
                        └──────────────────────────────────────────────────────┘
                        │
                   (Lỗi lần 3 -> Hết lượt!)
                        ▼
               [ ☠️ Dead Letter Queue (DLQ) ] ──▶ Bắn cảnh báo Slack/PagerDuty
                                                  để Dev kiểm tra, sửa bug & Replay!
```

```mermaid
flowchart LR
    classDef main fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef worker fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold
    classDef retry fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef dlq fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold

    subgraph NORMAL_PATH ["LUỒNG XỬ LÝ CHÍNH"]
        MainQ["📥 Main Queue / Topic"]:::main
        Worker["⚙️ Consumer Service"]:::worker
        MainQ -->|"Đọc tin"| Worker
    end

    subgraph ERROR_HANDLING ["CƠ CHẾ CHỐNG POISON PILL"]
        RetryQ["⏳ Retry Queue (Backoff)<br/>Đợi 5s ➔ 30s ➔ 5m"]:::retry
        DLQ["☠️ Dead Letter Queue (DLQ)<br/>Cách ly tin lỗi + Alert Ops"]:::dlq
    end

    Worker -->|"Lỗi tạm thời (Mạng / Timeout)"| RetryQ
    RetryQ -->|"Hết TTL ➔ Đẩy lại thử"| MainQ
    Worker -->|"Quá 3 lần hoặc Lỗi Data"| DLQ
```

---

## 🔄 4. Bài Toán Production Số 3: Dual-Write & Transactional Outbox Pattern

Giả sử trong API `POST /orders`, bạn phải làm **2 việc**:
1. Lưu đơn hàng vào **PostgreSQL**.
2. Bắn sự kiện `OrderCreated` lên **Kafka / RabbitMQ**.

⚠️ **Thảm họa Dual-Write**: PostgreSQL và Kafka là **2 hệ thống độc lập** (không dùng chung Transaction):
- Nếu lưu DB xong rồi sập nguồn trước khi bắn lên Kafka ➔ **Có đơn hàng nhưng khách không bao giờ nhận được email / không trừ kho!**
- Nếu bắn lên Kafka trước rồi lưu DB bị Rollback ➔ **Đơn hàng không tồn tại nhưng kho vẫn bị trừ hàng!**

### ✅ Giải Pháp Chuẩn Công Nghiệp: Transactional Outbox Pattern

Không bắn thẳng lên Broker từ API! Thay vào đó, tạo thêm 1 bảng **`outbox_events`** nằm **ngay trong cùng PostgreSQL** và ghi cả 2 bảng trong **cùng 1 ACID Transaction**:

```
                     CÙNG 1 ACID TRANSACTION (TẤT CẢ HOẶC KHÔNG GÌ CẢ)
                    ┌────────────────────────────────────────────────┐
[ API Tạo Đơn ] ───▶│ 1. INSERT INTO orders (...)                    │
                    │ 2. INSERT INTO outbox_events (OrderCreated)    │
                    └───────────────────────┬────────────────────────┘
                                            │
                                            ▼ (Đọc bảng outbox_events)
                    [ 🚚 Message Relay (Polling Worker hoặc Debezium CDC) ]
                                            │
                                            ▼ (Đảm bảo bắn thành công mới đánh dấu SENT)
                    [ 📬 RabbitMQ / Apache Kafka ] ──▶ [ Các Microservices khác ]
```

```mermaid
graph LR
    classDef api fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef db fill:#312e81,stroke:#6366f1,stroke-width:2px,color:#fff,font-weight:bold
    classDef relay fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef broker fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    API["⚙️ Order Service API"]:::api

    subgraph POSTGRES_TX ["🗄️ POSTGRESQL (1 ACID TRANSACTION DUY NHẤT)"]
        OrdersTbl["📋 Bảng orders<br/>(Lưu đơn hàng)"]:::db
        OutboxTbl["📤 Bảng outbox_events<br/>(Trạng thái: PENDING)"]:::db
    end

    subgraph ASYNC_PIPELINE ["LUỒNG PHÁT TÁN SỰ KIỆN ĐÁNG TIN CẬY"]
        Relay["🚚 Outbox Relay / Debezium CDC<br/>(Đọc WAL hoặc Poll PENDING)"]:::relay
        Broker["📬 RabbitMQ / Kafka<br/>(Phân phát sang các Service)"]:::broker
    end

    API -->|"1. Ghi đồng thời"| OrdersTbl
    API -->|"1. Ghi đồng thời"| OutboxTbl
    OutboxTbl -->|"2. Thu thập sự kiện"| Relay
    Relay -->|"3. Publish (At-Least-Once)"| Broker
```

---

## ✅ Checklist Chọn & Dùng Message Broker Khi Đi Làm

- [ ] **Phân biệt đúng nhu cầu**: Cần hàng đợi việc nền, định tuyến phức tạp, xóa sau khi xử lý ➔ **RabbitMQ**. Cần lưu log sự kiện lớn, nhiều nhóm đọc lại lịch sử, throughput siêu cao ➔ **Kafka**.
- [ ] **Consumer luôn phải Idempotent**: Dùng `event_id` lưu vào DB/Redis để chặn xử lý trùng lặp.
- [ ] **Tắt Auto-Ack**: Chỉ gửi `ACK` (RabbitMQ) hoặc `Commit Offset` (Kafka) **sau khi** đã xử lý xong logic và lưu DB thành công.
- [ ] **Luôn cấu hình DLQ / DLT**: Cách ly Poison Pill để 1 tin nhắn lỗi không làm tắc nghẽn cả hệ thống.
- [ ] **Dùng Outbox Pattern** cho các nghiệp vụ tài chính/đơn hàng quan trọng để chống lỗi Dual-Write.

# 🐇 RabbitMQ: Kiến Trúc AMQP, Exchange Routing & Cơ Chế Ack/Nack

> **RabbitMQ** là một Message Broker mã nguồn mở triển khai giao thức **AMQP (Advanced Message Queuing Protocol)**.  
> Điểm mạnh nhất của RabbitMQ nằm ở khả năng **định tuyến thông điệp cực kỳ linh hoạt** thông qua mô hình **Exchange ➔ Binding ➔ Queue** và cơ chế kiểm soát tin nhắn tin cậy (**Publisher Confirms** & **Consumer Ack**).

---

## 🏛️ 1. Kiến Trúc Luồng Tin Nhắn Trong RabbitMQ

Trong RabbitMQ, **Producer KHÔNG BAO GIỜ gửi tin thẳng vào Queue**. Producer luôn gửi tin vào **Exchange**, sau đó Exchange dựa vào **Binding Key** và **Routing Key** để phân phối tin vào đúng các Queue.

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                     KIẾN TRÚC ĐỊNH TUYẾN CỦA RABBITMQ                        │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  [ Producer ]                                                                │
│       │ (Routing Key: "order.created")                                       │
│       ▼                                                                      │
│  ┌──────────────┐   Binding: "order.*"    ┌───────────────┐   ┌───────────┐  │
│  │   EXCHANGE   │────────────────────────►│ Queue: Email  │──►│ Consumer1 │  │
│  │   (Topic)    │                         └───────────────┘   └───────────┘  │
│  │              │   Binding: "order.#"    ┌───────────────┐   ┌───────────┐  │
│  └──────────────┘────────────────────────►│ Queue: Audit  │──►│ Consumer2 │  │
│                                           └───────────────┘   └───────────┘  │
└──────────────────────────────────────────────────────────────────────────────┘
```

```mermaid
flowchart LR
    classDef prod fill:#1e293b,stroke:#475569,stroke-width:2px,color:#fff;
    classDef ex fill:#b45309,stroke:#f59e0b,stroke-width:2px,color:#fff;
    classDef q fill:#1d4ed8,stroke:#3b82f6,stroke-width:2px,color:#fff;
    classDef cons fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;

    Prod["⚙️ Producer"]:::prod
    Ex["🔀 Exchange (AMQP Router)"]:::ex
    Q1["📥 Queue 1 (Email)"]:::q
    Q2["📥 Queue 2 (Inventory)"]:::q
    C1["👷 Email Worker"]:::cons
    C2["👷 Inventory Worker"]:::cons

    Prod -->|"Publish + Routing Key"| Ex
    Ex -->|"Binding Rule 1"| Q1
    Ex -->|"Binding Rule 2"| Q2
    Q1 -->|"Push + Ack"| C1
    Q2 -->|"Push + Ack"| C2
```

---

## 🔀 2. 4 Loại Exchange Cốt Lõi Trong RabbitMQ

| Loại Exchange | Cơ Chế Định Tuyến (Routing) | Ví Dụ Ứng Dụng Thực Tế |
| :--- | :--- | :--- |
| **Direct** | Khớp **chính xác 100%** `Routing Key == Binding Key`. | Gửi tác vụ cụ thể tới đúng worker: `routing_key = "payment_vnpay"`. |
| **Fanout** | Phát tán (Broadcast) bản sao tin nhắn tới **TẤT CẢ Queue** đang gắn với nó (bỏ qua Routing Key). | Khi user đăng ký mới -> phát cho cả Queue Gửi Mail, Queue Tạo Ví, Queue Thông Báo. |
| **Topic** | Khớp theo **Pattern (Wildcard)**: `*` thay cho 1 từ, `#` thay cho 0 hoặc nhiều từ (ngăn cách bởi dấu chấm `.`). | `order.vn.created` khớp với `order.*.created` hoặc `order.#`. |
| **Headers** | Định tuyến dựa trên cặp key-value trong **Message Headers** thay vì Routing Key. | Ít dùng hơn, dành cho rule lọc đa thuộc tính phức tạp. |

---

## 🛡️ 3. Cơ Chế Đảm Bảo Không Mất Dữ Liệu (Reliability)

Để đạt mức tin cậy cao nhất (**Zero Message Loss**) trong Production, cần bật đủ 3 lớp bảo vệ:

```mermaid
sequenceDiagram
    autonumber
    participant Prod as ⚙️ Producer
    participant RMQ as 🐇 RabbitMQ Broker
    participant Disk as 💾 Durable Storage
    participant Cons as 👷 Consumer

    Prod->>RMQ: Publish Message (delivery_mode = 2 Persistent)
    RMQ->>Disk: Ghi tin nhắn xuống ổ đĩa (Durable Queue)
    RMQ-->>Prod: Trả về Publisher Confirm (ACK)
    
    RMQ->>Cons: Push tin nhắn (Prefetch QoS = 10)
    Note over Cons: Thực thi nghiệp vụ (Xử lý đơn hàng)
    Cons-->>RMQ: Gửi Basic.Ack (Xác nhận đã xử lý xong)
    RMQ->>Disk: Xóa tin nhắn khỏi Queue an toàn
```

1. **Durability & Persistence:** Khai báo Exchange/Queue là `durable = true` và đánh dấu tin nhắn `delivery_mode = 2 (Persistent)` để tin nhắn không bị mất khi RabbitMQ khởi động lại.
2. **Manual Acknowledgement (`Manual Ack`):** Tắt `auto_ack`! Nếu Consumer vừa nhận tin xong mà bị crash giữa chừng trước khi kịp gửi `Basic.Ack`, RabbitMQ sẽ tự động **re-queue** (đẩy lại vào hàng đợi) để giao cho Consumer khác.
3. **Prefetch Count (`basic.qos`):** Đặt giới hạn số tin nhắn chưa Ack tối đa mà 1 Consumer được giữ (ví dụ `prefetch = 10`). Điều này ngăn RabbitMQ dội 100.000 tin cùng lúc làm tràn RAM Consumer (**Backpressure**).
4. **Dead Letter Exchange (DLX):** Khi Consumer trả `Basic.Nack(requeue=false)` (tin nhắn bị lỗi vĩnh viễn), RabbitMQ tự động đẩy sang DLX -> Dead Letter Queue để xử lý sau, tránh vòng lặp retry vô tận.

---

## 📚 4. Tài Liệu Liên Quan
- [Message Brokers Overview](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/01_message_brokers_overview.md)
- [Apache Kafka Architecture](file:///Users/thinhnguyen/DEVELOP/BE/message-brokers/03_kafka_architecture.md)

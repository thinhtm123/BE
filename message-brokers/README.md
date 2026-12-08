# 📬 Chuyên Đề: Message Brokers (RabbitMQ & Apache Kafka)

Thư mục này tổng hợp kiến thức từ nền tảng đến kiến trúc Production về **Message Brokers** — xương sống của giao tiếp bất đồng bộ (Asynchronous Communication), kiến trúc hướng sự kiện (Event-Driven Architecture) và hệ thống Microservices chịu tải cao.

---

## 📚 Lộ Trình Học Tập (Lý Thuyết)

1. 📘 **[01. Message Brokers Overview](./01_message_brokers_overview.md)**
   - Tại sao Backend cần Message Broker? (Async, Decoupling, Traffic Spike Buffering, Fault Tolerance).
   - So sánh 2 mô hình cốt lõi: **Point-to-Point (Queue)** vs **Publish/Subscribe (Pub/Sub)**.
   - Delivery Guarantees (*At-Most-Once, At-Least-Once, Exactly-Once*) và khái niệm Dead Letter Queue.

2. 🐇 **[02. RabbitMQ Architecture](./02_rabbitmq_architecture.md)**
   - Giao thức AMQP và luồng **Producer ➔ Exchange ➔ Binding ➔ Queue ➔ Consumer**.
   - 4 loại Exchange: `Direct`, `Topic`, `Fanout`, `Headers`.
   - Đảm bảo không mất tin nhắn: Publisher Confirms, Manual Ack/Nack, Prefetch Count (`QoS`).

3. 🌊 **[03. Apache Kafka Architecture](./03_kafka_architecture.md)**
   - Bản chất **Distributed Commit Log** (Ghi tuần tự Sequential Disk I/O & Zero-Copy).
   - Cấu trúc **Topic ➔ Partition ➔ Offset** và quy tắc giữ thứ tự bằng `Message Key`.
   - Cơ chế **Consumer Group**, Partition Rebalancing và Replication (Leader / ISR).

4. ⚔️ **[04. RabbitMQ vs Kafka & Các Mẫu Kiến Trúc Production](./04_rabbitmq_vs_kafka_and_prod_patterns.md)**
   - Đặt lên bàn cân: **Smart Broker (RabbitMQ)** vs **Dumb Broker (Kafka)** — khi nào chọn cái nào?
   - Chống xử lý trùng lặp: **Idempotent Consumer Pattern**.
   - Xử lý tin nhắn độc hại: **Retry + Dead Letter Queue / Topic (DLQ / DLT)**.
   - Giải quyết bài toán ghi kép (Dual-Write): **Transactional Outbox Pattern**.

---

## 🧪 Phòng Thực Hành Thực Chiến (Docker Labs)

👉 Toàn bộ hướng dẫn bật Docker & kịch bản thực hành trực quan trên Web UI tại: **[`message-brokers/labs/README.md`](./labs/README.md)**

* 🐇 **[Lab 01: RabbitMQ + Management UI](./labs/lab01-rabbitmq/docker-compose.yml)** — Bật RabbitMQ (`localhost:15672`), tự tay tạo Exchange, Queue, Routing Key, Dead Letter Queue và quan sát tin nhắn chảy thực tế.
* 🌊 **[Lab 02: Apache Kafka (KRaft) + Kafka UI](./labs/lab02-kafka/docker-compose.yml)** — Bật Kafka không cần Zookeeper + giao diện Kafka UI (`localhost:8085`), tự tạo Topic 3 Partitions, bắn event có Key và theo dõi Offset / Consumer Group.

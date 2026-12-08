# 🧪 Message Brokers Hands-on Labs (Docker Compose + Web UI)

Thư mục này chứa 2 môi trường thực hành độc lập chạy bằng **Docker Compose** (tích hợp sẵn giao diện Web UI trực quan, không cần cài gì lên Windows).

---

## 🐇 Lab 01: Thực Hành RabbitMQ (Exchange, Routing Key, Queue & DLQ)

### Bước 1: Khởi động RabbitMQ + Management UI
```powershell
docker compose -f message-brokers/labs/lab01-rabbitmq/docker-compose.yml up -d
```

### Bước 2: Mở Giao Diện Quản Trị Web UI
- Truy cập trình duyệt: **http://localhost:15672**
- **Username**: `admin`
- **Password**: `admin123`

### Bước 3: Kịch Bản Thực Hành Trực Quan (5 Phút Hiểu Ngay AMQP)
1. **Tạo Exchange (Tab `Exchanges` ➔ `Add a new exchange`)**:
   - Name: `shop.events`
   - Type: **`topic`** ➔ bấm **Add exchange**.
2. **Tạo 2 Queues (Tab `Queues and Streams` ➔ `Add a new queue`)**:
   - Queue 1: `email.queue`
   - Queue 2: `audit.queue`
3. **Nối dây Binding (Vào `Exchanges` ➔ bấm vào `shop.events` ➔ mục `Bindings`)**:
   - Bind tới `email.queue` với Routing key: **`order.created`**
   - Bind tới `audit.queue` với Routing key: **`order.#`** *(khớp mọi sự kiện bắt đầu bằng `order.`)*
4. **Thử bắn tin nhắn (Mục `Publish message` ngay trong `shop.events`)**:
   - **Test 1**: Routing key = `order.created`, Payload = `{"orderId": 101}` ➔ Mở tab `Queues` thấy **cả 2 queue** (`email.queue` và `audit.queue`) đều nhận được 1 tin!
   - **Test 2**: Routing key = `order.cancelled`, Payload = `{"orderId": 102}` ➔ Chỉ có **`audit.queue`** nhận được tin (vì khớp wildcard `order.#`), còn `email.queue` không nhận!
5. **Đọc & Ack tin nhắn**: Vào `email.queue` ➔ mục **`Get messages`** ➔ chọn **Ack Mode: `Ack message requeue false`** ➔ bấm **Get Message(s)** ➔ Quan sát tin nhắn biến mất khỏi Queue sau khi được Ack!

### Dọn dẹp sau khi học xong Lab 01
```powershell
docker compose -f message-brokers/labs/lab01-rabbitmq/docker-compose.yml down -v
```

---

## 🌊 Lab 02: Thực Hành Apache Kafka (KRaft Mode + Kafka UI)

### Bước 1: Khởi động Kafka + Kafka UI
```powershell
docker compose -f message-brokers/labs/lab02-kafka/docker-compose.yml up -d
```
*(Chờ khoảng 10–15 giây cho Kafka khởi tạo cụm KRaft xong).*

### Bước 2: Mở Giao Diện Kafka UI
- Truy cập trình duyệt: **http://localhost:8085**
- Bạn sẽ thấy cụm **`local-kafka`** trạng thái **`online`**.

### Bước 3: Kịch Bản Thực Hành Trực Quan (Topic, Partition, Key & Offset)
1. **Tạo Topic 3 Partitions (Menu `Topics` ➔ `Add a Topic`)**:
   - Topic Name: `order.events`
   - Number of partitions: **`3`** ➔ bấm **Create topic**.
2. **Kiểm chứng quy tắc băm `Message Key` (Giữ thứ tự theo User)**:
   - Bấm vào topic `order.events` ➔ bấm nút **`Produce Message`**.
   - Bắn 3 tin liên tiếp với **cùng Key = `user_101`**:
     - Tin 1: Key=`user_101`, Value=`{"step": "1_CREATED"}`
     - Tin 2: Key=`user_101`, Value=`{"step": "2_PAID"}`
     - Tin 3: Key=`user_101`, Value=`{"step": "3_SHIPPED"}`
   - Bắn thêm 1 tin khác Key: Key=`user_202`, Value=`{"step": "1_CREATED"}`.
   - Vào tab **`Messages`**: Quan sát cả 3 tin của `user_101` đều **rơi vào cùng 1 Partition duy nhất** với **Offset tăng dần `0 ➔ 1 ➔ 2`** (đảm bảo tuyệt đối không bao giờ xử lý `SHIPPED` trước `CREATED`!).
3. **Thử chạy 2 Consumer Group độc lập qua CLI**:
   ```powershell
   # Group 1 (Email Service): Đọc từ đầu lịch sử (--from-beginning)
   docker exec -it dev_kafka_broker /opt/kafka/bin/kafka-console-consumer.sh `
     --bootstrap-server localhost:9092 --topic order.events --group email-service --from-beginning

   # (Bấm Ctrl+C để thoát, sau đó chạy Group 2 - Analytics Service)
   docker exec -it dev_kafka_broker /opt/kafka/bin/kafka-console-consumer.sh `
     --bootstrap-server localhost:9092 --topic order.events --group analytics-service --from-beginning
   ```
   👉 Quan sát: Dù `email-service` đã đọc hết tin nhắn, `analytics-service` **vẫn đọc lại được nguyên vẹn toàn bộ tin nhắn từ Offset 0** (khác hẳn RabbitMQ!). Vào mục **`Consumers`** trên Kafka UI (`localhost:8085`) để xem Offset & Consumer Lag của từng nhóm!

### Dọn dẹp sau khi học xong Lab 02
```powershell
docker compose -f message-brokers/labs/lab02-kafka/docker-compose.yml down -v
```

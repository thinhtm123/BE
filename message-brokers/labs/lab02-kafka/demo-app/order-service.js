// ============================================================================
// 1. ORDER SERVICE (HTTP API + KAFKA PRODUCER)
// - Nhận HTTP POST /orders từ khách hàng
// - Đẩy sự kiện "OrderCreated" vào Kafka topic "order.events" (key = userId)
// - Trả HTTP 201 Created NGAY LẬP TỨC (~5-15ms), KHÔNG chờ Email / Loyalty!
// ============================================================================
const http = require("http");
const crypto = require("crypto");
const { Kafka, Partitioners } = require("kafkajs");

const TOPIC = "order.events";
const PORT = 3000;

const kafka = new Kafka({
  clientId: "order-service",
  brokers: ["localhost:9092"],
});

const admin = kafka.admin();
const producer = kafka.producer({
  // Dùng DefaultPartitioner để hash(key) -> luôn rơi vào đúng 1 Partition
  createPartitioner: Partitioners.DefaultPartitioner,
});

async function start() {
  // Tự động tạo Topic 3 Partitions nếu chưa có
  await admin.connect();
  const topics = await admin.listTopics();
  if (!topics.includes(TOPIC)) {
    await admin.createTopics({
      topics: [{ topic: TOPIC, numPartitions: 3, replicationFactor: 1 }],
    });
    console.log(`✅ Đã tự tạo Topic "${TOPIC}" (3 Partitions)`);
  }
  await admin.disconnect();

  await producer.connect();
  console.log("✅ Order Service đã kết nối Kafka (localhost:9092)");

  const server = http.createServer(async (req, res) => {
    if (req.method === "POST" && req.url === "/orders") {
      const startTime = Date.now();
      let body = "";
      req.on("data", (chunk) => (body += chunk));
      req.on("end", async () => {
        try {
          const { userId, item, amount } = JSON.parse(body);
          const event = {
            eventId: `evt_${crypto.randomUUID().slice(0, 8)}`,
            orderId: `ORD_${Date.now().toString().slice(-5)}`,
            userId,
            item,
            amount,
            createdAt: new Date().toISOString(),
          };

          // Bắn sự kiện vào Kafka với Key = userId để giữ đúng thứ tự theo từng khách!
          const [meta] = await producer.send({
            topic: TOPIC,
            messages: [{ key: userId, value: JSON.stringify(event) }],
          });

          const latencyMs = Date.now() - startTime;
          console.log(
            `📤 [ORDER API] Đã tạo ${event.orderId} (${userId} - ${item}) -> Partition ${meta.partition}, Offset ${meta.baseOffset} (${latencyMs}ms)`
          );

          res.writeHead(201, { "Content-Type": "application/json" });
          res.end(
            JSON.stringify({
              message: "Đặt hàng thành công! Email sẽ được gửi ngầm.",
              latencyMs,
              kafka: { topic: TOPIC, partition: meta.partition, offset: meta.baseOffset },
              order: event,
            })
          );
        } catch (err) {
          res.writeHead(400, { "Content-Type": "application/json" });
          res.end(JSON.stringify({ error: err.message }));
        }
      });
      return;
    }

    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({ service: "Order Service", endpoint: "POST /orders" }));
  });

  server.listen(PORT, () => {
    console.log(`🚀 Order Service đang lắng nghe tại http://localhost:${PORT}/orders`);
  });
}

start().catch(console.error);

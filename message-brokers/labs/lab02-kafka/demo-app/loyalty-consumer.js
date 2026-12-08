// ============================================================================
// 3. LOYALTY SERVICE (CONSUMER GROUP 2: "loyalty-service")
// - Độc lập hoàn toàn với "email-service", cùng đọc chung topic "order.events"
// - Cộng điểm thưởng VIP (1 điểm / 100k)
// - Có sẵn Idempotency Check (processedEvents) chống cộng trùng điểm 2 lần!
// ============================================================================
const { Kafka } = require("kafkajs");

const TOPIC = "order.events";
const kafka = new Kafka({
  clientId: "loyalty-worker-1",
  brokers: ["localhost:9092"],
});

const consumer = kafka.consumer({ groupId: "loyalty-service" });

// Trong thực tế 2 cấu trúc này lưu trong PostgreSQL / Redis
const processedEvents = new Set();
const userPoints = new Map();

async function start() {
  await consumer.connect();
  await consumer.subscribe({ topic: TOPIC, fromBeginning: true });
  console.log('🎁 [LOYALTY SERVICE] Consumer Group "loyalty-service" đang lắng nghe "order.events"...');

  await consumer.run({
    eachMessage: async ({ partition, message }) => {
      const event = JSON.parse(message.value.toString());
      if (!event.orderId || !event.amount) {
        console.log(`⏭️ [LOYALTY] Bỏ qua tin nhắn khác định dạng (Partition ${partition}, Offset ${message.offset})`);
        return;
      }

      // 🛡️ Idempotent Consumer Check: Nếu eventId đã xử lý -> Bỏ qua!
      if (processedEvents.has(event.eventId)) {
        console.log(`⚠️ [LOYALTY] Phát hiện tin trùng ${event.eventId} -> Bỏ qua, không cộng điểm lần 2!`);
        return;
      }

      const earned = Math.floor(event.amount / 100000);
      const total = (userPoints.get(event.userId) || 0) + earned;
      userPoints.set(event.userId, total);
      processedEvents.add(event.eventId);

      console.log(
        `🎁 [LOYALTY] Partition ${partition}, Offset ${message.offset} | ${event.userId} mua ${event.item} (+${earned} điểm) => Tổng điểm VIP: ${total}`
      );
    },
  });
}

start().catch(console.error);

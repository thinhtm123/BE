// ============================================================================
// 2. EMAIL SERVICE (CONSUMER GROUP 1: "email-service")
// - Đọc sự kiện từ topic "order.events"
// - Giả lập gửi Email tốn 1.5 giây chạy ngầm (KHÔNG làm chậm API đặt hàng!)
// ============================================================================
const { Kafka } = require("kafkajs");

const TOPIC = "order.events";
const kafka = new Kafka({
  clientId: "email-worker-1",
  brokers: ["localhost:9092"],
});

const consumer = kafka.consumer({ groupId: "email-service" });

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function start() {
  await consumer.connect();
  await consumer.subscribe({ topic: TOPIC, fromBeginning: true });
  console.log('📧 [EMAIL SERVICE] Consumer Group "email-service" đang lắng nghe "order.events"...');

  await consumer.run({
    eachMessage: async ({ partition, message }) => {
      const event = JSON.parse(message.value.toString());
      if (!event.orderId) {
        console.log(`⏭️ [EMAIL] Bỏ qua tin nhắn khác định dạng (Partition ${partition}, Offset ${message.offset})`);
        return;
      }
      console.log(
        `📧 [EMAIL] Nhận đơn ${event.orderId} | User: ${event.userId} | Partition: ${partition}, Offset: ${message.offset} -> Đang gửi email (1.5s)...`
      );
      await sleep(1500); // Giả lập SMTP gửi mail chậm
      console.log(`✅ [EMAIL] Đã gửi mail xác nhận đơn "${event.item}" cho ${event.userId}!`);
    },
  });
}

start().catch(console.error);

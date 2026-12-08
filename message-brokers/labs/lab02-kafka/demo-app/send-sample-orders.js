// ============================================================================
// SCRIPT GỬI 5 ĐƠN HÀNG MẪU TỚI ORDER SERVICE API (http://localhost:3000/orders)
// - 3 đơn của cùng "user_101" để kiểm chứng: TẤT CẢ rơi vào ĐÚNG 1 PARTITION!
// - 2 đơn của "user_202" và "user_303" để thấy Kafka chia tải sang Partition khác.
// ============================================================================
const orders = [
  { userId: "user_101", item: "iPhone 17 Pro", amount: 30000000 },
  { userId: "user_101", item: "AirPods Pro 3", amount: 6000000 },
  { userId: "user_202", item: "MacBook Air M4", amount: 28000000 },
  { userId: "user_101", item: "Op lung MagSafe", amount: 1200000 },
  { userId: "user_303", item: "Ban phim co Keychron", amount: 2500000 },
];

async function run() {
  console.log("🛒 Đang gửi 5 đơn hàng tới Order Service API...\n");
  for (const order of orders) {
    const res = await fetch("http://localhost:3000/orders", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(order),
    });
    const data = await res.json();
    console.log(
      `✅ API trả về sau ${data.latencyMs}ms | ${data.order.userId} mua "${data.order.item}" -> Partition ${data.kafka.partition}, Offset ${data.kafka.offset}`
    );
  }
}

run().catch((err) => {
  console.error("❌ Không gọi được Order Service. Hãy chắc chắn bạn đã chạy 'npm run order-api' trước!", err.message);
});

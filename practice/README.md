# 🛠️ Practice — Dự Án Thực Hành

Thư mục này chứa các dự án **viết code thật** để áp dụng kiến thức trong các chuyên đề lý thuyết của repo. Khác với `*/labs/` (bài lab ngắn, chạy một lần rồi xoá), mỗi dự án ở đây được xây dần qua nhiều giai đoạn.

---

## 📚 Danh Mục Dự Án

1. 🎟️ **[Ticketing — Hệ thống bán vé sự kiện](./ticketing/)**
   - Bài toán lõi: **10.000 người tranh nhau 500 vé trong 10 giây**.
   - Ép dùng gần như toàn bộ kiến thức trong repo: transaction & locking (`more-ab-db/01`), Redis giữ chỗ (`caching/03`), Kafka + Outbox (`message-brokers/04`), Elasticsearch tìm kiếm (`search-engines/01`), JWT & RBAC (`authen/*`), Resilience4j (`spring-boot/24`), Docker + CI/CD (`containers/*`, `CICD/*`).
   - Lộ trình 8 giai đoạn, bắt đầu từ monolith chỉ có Spring Boot + PostgreSQL, cắm thêm hạ tầng **chỉ khi đã đo được nỗi đau**.
   - Trạng thái: **GĐ0 (khung + nghiệp vụ lõi)**.

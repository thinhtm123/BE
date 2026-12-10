# 🏛️ Chuyên Đề: Architectural Patterns (Các Mẫu Kiến Trúc Hệ Thống Backend)

Thư mục này tổng hợp trọn bộ **6 trụ cột kiến trúc phần mềm cốt lõi** trong lộ trình Backend Developer — giúp bạn không chỉ hiểu lý thuyết để trả lời phỏng vấn sắc bén, mà còn biết cách đưa ra quyết định thiết kế đúng đắn (Trade-offs) cho từng giai đoạn phát triển của dự án thực tế.

---

## 📚 Danh Mục Tài Liệu

1. 🏗️ **[01. Monolith, Modular Monolith, Microservices, SOA & Serverless](./01_monolith_microservices_soa_serverless.md)**
   - **Monolith & Modular Monolith**: Cấu trúc, ưu/nhược điểm, bẫy *"Big Ball of Mud"* và tại sao Modular Monolith là lựa chọn tối ưu cho 80% dự án.
   - **Microservices**: Triết lý *"Smart Endpoints, Dumb Pipes"*, nguyên tắc **Database-per-Service**, và 6 thách thức sống còn của hệ thống phân tán.
   - **SOA (Service-Oriented Architecture)**: Vai trò trục **ESB (Enterprise Service Bus)** và điểm khác biệt cốt lõi giữa SOA vs Microservices.
   - **Serverless (FaaS & BaaS)**: AWS Lambda, Scale-to-Zero, giải mã hiện tượng **Cold Start** (và lưu ý đặc biệt với Java JVM) cùng các bài toán phù hợp nhất.
   - **Ma trận so sánh & Cây quyết định chọn kiến trúc** cho từng quy mô team và lưu lượng tải.

2. 🧭 **[02. The Twelve-Factor App & Service Mesh (Chuẩn Cloud-Native & Sidecar Proxy)](./02_twelve_factor_app_and_service_mesh.md)**
   - **The Twelve-Factor App**: Giải phẫu đầy đủ toàn bộ **12 nguyên tắc vàng** xây dựng ứng dụng Backend chuẩn Cloud/Docker kèm ví dụ thực chiến **Java/Spring Boot** (❌ Sai vs ✅ Đúng).
   - **Service Mesh (Istio / Linkerd / Envoy)**: Kiến trúc **Data Plane (Sidecar Proxy)** vs **Control Plane**, cơ chế **mTLS tự động**, **Canary Deployment**, **Observability** và so sánh rành mạch **API Gateway vs Service Mesh**.

---

## 🔗 Tài Liệu Liên Quan Trong Kho Lưu Trữ
- [Spring Boot Microservices Overview](../spring-boot/notes/21_microservices_overview.md)
- [Spring Cloud Gateway](../spring-boot/notes/23_spring_cloud_gateway.md) & [Circuit Breaker Resilience4j](../spring-boot/notes/24_circuit_breaker_resilience4j.md)
- [Kubernetes Architecture](../containers/05_kubernetes_architecture.md)
- [Message Brokers: RabbitMQ vs Kafka & Outbox Pattern](../message-brokers/04_rabbitmq_vs_kafka_and_prod_patterns.md)

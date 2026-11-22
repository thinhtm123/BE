# 🔗 Integration Testing (Kiểm Thử Tích Hợp): Kết Nối App Với Database, Cache & External Services

> **Integration Testing** kiểm tra sự phối hợp hoạt động giữa nhiều module với nhau hoặc giữa ứng dụng Backend với các thành phần hạ tầng thật như **Database (PostgreSQL/MySQL), Redis, Message Queue (Kafka/RabbitMQ) và các HTTP API bên ngoài**.  
> Mục tiêu: Đảm bảo các mảnh ghép riêng lẻ hoạt động đúng khi ghép lại với nhau — điều mà Unit Test dùng Mock không thể phát hiện được.

---

## 🏛️ 1. Tại Sao Unit Test Pass 100% Nhưng Lên Production Vẫn Chết?

Unit Test chỉ kiểm tra logic trên bộ nhớ RAM với dữ liệu giả lập (Mock). Những lỗi sau đây **chỉ có Integration Test mới bắt được**:

1. **Lỗi SQL & ORM Mapping:** Câu query viết sai cú pháp PostgreSQL, thiếu cột trong bảng, sai kiểu dữ liệu (`JSONB`, `UUID`), hoặc lỗi N+1 Query.
2. **Lỗi Database Migration & Constraints:** Vi phạm `UNIQUE`, `FOREIGN KEY`, `NOT NULL`, hoặc Transaction Isolation / Locking (`FOR UPDATE`) hoạt động sai.
3. **Lỗi Serialization / Deserialization:** JSON field bị đổi tên, sai định dạng ngày giờ (Timezone UTC vs Local), hoặc Redis lưu/đọc cache bị lỗi format.
4. **Lỗi cấu hình Spring / Express / Framework:** Dependency Injection thiếu bean, Middleware chặn nhầm route, Filter/Interceptor chạy sai thứ tự.

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                 PHẠM VI KIỂM TRA CỦA INTEGRATION TESTING                     │
├──────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  [ Test Runner ] ──► [ Controller / Service / Repository ]                   │
│                              │                 │                 │           │
│                              ▼                 ▼                 ▼           │
│                     ┌─────────────┐   ┌─────────────┐   ┌─────────────┐      │
│                     │  PostgreSQL │   │    Redis    │   │  WireMock   │      │
│                     │ (Container) │   │ (Container) │   │ (3rd API)   │      │
│                     └─────────────┘   └─────────────┘   └─────────────┘      │
└──────────────────────────────────────────────────────────────────────────────┘
```

```mermaid
flowchart LR
    classDef app fill:#1d4ed8,stroke:#3b82f6,stroke-width:2px,color:#fff;
    classDef infra fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;
    classDef ext fill:#b45309,stroke:#f59e0b,stroke-width:2px,color:#fff;

    Runner["🧪 Integration Test"]:::app
    API["⚙️ Backend App Context"]:::app
    PG["🐘 Real PostgreSQL (Testcontainers)"]:::infra
    Redis["⚡ Real Redis (Testcontainers)"]:::infra
    Mock3rd["🌐 WireMock (Giả lập Payment API)"]:::ext

    Runner -->|"Gửi HTTP / Gọi Service"| API
    API <-->|"Chạy SQL & Migration thật"| PG
    API <-->|"Đọc/Ghi Cache thật"| Redis
    API <-->|"HTTP Call qua mạng nội bộ"| Mock3rd
```

---

## 🐳 2. Chiến Lược Hạ Tầng Chuẩn Mực: Testcontainers vs In-Memory DB

| Tiêu chí | In-Memory DB (H2 / SQLite) | Docker thật (**Testcontainers**) — *Khuyên dùng* |
| :--- | :--- | :--- |
| **Độ chính xác** | ❌ Thấp: Không hỗ trợ hết cú pháp riêng của Postgres (`JSONB`, `pgvector`, `SKIP LOCKED`, `UPSERT`). | ✅ **100% giống Production** (chạy đúng phiên bản PostgreSQL, Redis, Kafka). |
| **Tốc độ** | ⚡ Rất nhanh (vài trăm ms). | 🟡 Chậm hơn lúc khởi động container (2-5 giây), nhưng có thể tái sử dụng container cho cả bộ test. |
| **Rủi ro** | Test xanh trên H2 nhưng deploy lên Postgres thật bị lỗi SQL. | Loại bỏ hoàn toàn hiện tượng "Works on my machine". |

---

## 🔄 3. Vòng Đời Chạy Một Integration Test Chuẩn Với Testcontainers

```mermaid
sequenceDiagram
    autonumber
    participant Runner as 🧪 Test Runner
    participant Docker as 🐳 Testcontainers
    participant App as ⚙️ Backend App
    participant DB as 🐘 Postgres Container

    Runner->>Docker: Khởi tạo PostgreSQL Container (trước khi chạy Suite)
    Docker-->>DB: Container sẵn sàng trên port ngẫu nhiên
    Runner->>App: Khởi động App Context và trỏ DB URL vào Container
    App->>DB: Chạy Database Migrations (Flyway / Liquibase / Prisma)
    
    Note over Runner,DB: CHẠY TỪNG TEST CASE (Độc lập dữ liệu)
    Runner->>DB: Seed dữ liệu mẫu (Test Data)
    Runner->>App: Gọi Repository hoặc API nội bộ
    App->>DB: Thực thi SQL thật và Transaction thật
    DB-->>App: Trả kết quả từ Postgres
    App-->>Runner: Assert kết quả trả về và kiểm tra lại trạng thái trong DB
    Runner->>DB: Dọn dẹp dữ liệu (Truncate hoặc Rollback) sau khi test xong
```

---

## 🌐 4. Xử Lý External Services Trong Integration Test

Khi Backend của bạn phải gọi sang một dịch vụ bên thứ 3 (như **VNPay, Stripe, SendGrid, Google OAuth**), không nên gọi API thật trong Integration Test vì tốn tiền, chậm, hoặc rớt mạng:

1. **HTTP Stubbing (WireMock / Nock / MSW):**
   - Dựng một HTTP Server giả lập tại `localhost` để mô phỏng phản hồi của bên thứ 3: trả về `200 OK`, `429 Too Many Requests`, hoặc cố tình delay `5 giây` để test cơ chế **Timeout & Retry** của Backend.
2. **Contract Testing (Pact):**
   - Trong kiến trúc Microservices, Service A (Consumer) và Service B (Provider) ký một bản "hợp đồng" (JSON Contract) quy định chính xác cấu trúc Request/Response. Nếu Service B sửa đổi field làm vỡ hợp đồng, Pipeline CI của Service B sẽ báo lỗi ngay lập tức.

---

## ✅ 5. Best Practices Khi Viết Integration Test

- [ ] **Đảm bảo Test Isolation (Cô lập dữ liệu):** Sau mỗi test case, phải đưa DB về trạng thái sạch bằng cách `TRUNCATE` bảng hoặc bọc test trong một Transaction rồi `ROLLBACK` cuối test (chú ý: nếu test dùng nhiều thread/async thì không dùng rollback transaction được mà phải truncate).
- [ ] **Chạy Migration thật:** Luôn chạy tool migration (Flyway, Liquibase, Alembic, Prisma) trong Integration Test để kiểm chứng file migration không bị lỗi cú pháp.
- [ ] **Tách biệt khỏi Unit Test trên CI/CD:** Chạy Unit Test trước (nhanh, fail sớm); chỉ khi Unit Test pass mới chạy Integration Test (tốn Docker & thời gian hơn).

---

## 📚 6. Tài Liệu Liên Quan Trong Thư Mục Testing
- [Unit Testing (Kiểm Thử Đơn Vị)](file:///Users/thinhnguyen/DEVELOP/BE/testing/01_unit_testing.md)
- [Functional Testing (Kiểm Thử Chức Năng)](file:///Users/thinhnguyen/DEVELOP/BE/testing/03_functional_testing.md)

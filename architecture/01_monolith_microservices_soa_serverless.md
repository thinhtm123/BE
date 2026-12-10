# 🏗️ Các Mẫu Kiến Trúc Hệ Thống: Monolith, Microservices, SOA & Serverless

> **Nguyên tắc vàng của Kiến trúc Phần mềm (*Software Architecture*):**  
> **"Không có kiến trúc nào là 'tốt nhất mọi lúc' — chỉ có kiến trúc 'ít đau đớn nhất' cho quy mô team, bài toán nghiệp vụ và lưu lượng tải hiện tại."**  
> Mọi quyết định kiến trúc đều là một sự **đánh đổi (Trade-off)** giữa tốc độ phát triển, độ phức tạp vận hành, chi phí hạ tầng và khả năng mở rộng.

---

## 🧱 1. Monolith & Modular Monolith (Kiến Trúc Nguyên Khối)

### 1.1. Monolith truyền thống là gì?
**Monolith** là kiến trúc đóng gói toàn bộ các chức năng của hệ thống (User, Order, Payment, Inventory, Notification...) vào **1 dự án duy nhất (1 codebase)**, build thành **1 file chạy duy nhất** (VD: `app.jar`), và kết nối tới **1 cơ sở dữ liệu chung**.

```
┌─────────────────────────────────────────────────────────────────────────┐
│                     MONOLITHIC APPLICATION (1 File .jar)                │
│  ┌─────────────┐   ┌─────────────┐   ┌─────────────┐   ┌─────────────┐  │
│  │ User Module │──▶│ Order Module│──▶│Payment Mod. │──▶│Inventory Mod│  │
│  └─────────────┘   └─────────────┘   └─────────────┘   └─────────────┘  │
│            (Gọi hàm trực tiếp trong cùng 1 bộ nhớ RAM - < 1ms!)         │
└────────────────────────────────────┬────────────────────────────────────┘
                                     │ (1 ACID Transaction @Transactional)
                                     ▼
                       ┌───────────────────────────┐
                       │   🗄️ SINGLE DATABASE      │
                       │   (PostgreSQL dùng chung) │
                       └───────────────────────────┘
```

- **Ưu điểm cực lớn (Đừng xem thường Monolith!)**:
  - **Phát triển & Deploy cực nhanh**: 1 repo, 1 lệnh `mvn package`, 1 pipeline CI/CD.
  - **ACID Transaction dễ dàng**: Lưu đơn hàng + trừ kho + cộng điểm chỉ cần 1 dòng `@Transactional` — lỗi ở bước 3 là tự `ROLLBACK` sạch sẽ cả 3 bảng!
  - **Hiệu năng nội bộ tối đa**: Các module gọi nhau qua lời gọi hàm trong RAM (nanosecond), không tốn chi phí mạng HTTP/JSON.
  - **Dễ Debug & Test**: Chạy 1 nút bấm trên máy cá nhân, bấm `F12` nhảy xuyên suốt từ đầu tới cuối.
- **Nhược điểm khi phình to quá mức**:
  - **Big Ball of Mud (Quả cầu bùn)**: Code không kỷ luật sẽ đan chéo nhau chằng chịt, sửa 1 dòng ở `User` làm hỏng `Payment`.
  - **Không thể Scale lẻ từng phần**: Nếu chỉ có chức năng `Tìm kiếm` tốn 90% CPU, bạn vẫn phải nhân bản **toàn bộ cả cục Monolith nặng nề**.
  - **Rủi ro sập toàn bộ & khóa công nghệ**: 1 module bị rò rỉ bộ nhớ (`OutOfMemoryError`) kéo sập cả hệ thống; khó nâng cấp thư viện/ngôn ngữ riêng lẻ; 50 lập trình viên cùng merge vào 1 repo gây xung đột code liên tục.

### 1.2. Modular Monolith — "Điểm Ngọt" (Sweet Spot) Cho 80% Dự Án
Trước khi vội nhảy sang Microservices, các kiến trúc sư giàu kinh nghiệm chọn **Modular Monolith**:
- Vẫn **deploy thành 1 file `.jar` duy nhất** (dễ vận hành, không đau đầu chuyện mạng phân tán).
- **NHƯNG ép ranh giới nghiêm ngặt bên trong code**: Mỗi module (`order`, `inventory`, `payment`) có package, schema/bảng dữ liệu riêng; cấm module A chọc thẳng vào `Repository` của module B mà phải gọi qua **Public Interface / Spring Modulith Event**.
- **Lợi ích**: Vừa giữ được sự đơn giản của Monolith, vừa sẵn sàng "cắt" bất kỳ module nào tách thành Microservice độc lập sau này chỉ trong vài ngày khi lưu lượng thực sự bùng nổ!

---

## 🧩 2. Microservices Architecture (Kiến Trúc Vi Dịch Vụ)

**Microservices** chia hệ thống lớn thành nhiều dịch vụ nhỏ, **độc lập hoàn toàn về vòng đời**: mỗi dịch vụ có **Codebase riêng**, **quy trình Deploy riêng**, có thể viết bằng **ngôn ngữ khác nhau** (Java, Go, Node.js, Python), và nguyên tắc bắt buộc nhất là **Database-per-Service** (mỗi service giữ 1 DB riêng, cấm chọc thẳng vào DB của service khác!).

```
                         [ 🌐 Internet Clients ]
                                    │
                                    ▼
                    ┌───────────────────────────────┐
                    │   🛡️ API GATEWAY / NGINX      │
                    │  (Auth, Rate Limit, Routing)  │
                    └───────┬───────────────┬───────┘
                            │               │
             ┌──────────────┘               └──────────────┐
             ▼                                             ▼
┌─────────────────────────┐                   ┌─────────────────────────┐
│ ⚙️ ORDER SERVICE (Java) │──(Kafka Event)───▶│ ⚙️ PAYMENT SERVICE (Go) │
│   (Deploy & Scale riêng)│                   │   (Deploy & Scale riêng)│
└────────────┬────────────┘                   └────────────┬────────────┘
             ▼                                             ▼
    ┌─────────────────┐                           ┌─────────────────┐
    │ 🗄️ Order DB     │                           │ 🗄️ Payment DB   │
    │ (PostgreSQL)    │                           │ (PostgreSQL)    │
    └─────────────────┘                           └─────────────────┘
```

```mermaid
graph TD
    classDef client fill:#14532d,stroke:#22c55e,stroke-width:2px,color:#fff,font-weight:bold
    classDef gw fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef svc fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef db fill:#312e81,stroke:#6366f1,stroke-width:2px,color:#fff,font-weight:bold
    classDef broker fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold

    Client["🌐 Clients (Web / Mobile)"]:::client

    subgraph EDGE ["TẦNG CỬA NGÕ"]
        GW["🛡️ API Gateway<br/>(Auth • Routing • Rate Limit)"]:::gw
    end

    subgraph SERVICES ["CÁC MICROSERVICES ĐỘC LẬP (DATABASE-PER-SERVICE)"]
        OrderSvc["⚙️ Order Service<br/>(Spring Boot)"]:::svc
        PaySvc["⚙️ Payment Service<br/>(Go / Java)"]:::svc
        NotiSvc["⚙️ Notification Service<br/>(Node.js)"]:::svc

        OrderDB[("🗄️ Order DB")]:::db
        PayDB[("🗄️ Payment DB")]:::db
        Kafka["🌊 Kafka / RabbitMQ<br/>(Async Event Bus)"]:::broker
    end

    Client -->|"HTTPS"| GW
    GW -->|"/api/orders"| OrderSvc
    GW -->|"/api/payments"| PaySvc

    OrderSvc --> OrderDB
    PaySvc --> PayDB
    OrderSvc -->|"Publish Event"| Kafka
    Kafka -->|"Consume"| PaySvc
    Kafka -->|"Consume"| NotiSvc
```

### ⚠️ 6 "Cái Giá Rất Đắt" Phải Trả Khi Dùng Microservices (Hỏi Rất Nhiều Khi Phỏng Vấn!)
1. **Mất ACID Transaction toàn cục**: Không còn `@Transactional` xuyên qua 2 DB nữa ➔ Phải dùng **Saga Pattern** (giao dịch bù trừ) + **Transactional Outbox Pattern** + **Idempotency** (chấp nhận *Eventual Consistency*).
2. **Độ trễ & Lỗi mạng (Network is unreliable)**: Lời gọi hàm 0.001ms trong RAM biến thành lời gọi HTTP/gRPC 5–50ms có thể Timeout bất cứ lúc nào ➔ Bắt buộc phải dựng **Timeout, Retry, Circuit Breaker (Resilience4j)**.
3. **Không thể `SQL JOIN` giữa các Service**: Muốn hiển thị danh sách đơn hàng kèm tên user phải dùng **API Composition**, **CQRS**, hoặc đồng bộ dữ liệu qua **Kafka**.
4. **Ác mộng Debug & Truy vết**: 1 request đi qua 7 service khác nhau, lỗi ở đâu không biết ➔ Bắt buộc có **Centralized Logging (ELK/Loki)** + **Distributed Tracing (OpenTelemetry / Jaeger / Zipkin)** gắn chung `traceId`.
5. **Độ phức tạp vận hành (DevOps Tax)**: Từ 1 file `.jar` giờ phải quản lý 20 repo, 20 pipeline CI/CD, Docker, Kubernetes, Service Discovery, API Gateway.
6. **Quy tắc "Monolith First" (Martin Fowler)**: Đừng bắt đầu dự án mới tinh với 3 lập trình viên bằng 15 Microservices! Hãy bắt đầu bằng **Modular Monolith**, chỉ tách Microservice khi:
   - Team phình to (từ 20–30+ dev trở lên, cần nhiều team deploy độc lập không giẫm chân nhau).
   - Có những phần tải chênh lệch cực lớn cần scale phần cứng riêng biệt (VD: Video Processing, Payment, Flash Sale).

---

## 🏢 3. SOA (Service-Oriented Architecture) vs Microservices

**SOA** là kiến trúc "tiền bối" của Microservices (thịnh hành mạnh giai đoạn 2000–2015 trong các hệ thống Core Banking, Bảo hiểm, Viễn thông, ERP doanh nghiệp lớn).

### Đặc trưng cốt lõi của SOA: **ESB (Enterprise Service Bus)**
Thay vì để các dịch vụ giao tiếp trực tiếp hoặc qua broker đơn giản, SOA đặt một **"bộ não trung tâm khổng lồ" là ESB** ở giữa để lo toàn bộ: chuyển đổi giao thức (`SOAP/XML` ➔ `REST/JSON`), điều phối quy trình nghiệp vụ (*Orchestration*), kiểm tra quyền, định tuyến tin nhắn...

```
┌─────────────────────────────────────────────────────────────────────────┐
│             KIẾN TRÚC SOA (TRỤC TRUNG TÂM THÔNG MINH - ESB)             │
│                                                                         │
│   [ Billing Service ]        [ CRM Service ]       [ Legacy Mainframe ] │
│            │                        │                        │          │
│            ▼                        ▼                        ▼          │
│  ┌───────────────────────────────────────────────────────────────────┐  │
│  │        🚌 ENTERPRISE SERVICE BUS (ESB - "Smart Pipe")             │  │
│  │  • Chuyển đổi XML/SOAP <-> JSON  • Điều phối nghiệp vụ tập trung  │  │
│  │  ⚠️ Điểm nghẽn cổ chai & Single Point of Failure!                 │  │
│  └─────────────────────────────────┬─────────────────────────────────┘  │
│                                    ▼                                    │
│                     [ 🗄️ SHARED ENTERPRISE DATABASE ]                   │
└─────────────────────────────────────────────────────────────────────────┘
```

### ⚔️ So Sánh Trực Diện: SOA vs Microservices

| Tiêu chí | 🏢 SOA | 🧩 Microservices |
| :--- | :--- | :--- |
| **Triết lý giao tiếp** | **Smart Pipes, Dumb Endpoints** (Mọi logic định tuyến/biến đổi dồn vào trục trung tâm **ESB**) | **Smart Endpoints, Dumb Pipes** (Logic nằm ở từng Service; ống dẫn HTTP/gRPC/Kafka chỉ chuyển tin đơn giản) |
| **Cơ sở dữ liệu** | Thường **dùng chung 1 DB lớn** giữa nhiều service | **Database-per-Service** (Cô lập dữ liệu tuyệt đối) |
| **Kích thước dịch vụ** | Thô hơn, lớn hơn (tầm phòng ban / phân hệ nghiệp vụ lớn) | Nhỏ, tập trung đúng 1 Bounded Context (Domain-Driven Design) |
| **Giao thức phổ biến** | SOAP, XML, WSDL, JMS, WS-* | REST/JSON, gRPC/Protobuf, Kafka/RabbitMQ |
| **Triển khai & Mở rộng** | Hay deploy tập trung trên Application Server nặng (WebLogic, WebSphere) | Đóng gói bằng Docker Container, tự động scale trên Kubernetes |
| **Điểm yếu chí mạng** | **ESB dễ trở thành nút thắt cổ chai** (sập ESB là sập toàn công ty) và cực kỳ đắt đỏ | Phức tạp ở việc quản lý phân tán nhiều DB và hạ tầng K8s |

---

## ⚡ 4. Serverless Architecture (FaaS & BaaS)

**Serverless** (*"Không máy chủ"* — thực chất **vẫn có máy chủ**, nhưng nhà cung cấp Cloud như AWS, Google Cloud, Azure lo 100% việc cài đặt, vá lỗi, bật/tắt và scale server thay bạn!).

Serverless gồm 2 mảnh ghép:
- **FaaS (Function-as-a-Service)**: Bạn chỉ tải lên từng **hàm đơn lẻ** (AWS Lambda, Google Cloud Functions, Cloudflare Workers). Khi có sự kiện (HTTP request, upload ảnh lên S3, tin nhắn từ SQS/Kafka), Cloud tự bật hàm chạy, xong thì tắt!
- **BaaS (Backend-as-a-Service)**: Dùng dịch vụ có sẵn của Cloud thay vì tự code (Auth0/Cognito cho xác thực, Firebase/DynamoDB cho DB, S3 cho lưu file).

```
[ 🌐 User upload ảnh lên S3 ] ──(Event Trigger)──▶ [ ⚡ AWS Lambda Function ]
                                                   • Tự bật lên trong 200ms
                                                   • Nén ảnh & tạo Thumbnail
                                                   • Chạy xong ➔ Tự TẮT về 0!
                                                   • 💰 Chỉ trả tiền cho đúng 0.4 giây chạy!
```

```mermaid
flowchart LR
    classDef trigger fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef faas fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef baas fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    subgraph TRIGGERS ["SỰ KIỆN KÍCH HOẠT (EVENT TRIGGERS)"]
        T1["🌐 API Gateway<br/>(HTTP Request)"]:::trigger
        T2["🪣 Object Storage<br/>(Upload File S3)"]:::trigger
        T3["⏰ Cron Schedule<br/>(Chạy định kỳ 0h)"]:::trigger
    end

    subgraph COMPUTE ["⚡ FaaS (SCALE TO ZERO - PAY PER EXECUTION)"]
        Fn1["⚡ Lambda: Auth / API"]:::faas
        Fn2["⚡ Lambda: Resize Image"]:::faas
        Fn3["⚡ Lambda: Daily Report"]:::faas
    end

    subgraph STORAGE ["☁️ BaaS (DỊCH VỤ QUẢN LÝ SẴN)"]
        DB[("🗄️ DynamoDB / Aurora Serverless")]:::baas
        Bucket["📁 S3 Processed Bucket"]:::baas
    end

    T1 -->|"Invoke"| Fn1
    T2 -->|"Trigger"| Fn2
    T3 -->|"Trigger"| Fn3

    Fn1 --> DB
    Fn2 --> Bucket
    Fn3 --> DB
```

### 🔍 Những Điểm Sống Còn Cần Biết Về Serverless (Đặc Biệt Với Java Developer!)
1. **Scale-to-Zero & Pay-per-Use**: Không có người dùng lúc 3h sáng ➔ **0 đồng tiền server**. Đột ngột có 10.000 ảnh upload cùng lúc ➔ Cloud tự nhân bản 1.000 hàm chạy song song tức thì!
2. **Nhược điểm kinh điển — Cold Start (Khởi động lạnh)**:
   - Khi hàm tắt lâu không ai gọi, lần gọi đầu tiên Cloud phải cấp container mới + nạp Runtime + nạp code ➔ bị trễ thêm từ **100ms (Node.js/Go/Python)** cho tới **2–5 giây với Java / Spring Boot JVM truyền thống**!
   - *Cách khắc phục với Java*: Dùng **AWS Lambda SnapStart**, **GraalVM Native Image**, hoặc viết các hàm Lambda nhẹ bằng Node.js/Go/Python.
3. **Giới hạn thời gian chạy & Stateless**: AWS Lambda chỉ cho chạy tối đa **15 phút** cho 1 lần gọi và không lưu state trên ổ đĩa.
4. **Chi phí đảo ngược ở tải cao đều đặn**: Nếu hệ thống có tải cao liên tục 24/7 (VD: 5.000 req/s suốt ngày đêm), chạy Serverless sẽ **đắt hơn nhiều** so với thuê server / Kubernetes chạy cố định!
5. **Vendor Lock-in**: Code gắn chặt với AWS Lambda + API Gateway + DynamoDB sẽ rất khó chuyển sang Google Cloud hay On-Premise.

**✅ Khi nào nên dùng Serverless?** Xử lý file upload (resize ảnh, convert PDF), chạy Cron Job định kỳ, hứng Webhook, làm API MVP khởi nghiệp ít người dùng.

---

## ⚖️ 5. Ma Trận So Sánh & Quy Tắc Chọn Kiến Trúc Thực Chiến

| Tiêu chí | 🧱 Monolith / Modular Monolith | 🧩 Microservices | 🏢 SOA | ⚡ Serverless (FaaS) |
| :--- | :--- | :--- | :--- | :--- |
| **Độ phức tạp ban đầu** | 🟢 Thấp nhất | 🔴 Rất cao | 🔴 Cao (ESB phức tạp) | 🟡 Trung bình |
| **Tốc độ ra sản phẩm (MVP)** | 🚀 Nhanh nhất | 🐢 Chậm | 🐢 Chậm | 🚀 Nhanh (cho tác vụ nhỏ) |
| **Khả năng Scale độc lập** | ❌ Kém (Scale cả cục) | ✅ Xuất sắc | 🟡 Trung bình | ✅ Tự động tuyệt đối (tới 0) |
| **Transaction (ACID)** | ✅ Rất dễ (`@Transactional`) | ❌ Rất khó (Saga / Outbox) | 🟡 Trung bình (Shared DB) | ❌ Khó (Stateless từng hàm) |
| **Chi phí ở tải thấp / rảnh** | Trả tiền server 24/7 | Đắt (nhiều container + K8s) | Rất đắt (License ESB/Server) | 💰 Siêu rẻ (~$0 khi không tải) |
| **Chi phí ở tải cao 24/7** | 🟢 Tối ưu nhất | 🟢 Tối ưu (Scale đúng chỗ) | 🟡 Khá cao | 🔴 Rất đắt |
| **Phù hợp nhất cho** | Startup, Team < 15 dev, App nội bộ, 80% dự án mới | Big Tech, Team > 30 dev, Fintech/E-commerce lớn | Ngân hàng cũ, tập đoàn cần tích hợp hệ thống Legacy | Job nền rời rạc, Resize ảnh, Cron Job, Webhook, API nhỏ |

### 🧭 Cây Quyết Định Nhanh Cho Backend Engineer
1. **Team nhỏ (< 15 người) hoặc làm sản phẩm mới?** ➔ **Modular Monolith** (PostgreSQL + Redis + 1 Broker nếu cần chạy ngầm).
2. **Có các tác vụ rời rạc theo sự kiện (nén ảnh S3, gửi báo cáo 0h đêm, webhook)?** ➔ Tách riêng tác vụ đó sang **Serverless (AWS Lambda)** kết hợp với hệ thống chính!
3. **Team đã lớn (> 30 người, nhiều đội độc lập), hoặc có phân hệ tải gấp 50 lần phần còn lại?** ➔ Cắt dần từng module nóng từ Modular Monolith sang **Microservices** (*Strangler Fig Pattern*).

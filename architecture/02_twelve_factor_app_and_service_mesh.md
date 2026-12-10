# 🧭 The Twelve-Factor App & Service Mesh (Chuẩn Cloud-Native & Sidecar Proxy)

> Tài liệu này gói gọn **2 mảnh ghép kiến trúc hiện đại nhất** giúp ứng dụng Backend của bạn chuyển mình từ *"chạy được trên laptop cá nhân"* lên *"vận hành mượt mà trên Docker, Kubernetes và Cloud Production"*:
> 1. **The Twelve-Factor App**: 12 quy tắc vàng để viết code Backend chuẩn Cloud-Native (bất kỳ kỹ sư Java/Spring Boot, Node.js, Go nào cũng phải thuộc lòng).
> 2. **Service Mesh**: Tầng hạ tầng mạng thông minh (*Sidecar Proxy*) giải bài toán bảo mật, truy vết và chịu lỗi khi hệ thống phình to lên hàng chục Microservices.

---

## 📘 PHẦN A: THE TWELVE-FACTOR APP (12 NGUYÊN TẮC VÀNG CHO BACKEND)

Được đúc kết bởi các kỹ sư **Heroku** vào năm 2011, **12-Factor App** là "kinh thánh" thiết kế ứng dụng SaaS & Microservices chạy trong **Container (Docker / Kubernetes)**. Nếu vi phạm các nguyên tắc này, ứng dụng của bạn sẽ cực kỳ khó deploy, dễ lộ mật khẩu và không thể scale ngang!

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                 BẢN ĐỒ 12 YẾU TỐ CỦA ỨNG DỤNG CLOUD-NATIVE                   │
├─────────────────────────────┬────────────────────────────────────────────────┤
│ NHÓM 1: CODE & BUILD        │ 1. Codebase  •  2. Dependencies  •  3. Config  │
│ (Chuẩn hóa đóng gói)        │ 5. Build, Release, Run                         │
├─────────────────────────────┼────────────────────────────────────────────────┤
│ NHÓM 2: RUNTIME & SCALING   │ 4. Backing Services  •  6. Stateless Processes │
│ (Chạy & Mở rộng trên Docker)│ 7. Port Binding      •  8. Concurrency         │
├─────────────────────────────┼────────────────────────────────────────────────┤
│ NHÓM 3: VẬN HÀNH (OPS)      │ 9. Disposability     •  10. Dev/Prod Parity    │
│ (Bền vững trên Production)  │ 11. Logs (stdout)    •  12. Admin Processes    │
└─────────────────────────────┴────────────────────────────────────────────────┘
```

### Giải Phẫu Chi Tiết Toàn Bộ 12 Yếu Tố (Gắn Với Spring Boot & Docker)

| # | Nguyên tắc | Bản chất cốt lõi | ❌ Cách làm sai (Phá vỡ Cloud) | ✅ Cách làm chuẩn Production |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **Codebase** | **1 Repo Git duy nhất** cho 1 app, nhưng deploy ra nhiều môi trường (Dev, Staging, Prod). | Copy thư mục code thành 2 repo `app-dev` và `app-prod`, hoặc nhét 3 app chung 1 repo rối rắm không tách bạch. | 1 Git Repo duy nhất; các môi trường khác nhau chạy từ các commit/tag khác nhau của cùng repo đó. |
| **2** | **Dependencies** | Khai báo **tường minh và cô lập** mọi thư viện phụ thuộc; không tin rằng server đã cài sẵn gì đó. | Cài tay thư viện hay công cụ `ffmpeg` lên server Linux rồi chạy app (sang máy khác lỗi ngay!). | Khóa chặt version trong `pom.xml` / `package-lock.json` và đóng gói trọn bộ trong **Dockerfile**. |
| **3** | **Config** | Tách sạch cấu hình thay đổi theo môi trường (DB URL, Password, API Key) ra **Biến môi trường (`ENV`)**. | Hardcode mật khẩu DB, JWT Secret trực tiếp vào `application.yml` rồi `git push` lên GitHub! | Truyền qua Environment Variables (`${DB_PASSWORD}`), file `.env` (có trong `.gitignore`), hoặc Kubernetes Secrets / Vault. |
| **4** | **Backing Services** | Coi DB (PostgreSQL), Cache (Redis), Broker (Kafka), SMTP, S3 là **tài nguyên gắn ngoài qua URL**. | Code gắn cứng vào 1 DB cục bộ hoặc không đổi được nhà cung cấp mà không sửa code Java. | Chỉ cần đổi biến `SPRING_DATASOURCE_URL` là trỏ mượt từ PostgreSQL Docker sang AWS RDS mà **không sửa 1 dòng code**. |
| **5** | **Build, Release, Run** | Tách biệt tuyệt đối 3 giai đoạn: **Build** (tạo Image), **Release** (gắn Config), **Run** (chạy Container). | SSH thẳng vào server Production sửa code hoặc sửa file `application.yml` trực tiếp khi app đang chạy! | CI build ra **Docker Image bất biến** (`app:v1.2`), CD gắn config thành Release, rồi bật Container. Lỗi thì rollback về `app:v1.1` trong 5 giây! |
| **6** | **Processes (Stateless)** | Tiến trình App phải **không trạng thái (Stateless & Share-Nothing)**. Mọi dữ liệu cần giữ lâu phải đẩy ra Backing Service! | Lưu **Login Session vào RAM** của Tomcat, hoặc lưu **ảnh user upload vào ổ đĩa `/uploads`** của Container ➔ Scale lên 2 container là lỗi mất đăng nhập & mất ảnh! | Dùng **JWT** hoặc lưu Session vào **Redis**; đẩy file upload lên **AWS S3 / MinIO**. Container có thể bị xóa và bật lại bất cứ lúc nào! |
| **7** | **Port Binding** | App tự hoàn chỉnh và **tự mở cổng lắng nghe** thông qua thư viện server nhúng. | Đóng gói file `.war` rồi phải cài đặt, cấu hình thủ công máy chủ Apache Tomcat rời bên ngoài. | Spring Boot nhúng sẵn Tomcat/Netty (`java -jar app.jar` tự mở port `8080`), Nginx bên ngoài chỉ việc Reverse Proxy vào! |
| **8** | **Concurrency** | Scale hệ thống bằng cách **nhân bản nhiều tiến trình/container song song** (Horizontal Scaling) theo loại công việc. | Chỉ cố nhồi thêm 128GB RAM cho 1 máy chủ duy nhất chạy 1 tiến trình khổng lồ. | Tách riêng loại tiến trình: nhân bản `5 Web API Containers` đón HTTP + `3 Kafka Worker Containers` xử lý việc nền độc lập. |
| **9** | **Disposability** | **Khởi động cực nhanh** (vài giây) và **tắt êm ái (*Graceful Shutdown*)** khi nhận tín hiệu `SIGTERM`. | Tắt app bằng `kill -9` làm đứt ngang request khách đang thanh toán, hỏng dữ liệu hoặc treo cứng 10 giây khi `docker stop`. | Bật `server.shutdown: graceful` trong Spring Boot: nhận `SIGTERM` ➔ ngừng nhận request mới ➔ xử lý nốt request đang chạy ➔ đóng kết nối DB rồi mới thoát! |
| **10** | **Dev/Prod Parity** | Giữ môi trường **Dev, Staging và Production giống nhau nhất có thể** về thời gian, con người và công cụ. | Máy Dev chạy H2 In-Memory DB trên Windows, lên Production chạy PostgreSQL 17 trên Linux ➔ Lỗi SQL tùm lum! | Dùng **Docker Compose** chạy đúng `postgres:17-alpine`, `redis:7`, `kafka:3.9` ngay trên máy Dev giống hệt Production! |
| **11** | **Logs** | App **KHÔNG tự quản lý file log**; chỉ in dòng log (Event Stream) thẳng ra **`stdout` / `stderr`**. | Code Java tự cấu hình ghi ra `/var/log/my-app.log` bên trong container ➔ Đầy ổ cứng, mất log khi xóa container! | In log chuẩn JSON ra `stdout`; để tầng hạ tầng (**Docker Log Driver / Fluent Bit ➔ Loki / Elasticsearch**) tự thu thập và lưu tập trung. |
| **12** | **Admin Processes** | Các tác vụ quản trị 1 lần (DB Migration, dọn dữ liệu, chạy script fix data) phải chạy như **1 tiến trình riêng dùng chung codebase & config**. | Mở DBeaver chạy tay câu lệnh `ALTER TABLE` trực tiếp lên DB Production mà không lưu lịch sử! | Dùng **Flyway / Liquibase** hoặc chạy 1 container tạm (`kubectl exec` / Kubernetes Job) từ chính Docker Image của app để thực thi đồng nhất. |

---

## 🕸️ PHẦN B: SERVICE MESH (KIẾN TRÚC SIDECAR PROXY CHO MICROSERVICES LỚN)

### 1. Nỗi Đau Khi Hệ Thống Lên Tới 50+ Microservices Đa Ngôn Ngữ
Hãy tưởng tượng công ty bạn có **50 Microservices** viết bằng 4 ngôn ngữ khác nhau (**Java Spring Boot, Go, Node.js, Python**). Sếp yêu cầu mọi giao tiếp nội bộ giữa các service phải có đủ:
1. Mã hóa bảo mật hai chiều (**mTLS** — tránh hacker nghe lén mạng nội bộ).
2. Tự động **Retry, Timeout, Circuit Breaker** khi gọi nhau bị lag.
3. Xuất **Metrics (Prometheus)** và **Distributed Tracing (Jaeger)** để theo dõi độ trễ.
4. Chia traffic **Canary Release** (90% vào bản `v1`, 10% thử nghiệm vào bản `v2`).

❌ **Nếu bắt lập trình viên tự code bằng thư viện** (như Resilience4j cho Java, thư viện khác cho Go, thư viện khác cho Node.js): Mỗi lần đổi chính sách bảo mật hay nâng cấp thư viện là phải **sửa code & deploy lại cả 50 dự án**!

### 2. Giải Pháp Service Mesh: Mẫu Kiến Trúc Sidecar Proxy (Istio / Linkerd + Envoy)

**Service Mesh** giải quyết triệt để bằng cách **tách toàn bộ logic mạng ra khỏi code ứng dụng** và nhét vào một container phụ siêu nhẹ tên là **Sidecar Proxy** (thường là **Envoy Proxy**) chạy **kẹp dính ngay bên cạnh** mỗi Microservice (trong cùng 1 Pod Kubernetes)!

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                     CONTROL PLANE (ISTIO / LINKERD)                          │
│   • Phát chứng chỉ mTLS tự động  • Quản lý luật Routing (Canary 90/10)       │
│   • Thu thập Metrics / Tracing   • Đẩy cấu hình xuống tất cả Sidecar Proxies │
└──────────────────────┬──────────────────────────────────┬────────────────────┘
                       │ (Đẩy cấu hình & Chứng chỉ TLS)   │
                       ▼                                  ▼
┌──────────────────────────────┐                ┌──────────────────────────────┐
│   POD A (ORDER SERVICE)      │                │   POD B (PAYMENT SERVICE)    │
│  ┌────────────────────────┐  │                │  ┌────────────────────────┐  │
│  │ ⚙️ Order App (Java)    │  │                │  │ ⚙️ Payment App (Go)    │  │
│  │ Chỉ gọi HTTP thường!   │  │                │  │ Chỉ nhận HTTP thường!  │  │
│  └───────────┬────────────┘  │                │  └───────────▲────────────┘  │
│              │ (localhost)   │                │              │ (localhost)   │
│              ▼               │                │              │               │
│  ┌────────────────────────┐  │    mTLS 🔒     │  ┌────────────────────────┐  │
│  │ 🛡️ Envoy Sidecar Proxy │══╪═══════════════▶│  │ 🛡️ Envoy Sidecar Proxy │  │
│  │ (Retry • mTLS • Trace) │  │  (Mã hóa 100%) │  │ (Verify Cert • Metrics)│  │
│  └────────────────────────┘  │                │  └────────────────────────┘  │
└──────────────────────────────┘                └──────────────────────────────┘
               ◄─────────────── DATA PLANE (LƯU LƯỢNG THẬT) ───────────────►
```

```mermaid
graph TD
    classDef control fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef app fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef proxy fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    subgraph CTRL_PLANE ["🧠 CONTROL PLANE (ISTIO / LINKERD)"]
        CP["👑 Mesh Control Plane<br/>• Cấp phát chứng chỉ mTLS<br/>• Luật Canary / Retry / Timeout<br/>• Gom Metrics & Tracing"]:::control
    end

    subgraph POD_A ["📦 K8S POD A: ORDER SERVICE"]
        AppA["⚙️ Order Service (Java)<br/>(Code nghiệp vụ thuần túy)"]:::app
        ProxyA["🛡️ Envoy Sidecar A<br/>(Tự mã hóa mTLS + Retry)"]:::proxy
        AppA -->|"HTTP nội bộ localhost"| ProxyA
    end

    subgraph POD_B ["📦 K8S POD B: PAYMENT SERVICE"]
        ProxyB["🛡️ Envoy Sidecar B<br/>(Giải mã mTLS + Ghi Metrics)"]:::proxy
        AppB["⚙️ Payment Service (Go)<br/>(Code nghiệp vụ thuần túy)"]:::app
        ProxyB -->|"HTTP nội bộ localhost"| AppB
    end

    CP -.->|"1. Cấu hình & Cert"| ProxyA
    CP -.->|"1. Cấu hình & Cert"| ProxyB
    ProxyA -->|"2. Giao tiếp mTLS bảo mật + Tracing"| ProxyB
```

### 3. Bốn Năng Lực Tối Thượng Của Service Mesh
1. **Zero-Trust Security (mTLS tự động)**: Mọi gói tin đi ra khỏi Pod đều được Sidecar tự động mã hóa và xác thực danh tính hai chiều (Mutual TLS), tự động xoay vòng chứng chỉ 24h/lần mà dev không cần viết 1 dòng code bảo mật!
2. **Traffic Management nâng cao**:
   - **Canary Release**: Đẩy 5% user sang `payment-service:v2`, 95% giữ ở `v1`, thấy không lỗi thì nâng dần lên 100%.
   - **Traffic Mirroring (Shadowing)**: Sao chép lưu lượng thật từ `v1` bắn ngầm sang `v2` để test chịu tải mà không ảnh hưởng người dùng.
3. **Resilience (Chịu lỗi ở tầng mạng)**: Tự cấu hình Timeout, Exponential Retry, Circuit Breaking và **Fault Injection** (cố tình tiêm độ trễ 2 giây để kiểm thử khả năng chịu lỗi của hệ thống).
4. **Observability tự động**: Chỉ cần bật Service Mesh là tự có bản đồ toàn bộ dịch vụ đang gọi nhau (Kiali), biểu đồ độ trễ p95/p99 (Grafana/Prometheus) cho mọi ngôn ngữ!

---

### ⚖️ 4. Phân Biệt Rành Mạch: API Gateway vs Service Mesh

Đây là câu hỏi cực kỳ phổ biến trong phỏng vấn System Design:

| Tiêu chí | 🛡️ API Gateway (Nginx, Kong, Spring Cloud Gateway) | 🕸️ Service Mesh (Istio, Linkerd, Cilium) |
| :--- | :--- | :--- |
| **Hướng lưu lượng** | **North – South** *(Từ người dùng ngoài Internet đi VÀO hệ thống)* | **East – West** *(Giao tiếp NỘI BỘ giữa các Microservices với nhau)* |
| **Vị trí triển khai** | Đứng ở **cửa ngõ biên (Edge)** — 1 điểm vào tập trung | Rải đều thành các **Sidecar Proxy** chạy kẹp bên cạnh từng Service |
| **Nhiệm vụ chính** | Xác thực người dùng (JWT/OAuth2), Rate Limiting theo user/IP, Routing URL công khai, SSL Termination | Mã hóa mTLS nội bộ, Canary giữa các service, Retry/Circuit Breaker nội bộ, Observability toàn cụm |
| **Có dùng chung không?** | **CÓ!** Trong hệ thống Kubernetes lớn, **API Gateway đứng gác cổng ngoài**, còn **Service Mesh lo toàn bộ giao thông bên trong**! | |

### ⚠️ Khi Nào KHÔNG Nên Dùng Service Mesh?
- Nếu hệ thống của bạn là **Monolith**, hoặc chỉ có dưới **10–15 Microservices cùng dùng chung 1 ngôn ngữ** (VD: toàn bộ đều là Spring Boot ➔ dùng luôn Resilience4j + OpenTelemetry sẽ nhẹ và đơn giản hơn nhiều!).
- **Cái giá của Service Mesh**: Mỗi Pod phải gánh thêm 1 container Envoy Proxy (tốn thêm RAM/CPU và thêm 1–2ms độ trễ ở mỗi hop mạng) + đòi hỏi đội ngũ Platform/DevOps có trình độ cao về Kubernetes để vận hành.

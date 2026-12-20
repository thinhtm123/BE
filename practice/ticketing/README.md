# 🎟️ Ticketing — Hệ Thống Bán Vé Sự Kiện

Dự án thực hành Backend. Bài toán lõi không phải CRUD, mà là: **10.000 người tranh nhau 500 vé trong 10 giây**.

Nguyên tắc xuyên suốt: **mỗi hạ tầng chỉ được cắm vào sau khi đã đo được nỗi đau mà nó giải quyết.** Không lắp Redis vì "cần có cache", mà lắp vì đã thấy PostgreSQL nghẹt.

---

## 🚀 Chạy Dự Án

### Bước 1: Bật PostgreSQL

```powershell
docker compose -f practice/ticketing/docker-compose.yml up -d
```

Cổng **5434** (5432 đã bị PostgreSQL cài trên Windows chiếm, 5433 là của `docker-practice`).
User / password / database: `ticketing` / `ticketing` / `ticketing`.

### Bước 2: Chạy ứng dụng

```powershell
cd practice/ticketing; ./mvnw spring-boot:run
```

Flyway sẽ tự tạo 4 bảng và nạp dữ liệu mẫu trong lần chạy đầu tiên.

### Bước 3: Thử API

```powershell
curl http://localhost:8080/api/events
```

| Method | Endpoint | Mô tả |
|---|---|---|
| `GET` | `/api/events` | Danh sách sự kiện (lọc tuỳ chọn `?city=Hà Nội`) |
| `GET` | `/api/events/{id}` | Chi tiết kèm các loại vé |
| `POST` | `/api/events` | Tạo sự kiện mới (kèm ít nhất 1 loại vé) |
| `GET` | `/actuator/health` | Trạng thái ứng dụng + kết nối DB |

### Dọn dẹp

```powershell
docker compose -f practice/ticketing/docker-compose.yml down -v
```

---

## 🧪 Hai Cách Thử API

### Swagger UI — nghịch trực quan

Mở **http://localhost:8080/swagger-ui.html**, bấm vào endpoint rồi bấm **Try it out** là gửi request thật.

Không phải viết dòng code nào: springdoc tự quét `@GetMapping`/`@PostMapping`, và tự đọc cả `@NotBlank`, `@Min`, `@Future` trong DTO để sinh form kèm ràng buộc. Đặc tả OpenAPI dạng JSON nằm ở `/v3/api-docs` — đây chính là trường phái **Code-First** trong `intro/openapi_specification.md`.

Tới GĐ2 khi có JWT thì Swagger UI có nút **Authorize** để dán token, đỡ phải tự thêm header mỗi lần.

> ⚠️ Swagger đã bị **tắt ở profile `prod`**. Để mở ở production là tặng kẻ tấn công bản đồ đầy đủ của toàn bộ API kèm cấu trúc dữ liệu (`security/08`).

### File `requests.http` — kịch bản lưu trong Git

Mở [`requests.http`](./requests.http), bấm nút ▶ bên trái mỗi request (IntelliJ có sẵn, VS Code cần extension **REST Client**).

Khác Swagger ở chỗ nó **nằm trong Git**, nên các kịch bản kiểm thử tay đi theo dự án. File đã có sẵn cả các ca lỗi: thiếu loại vé, ngày trong quá khứ, số lượng vé bằng 0, và một request mang sẵn `X-Request-Id` để lần vết trong log.

Nói ngắn: Swagger để khám phá API, `requests.http` để lặp lại kịch bản quen thuộc.

---

## 📐 Cấu Trúc: Chia Theo Nghiệp Vụ, Không Chia Theo Tầng

```
com.shop.ticketing
├── catalog/            sự kiện, loại vé
│   ├── web/            Controller
│   ├── dto/            Request/Response (web và service cùng dùng)
│   ├── service/        điều phối, mở/đóng transaction
│   ├── domain/         Entity + quy tắc nghiệp vụ
│   └── repository/     Repository
├── booking/            (GĐ1) đặt vé — trái tim dự án
├── payment/            (GĐ6) thanh toán + circuit breaker
├── search/             (GĐ5) đồng bộ & truy vấn Elasticsearch
├── notification/       (GĐ4) consumer Kafka gửi email
└── shared/             Money, exception, cấu hình chung
```

**Quy tắc sống còn**: không package nào được `import` thẳng class trong `domain` của package khác. Muốn nói chuyện thì qua interface công khai hoặc qua domain event. Nhờ vậy tới GĐ8 muốn tách `search` thành service riêng thì chỉ việc bê nguyên thư mục ra.

Đây là **modular monolith** — monolith nhưng ranh giới rõ như microservices.

### Vì sao không chia theo tầng như tutorial thường dạy

Convention phổ biến là `controller/` `service/` `repository/` `entity/` `dto/` ở cấp cao nhất. Dự án này cố ý đi khác, nhưng **chỉ ở chỗ chia package**, còn tên các lớp bên trong thì giữ đúng chuẩn chung.

| Quyết định | Lý do |
|---|---|
| Chia theo nghiệp vụ, không theo tầng | Tách service về sau chỉ việc bê nguyên thư mục. Spring Modulith (dự án chính thức của Spring) cũng bắt buộc chia kiểu này |
| `repository/` chứ không phải `store/` | Chính Spring đặt tên: `JpaRepository`, `@Repository`. Đi ngược framework không được lợi gì |
| `dto/` tách khỏi `web/` | Cả `web` lẫn `service` đều cần DTO. Để DTO trong `web` thì `service` phải import ngược lên tầng web — sai chiều phụ thuộc. Tách ra thành `web → dto ← service`, không ai trỏ ngược vào ai |
| Mỗi record một file | Trước gom chung `EventDtos` cho gọn, nhưng import kiểu `EventDtos.CreateEventRequest` vừa dài vừa ngược convention Spring |
| `domain/` chứ không phải `entity/` | Nhắc rằng quy tắc nghiệp vụ nằm trong entity (`Event.openForSale()`), không nằm ở service |

Nguyên tắc: **chỉ đi khác convention khi đổi lại được một lợi ích cụ thể.**

---

## 🗺️ Lộ Trình Theo Giai Đoạn

| GĐ | Nội dung | Kiến thức áp dụng | Xong khi |
|:--:|---|---|---|
| **0** ✅ | Khung + nghiệp vụ lõi, chỉ Spring Boot + PostgreSQL | `spring-boot/02`, `PostgreSQL/33` | Gọi được API danh sách & chi tiết sự kiện |
| **1** ⭐ | **Tự tay phá rồi tự tay sửa** bug bán lố vé | `more-ab-db/01` | Bán lố = 0, có bảng so sánh 3 cách khoá |
| **2** | JWT + RBAC + rate limit | `authen/01`, `spring-boot/11`, `security/09` | Không token thì không đặt được vé |
| **3** | Redis: giữ chỗ 10 phút (TTL) + cache trang chi tiết | `caching/03` | Query xuống DB giảm, có số đo |
| **4** | Kafka + **Outbox Pattern** tách việc phụ | `message-brokers/03`, `04` | Tắt consumer 5 phút, bật lại không sót event |
| **5** | Elasticsearch: tìm kiếm fuzzy + lọc + aggregation | `search-engines/01` | Xoá index rồi reindex lại được từ PostgreSQL |
| **6** | Resilience4j + Idempotency Key | `spring-boot/24` | Payment chết 100% mà API vẫn trả lời tử tế |
| **7** | Dockerfile multi-stage, Nginx, Actuator, CI | `containers/03`, `nginx/01`, `CICD/01` | Người lạ clone về, `docker compose up` là chạy |
| **8** | (Tuỳ chọn) Tách 1 service + replica đọc | `architecture/01`, `PostgreSQL/31` | — |

Hai mốc quyết định giá trị cả dự án: **GĐ1** (tái hiện oversell) và **GĐ4** (outbox không mất event). Thiếu thời gian thì cắt GĐ8, cắt tính năng, nhưng đừng cắt hai cái đó.

---

## 🎯 Những Quyết Định Đã Gài Sẵn Cho Giai Đoạn Sau

| Thứ | Nằm ở đâu | Để làm gì |
|---|---|---|
| Cột `version` | `ticket_types` | Optimistic locking ở GĐ1 (`@Version`) |
| `CHECK (quantity >= 0)` | `V1__init_schema.sql` | Chốt chặn **cuối cùng** ở tầng DB: code sai thế nào cũng không cho âm |
| `unit_price_vnd` | `order_items` | Chụp giá tại thời điểm mua — admin đổi giá thì hoá đơn cũ giữ nguyên |
| `left join fetch` | `EventRepository` | Tránh N+1 (`PostgreSQL/34`) |
| `open-in-view: false` | `application.yml` | Không giữ connection suốt vòng đời request |
| `ddl-auto: validate` | `application.yml` | Flyway là nguồn sự thật của schema, Hibernate chỉ kiểm tra |
| `ProblemDetail` | `ApiExceptionHandler` | Lỗi theo RFC 7807, không lộ stack trace (`security/11`) |

---

## 📋 Cơ Chế Log

**Chỉ in ra `stdout`, không ghi file.** Nguyên tắc 11 của 12-Factor App (`architecture/02`): log là luồng sự kiện, app không lo chuyện lưu trữ. Ghi vào `logs/app.log` trong container là mất sạch khi container chết, và 2 instance cùng ghi 1 file thì hỏng. Việc gom log là của Filebeat/Fluent Bit ở GĐ7.

**Mỗi request có một mã định danh.** `RequestLoggingFilter` nhận `X-Request-Id` từ phía gọi, không có thì tự sinh, nhét vào MDC rồi trả lại qua header response. Nhờ đó lọc ra được toàn bộ dấu vết của đúng một request giữa hàng nghìn dòng log trộn lẫn.

```
Dev   (dễ đọc bằng mắt):
INFO [ticketing,prod-demo-1] --- RequestLoggingFilter : GET /api/events -> 200 (155 ms)
                   ↑ requestId nằm trong mọi dòng log của request đó

Prod  (--spring.profiles.active=prod, JSON chuẩn ECS):
{"@timestamp":"...","log":{"level":"INFO","logger":"...RequestLoggingFilter"},
 "message":"GET /api/events -> 200 (155 ms)","requestId":"prod-demo-1","ecs":{"version":"8.11"}}
```

Định dạng ECS (Elastic Common Schema) dùng `logging.structured.format.console` — tính năng có sẵn từ Spring Boot 3.4, không cần thư viện ngoài. Đổ thẳng vào Elasticsearch là khớp tên trường, không phải viết pipeline bóc tách bằng regex. `requestId` thành **trường riêng** nên lọc được `requestId: "abc123"` trong Kibana.

**Ba quy tắc đã gài trong code:**

| Quy tắc | Vì sao |
|---|---|
| Không log body, header, query string | Body chứa mật khẩu, header chứa token (`security/11`). Đó cũng là lý do không dùng `CommonsRequestLoggingFilter` của Spring — nó log cả payload |
| Lỗi 4xx log mức `debug`, chỉ 5xx mới `error` | Khách gõ sai id không phải sự cố. Log error cho 4xx là tự làm ngập cảnh báo rồi tập cho cả đội thói quen phớt lờ nó |
| `MDC.remove()` trong khối `finally` | Thread được tái sử dụng (nhất là virtual thread). Quên dọn là request sau mang nhầm mã của request trước |

Mã từ client còn bị lọc ký tự lạ và cắt ngắn 64 ký tự — chống **log injection** (nhét ký tự xuống dòng vào header để giả mạo dòng log).

**Soi SQL khi cần**: bỏ comment 2 dòng `org.hibernate.SQL` / `org.hibernate.orm.jdbc.bind` trong `application.yml`. Sẽ cần ở GĐ1 để xem Hibernate thực sự sinh ra câu `UPDATE` nào.

**Tiếng Việt trong console Windows**: nếu log hiện ra `?? t?o s? ki?n` thì chạy `chcp 65001` trước khi `java -jar`.

Chưa làm (để đúng giai đoạn): gom log tập trung bằng ELK (GĐ7), và `traceId`/`spanId` xuyên nhiều service bằng Micrometer Tracing + OpenTelemetry (GĐ8) — lúc đó `requestId` thủ công này sẽ được thay bằng trace context chuẩn W3C.

---

## ⚙️ Lưu Ý Môi Trường (Máy Này)

**Không dùng Lombok.** Lombok 1.18.38 chưa chạy được trên JDK 25 — annotation processor im lặng không sinh getter, báo lỗi `cannot find symbol`. Getter/constructor viết tay. Đổi lại không có phép màu nào bị giấu.

**springdoc phải khớp phiên bản Spring Boot.** Dự án chạy Boot **3.5.9** + springdoc **2.8.17**. Với Boot 3.5.0 thì springdoc 2.8.17 làm app chết ngay lúc khởi động (`Invalid mapping pattern detected: /swagger-ui/**/*swagger-initializer.js`), và cách `ant_path_matcher` mà thông báo lỗi gợi ý thì vô tác dụng vì resource handler luôn dùng `PathPatternParser`. Chi tiết ghi trong comment ở `pom.xml`.

**Avast chặn TLS tới Maven Central.** Avast Web/Mail Shield cắt HTTPS ra quét rồi ký lại bằng chứng thư riêng. Chứng thư gốc đó nằm trong kho của Windows nên trình duyệt, `curl`, `docker` đều bình thường — nhưng Java có kho riêng (`cacerts`) nên Maven báo `PKIX path building failed`.

Cách xử lý đang dùng (không cần quyền Administrator, không đụng vào JDK hệ thống): tạo một bản sao truststore riêng rồi chỉ Maven dùng bản đó.

```powershell
setx MAVEN_OPTS "-Djavax.net.ssl.trustStore=C:/Users/ECO1176-THINHND/.m2/cacerts-avast -Djavax.net.ssl.trustStorePassword=changeit"
```

Dựng lại truststore đó khi nâng cấp JDK:

```powershell
Export-Certificate -Cert (Get-ChildItem Cert:\LocalMachine\Root | Where-Object { $_.Subject -like "*Avast*" } | Select-Object -First 1) -FilePath "$env:USERPROFILE\.m2\avast-root.cer"
```

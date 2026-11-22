# 🎯 Functional Testing (Kiểm Thử Chức Năng): Đảm Bảo Đúng Nghiệp Vụ Từ Góc Nhìn Người Dùng

> **Functional Testing** là phương pháp **kiểm thử hộp đen (Black-Box Testing)** nhằm xác minh hệ thống Backend hoạt động đúng theo **yêu cầu nghiệp vụ (Business Requirements / Acceptance Criteria)**.  
> Người kiểm thử không quan tâm bên trong code viết bằng thuật toán gì hay dùng ORM nào — chỉ quan tâm: *"Với đầu vào X (HTTP Request), hệ thống có trả về đúng đầu ra Y (HTTP Response + Trạng thái hệ thống) mà khách hàng mong đợi hay không?"*

---

## 🏛️ 1. Phân Biệt Functional Testing vs Integration Testing vs E2E Testing

Đây là 3 khái niệm rất dễ gây nhầm lẫn trong phỏng vấn và thực tế dự án:

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                 SO SÁNH INTEGRATION VS FUNCTIONAL VS E2E                     │
├──────────────────────────┬───────────────────────────┬───────────────────────┤
│   INTEGRATION TESTING    │    FUNCTIONAL TESTING     │     E2E TESTING       │
├──────────────────────────┼───────────────────────────┼───────────────────────┤
│ • Mục tiêu kỹ thuật:     │ • Mục tiêu nghiệp vụ:     │ • Mục tiêu trải nghiệm│
│   "Các module/DB có nói  │   "Tính năng Đặt Hàng có │   "Toàn bộ hệ thống   │
│   chuyện được với nhau?" │   đúng spec không?"       │   từ UI -> BE -> DB?" │
│ • Có thể mock 1 phần     │ • Test theo Acceptance    │ • Chạy trên môi trường│
│   dịch vụ bên ngoài.     │   Criteria (Black-box).   │   giống Prod 100%     │
│ • Góc nhìn: Developer.   │ • Góc nhìn: Business/QA.  │   (gồm cả Frontend).  │
└──────────────────────────┴───────────────────────────┴───────────────────────┘
```

```mermaid
flowchart LR
    classDef client fill:#1e293b,stroke:#475569,stroke-width:2px,color:#fff;
    classDef api fill:#1d4ed8,stroke:#3b82f6,stroke-width:2px,color:#fff;
    classDef check fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;

    Req["📱 Client / Test Suite (Gửi API Request)"]:::client
    BlackBox["⬛ Hệ Thống Backend (Black Box)"]:::api
    Resp["✅ Kiểm Chứng HTTP Status, Body & Side Effects"]:::check

    Req -->|"POST /api/v1/orders (Token + Payload)"| BlackBox
    BlackBox -->|"201 Created + Order JSON + Trừ tồn kho"| Resp
```

---

## 🧪 2. Các Kịch Bản Functional Testing Trọng Tâm Cho Backend API

Khi viết Functional Test cho một tính năng (ví dụ: **API Đặt hàng & Thanh toán**), bạn phải bao phủ đủ 5 nhóm kịch bản sau:

1. **Happy Path (Luồng chuẩn):**
   - User đăng nhập hợp lệ ➔ Thêm hàng vào giỏ ➔ Áp mã giảm giá ➔ Đặt hàng thành công (`201 Created`), số lượng tồn kho giảm tương ứng, email xác nhận được xếp vào hàng đợi.
2. **Boundary & Edge Cases (Giá trị biên):**
   - Đặt số lượng `0`, số lượng âm `-1`, hoặc đặt đúng bằng số lượng tồn kho cuối cùng (`stock = 1`).
   - Chuỗi quá dài vượt giới hạn ký tự, ký tự đặc biệt Unicode/Emoji.
3. **Validation & Error Handling (Bắt lỗi đầu vào):**
   - Thiếu trường bắt buộc, sai định dạng email ➔ Phải trả đúng `400 Bad Request` hoặc `422 Unprocessable Entity` kèm thông báo lỗi rõ ràng, **không bao giờ được trả `500 Internal Server Error`**.
4. **Authentication & Authorization (Bảo mật & Phân quyền):**
   - Chưa đăng nhập gọi API ➔ `401 Unauthorized`.
   - User thường gọi API của Admin hoặc cố sửa đơn hàng của User khác (IDOR) ➔ `403 Forbidden`.
5. **Idempotency & Concurrency (Tính bất biến):**
   - Bấm gửi cùng một request tạo thanh toán 2 lần với cùng `Idempotency-Key` ➔ Hệ thống chỉ tạo 1 đơn hàng và chỉ trừ tiền 1 lần.

---

## 🔄 3. Minh Họa Luồng Functional Test Một Nghiệp Vụ Hoàn Chỉnh

Dưới đây là một kịch bản Functional Test theo phong cách **Given - When - Then** kiểm thử luồng nghiệp vụ **Chuyển tiền**:

```mermaid
sequenceDiagram
    autonumber
    actor QA as 🧪 Functional Test Suite
    participant API as 🛡️ Backend API Gateway
    participant Sys as ⚙️ Hệ Thống (Black Box)

    Note over QA,Sys: TRƯỜNG HỢP 1: Chuyển tiền hợp lệ (Happy Path)
    QA->>API: POST /api/login (Lấy JWT Token của User A)
    API-->>QA: Trả về 200 OK và Access Token
    QA->>API: POST /api/transfers (Bearer Token, gửi 500k cho User B)
    API->>Sys: Xác thực, kiểm tra số dư và thực hiện giao dịch
    Sys-->>API: Giao dịch thành công
    API-->>QA: Trả về 200 OK và mã giao dịch
    QA->>API: GET /api/accounts/me (Kiểm tra lại số dư của A)
    API-->>QA: Trả về số dư đã bị trừ đúng 500k

    Note over QA,Sys: TRƯỜNG HỢP 2: Chuyển quá số dư hiện có (Business Rule Error)
    QA->>API: POST /api/transfers (Gửi 999 tỷ cho User B)
    API->>Sys: Kiểm tra ràng buộc nghiệp vụ
    Sys-->>API: Từ chối giao dịch do không đủ số dư
    API-->>QA: Trả về 422 Unprocessable Entity kèm mã lỗi INSUFFICIENT_BALANCE
```

---

## 🛠️ 4. Công Cụ Viết Functional Testing Phổ Biến Cho Backend

| Hệ Sinh Thái | Công Cụ Tiêu Biểu | Đặc Điểm Nổi Bật |
| :--- | :--- | :--- |
| **Java / Spring Boot** | **REST Assured**, MockMvc, Karate DSL | Cú pháp BDD (`given().when().then()`), tích hợp cực mượt với JUnit 5. |
| **Node.js / TypeScript** | **Supertest**, **Playwright API Testing**, Jest/Vitest | Nhẹ, chạy nhanh, Playwright hỗ trợ cả UI lẫn API Test trên cùng một repo. |
| **Python** | **pytest + httpx / requests** | Cú pháp ngắn gọn, fixture mạnh mẽ để tạo dữ liệu mẫu. |
| **Go** | `net/http/httptest`, **testify** | Tích hợp sẵn trong thư viện chuẩn, tốc độ thực thi cực nhanh. |
| **Độc lập ngôn ngữ (CI/CD)** | **Postman + Newman**, **Bruno CLI**, **k6** | QA có thể viết bộ collection rồi chạy tự động trong pipeline sau khi deploy lên Staging. |

---

## ✅ 5. Checklist Viết Functional Test Hiệu Quả

- [ ] **Chỉ giao tiếp qua Public Interface (HTTP/gRPC/GraphQL):** Không chọc tay trực tiếp vào các hàm nội bộ (Service/DAO) để giữ đúng tính chất Black-Box.
- [ ] **Test theo hành vi nghiệp vụ, không test theo chi tiết cài đặt:** Nếu ngày mai bạn refactor toàn bộ code bên trong từ REST sang gRPC hoặc đổi từ MySQL sang Postgres, bộ Functional Test vẫn phải chạy đúng logic nghiệp vụ.
- [ ] **Không phụ thuộc dữ liệu cứng trên Staging:** Mỗi bộ Functional Test nên tự tạo dữ liệu test qua API (hoặc seed riêng) và tự dọn dẹp sau khi chạy xong.
- [ ] **Tích hợp vào cổng Deploy (Deployment Gate):** Bắt buộc toàn bộ bộ Functional Smoke Test phải **PASS** trên môi trường Staging trước khi bấm nút deploy lên Production.

---

## 📚 6. Tài Liệu Liên Quan Trong Thư Mục Testing
- [Unit Testing (Kiểm Thử Đơn Vị)](file:///Users/thinhnguyen/DEVELOP/BE/testing/01_unit_testing.md)
- [Integration Testing (Kiểm Thử Tích Hợp)](file:///Users/thinhnguyen/DEVELOP/BE/testing/02_integration_testing.md)

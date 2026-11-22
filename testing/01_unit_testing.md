# 🧪 Unit Testing (Kiểm Thử Đơn Vị): Nền Móng Của Testing Pyramid

> **Unit Testing** là cấp độ kiểm thử nhỏ nhất, tập trung kiểm tra tính đúng đắn của **từng đơn vị code độc lập** (một hàm, một method, hoặc một class) trong trạng thái **cô lập hoàn toàn** với Database, Network hay File System.  
> Trong **Testing Pyramid (Kim tự tháp kiểm thử)**, Unit Test chiếm tỷ trọng lớn nhất (~70%) vì tốc độ chạy tính bằng mili-giây và khả năng phát hiện lỗi logic ngay khi vừa viết code.

---

## 🏛️ 1. Vị Trí Trong Testing Pyramid & Bản Chất Cô Lập

```
                      /\
                     /  \       Functional / E2E Tests (~10%)
                    /────\      • Chậm, tốn tài nguyên, test toàn luồng nghiệp vụ
                   /      \
                  /────────\    Integration Tests (~20%)
                 /          \   • Test kết nối App <-> DB / Redis / Kafka / HTTP
                /────────────\
               /              \ Unit Tests (~70%)  ◄── ĐÂY LÀ NỀN MÓNG
              /────────────────\• Siêu nhanh (ms), cô lập hoàn toàn bằng Mock/Stub
```

```mermaid
flowchart TD
    classDef unit fill:#0f766e,stroke:#14b8a6,stroke-width:2px,color:#fff;
    classDef double fill:#1d4ed8,stroke:#3b82f6,stroke-width:2px,color:#fff;
    classDef real fill:#64748b,stroke:#94a3b8,stroke-width:2px,color:#fff;

    Test["🧪 Unit Test Runner"]:::unit
    Target["⚙️ Service / Business Logic (SUT)"]:::unit
    MockDB["🎭 Mock Repository (Giả lập DB)"]:::double
    MockMail["🎭 Stub Email Client (Giả lập SMTP)"]:::double
    RealDB["🗄️ Real PostgreSQL (Không chạm tới)"]:::real

    Test -->|"Gọi hàm cần test"| Target
    Target -->|"Gọi interface"| MockDB
    Target -->|"Gọi interface"| MockMail
    MockDB -.->|"Cô lập hoàn toàn"| RealDB
```

---

## 🧱 2. Cấu Trúc Chuẩn AAA (Arrange - Act - Assert)

Mọi Unit Test sạch sẽ và dễ đọc đều phải tuân theo cấu trúc 3 phần **AAA** (hoặc *Given - When - Then*):

1. **Arrange (Chuẩn bị):** Khởi tạo dữ liệu đầu vào, cấu hình Mock/Stub trả về giá trị giả định.
2. **Act (Thực thi):** Gọi đúng 1 hàm/phương thức cần kiểm tra (**SUT - System Under Test**).
3. **Assert (Kiểm chứng):** So sánh kết quả trả về hoặc hành vi gọi Mock với kỳ vọng.

```java
@Test
void calculateDiscount_ShouldApply20Percent_WhenUserIsVip() {
    // 1. ARRANGE: Chuẩn bị dữ liệu & Mock
    User vipUser = new User("U1", UserTier.VIP);
    Order order = new Order(100_000);

    // 2. ACT: Gọi hàm cần test
    long finalPrice = pricingService.calculateFinalPrice(order, vipUser);

    // 3. ASSERT: Kiểm tra kết quả
    assertEquals(80_000, finalPrice);
}
```

---

## 🎭 3. Test Doubles: Phân Biệt Mock, Stub, Fake, Spy, Dummy

Để cô lập hàm cần test khỏi các phụ thuộc bên ngoài, ta dùng **Test Doubles**:

| Loại | Bản Chất & Mục Đích Sử Dụng | Ví Dụ Thực Tế |
| :--- | :--- | :--- |
| **Dummy** | Đối tượng rỗng truyền vào chỉ để đủ tham số hàm, không bao giờ được dùng tới. | Truyền `null` hoặc `new Logger()` rỗng. |
| **Stub** | Trả về **dữ liệu cứng (Hardcoded)** khi bị gọi để dẫn dắt luồng test (kiểm tra **State**). | `when(userRepo.findById(1)).thenReturn(mockUser);` |
| **Mock** | Giống Stub nhưng dùng để kiểm chứng **Hành vi (Behavior)**: hàm có được gọi đúng số lần, đúng tham số không. | `verify(emailService, times(1)).sendReceipt(any());` |
| **Spy** | Bọc quanh object thật: chạy logic thật nhưng ghi lại lịch sử các lần gọi để kiểm tra sau. | Theo dõi một list thật xem `add()` được gọi mấy lần. |
| **Fake** | Bản cài đặt nhẹ nhưng **hoạt động thật** (thường lưu trên RAM) thay cho hệ thống nặng. | `InMemoryUserRepository` dùng `HashMap` thay cho PostgreSQL. |

---

## ⚡ 4. Nguyên Tắc F.I.R.S.T Cho Unit Test Chuẩn Mực

- **F — Fast (Nhanh):** Toàn bộ bộ Unit Test (hàng nghìn test) phải chạy xong trong vài giây để dev sẵn sàng chạy trước mỗi lần commit.
- **I — Independent (Độc lập):** Test A không được phụ thuộc vào kết quả hay thứ tự chạy của Test B.
- **R — Repeatable (Lặp lại được):** Chạy trên máy Dev, máy CI/CD, hay lúc mất mạng đều phải cho cùng một kết quả.
- **S — Self-Validating (Tự kiểm chứng):** Kết quả chỉ có **PASS (Xanh)** hoặc **FAIL (Đỏ)**, không bắt người đọc tự soi log console.
- **T — Timely (Kịp thời):** Viết song song với code nghiệp vụ (hoặc viết trước theo **TDD — Test-Driven Development**).

---

## 📊 5. Code Coverage & Cạm Bẫy Cần Tránh

- **Line Coverage vs Branch Coverage:**
  - *Line Coverage:* Đếm % số dòng code đã được chạy qua.
  - *Branch Coverage:* Đếm % các nhánh rẽ (`if / else / switch`) đã được test cả chiều `true` lẫn `false`. **(Quan trọng hơn nhiều!)**
- **Cạm bẫy "100% Coverage":** Đạt 100% coverage không đồng nghĩa code không có bug nếu các `assert` viết hời hợt (chỉ chạy qua dòng code cho có nhưng không kiểm tra giá trị biên, null, ngoại lệ).
- **Mục tiêu thực tế:** Tập trung **80% - 90%+** ở tầng **Domain / Business Logic** (tính tiền, phân quyền, state machine), không cần ép viết Unit Test cho Getter/Setter hay DTO đơn thuần.

---

## 📚 6. Tài Liệu Liên Quan Trong Thư Mục Testing
- [Integration Testing (Kiểm Thử Tích Hợp)](file:///Users/thinhnguyen/DEVELOP/BE/testing/02_integration_testing.md)
- [Functional Testing (Kiểm Thử Chức Năng)](file:///Users/thinhnguyen/DEVELOP/BE/testing/03_functional_testing.md)

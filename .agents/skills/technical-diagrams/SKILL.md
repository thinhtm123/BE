---
name: technical-diagrams
description: >-
  Expert guidelines and templates for creating bulletproof technical diagrams
  (Mermaid + ASCII Architecture Art) for backend architecture, authentication flows,
  database designs, and distributed systems. Use whenever writing, auditing, or refactoring
  diagrams in markdown documentation.
---

# Technical Diagrams & Architecture Visualizations Skill

Kỹ năng này hướng dẫn thiết kế và kiểm thử sơ đồ kỹ thuật chuẩn mực, đảm bảo **hiển thị 100% không lỗi** trên mọi nền tảng (VS Code Preview, GitHub, Gitlab, Terminal, Text Editor).

---

## 1. Mẫu Sơ Đồ Đôi (ASCII Art + Mermaid Template)

Khi mô tả kiến trúc phân tán hoặc luồng xử lý dữ liệu phức tạp, luôn cung cấp 2 góc nhìn:

### A. Mẫu Sơ Đồ Tuần Tự (Sequence Flow)

```
  [ 🌐 Client / Browser ]            [ ⚙️ Backend Gateway ]           [ 🗄️ Database / Cache ]
            │                                │                                      │
            │── 1. Gửi Yêu Cầu ─────────────▶│                                      │
            │                                │── 2. Xử lý & Truy vấn ──────────────▶│
            │◀── 3. Trả về Kết quả ──────────│◀── Dữ liệu phản hồi ─────────────────│
```

```mermaid
sequenceDiagram
    autonumber
    actor Client as 🌐 Client
    participant GW as ⚙️ Gateway
    participant DB as 🗄️ Database

    Client->>GW: 1. Request API
    GW->>DB: 2. Query Data
    DB-->>GW: Dữ liệu phản hồi
    GW-->>Client: 3. Response 200 OK
```

### B. Mẫu Sơ Đồ Khối Kiến Trúc & So Sánh Phân Tầng (Architecture Topology & Layered Comparison)

> ⚠️ **QUY TẮC BỐ CỤC BẮT BUỘC (TRÁNH SƠ ĐỒ RỐI MẮT / KHÓ NHÌN):**
> 1. **CẤM vẽ Flowchart "thả nổi" (Flat Ungrouped Nodes):** Tuyệt đối không khai báo 7-10 node rời rạc nối mũi tên chằng chịt với nhau mà không có khung `subgraph` gom nhóm. Kiểu vẽ phẳng rẽ nhánh từ 1 gốc chung kèm chữ dài trên mũi tên sẽ làm biểu đồ bị lệch, rối và cực kỳ khó nhìn.
> 2. **Bắt buộc gom nhóm bằng `subgraph` + Dùng Card đa dòng (`<br/>`):**
>    - Khi so sánh 2 kiến trúc (VD: *VM vs Container*, *Cách Sai vs Cách Chuẩn*, *Control Plane vs Worker Node*), phải tách thành các khối `subgraph` song song rõ ràng.
>    - Gộp thông tin chi tiết vào bên trong node bằng thẻ `<br/>` (tạo thành dạng Card thông tin gọn gàng) thay vì đẻ thêm nhiều node con vụn vặt hoặc nhét câu văn dài lên mũi tên.
> 3. **Đồng bộ chiều phân tầng với ASCII Box Art:** Nếu sơ đồ ASCII vẽ theo thứ tự từ trên xuống (**App ở trên ➔ OS/Runtime ở giữa ➔ Kernel/Hardware ở dưới**), thì sơ đồ Mermaid cũng phải đi đúng thứ tự `App --> Runtime --> Hardware` (tuyệt đối không vẽ ngược lại `Hardware --> App`).
> 4. **Luôn thêm `font-weight:bold` vào `classDef`** để chữ trong khối hộp rõ nét, dễ đọc.

```
               ┌────────────────────────────────────────────────────────┐
               │                 TIÊU ĐỀ HỆ THỐNG / CỤM                 │
               └────────────────────────────────────────────────────────┘
                                           │
                        ┌──────────────────┴──────────────────┐
                        ▼                                     ▼
             ┌─────────────────────┐               ┌─────────────────────┐
             │       Node A        │◀─────────────▶│       Node B        │
             │   (Read + Write)    │    Gossip     │     (Read Only)     │
             └─────────────────────┘               └─────────────────────┘
```

```mermaid
graph TD
    classDef primary fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold;
    classDef secondary fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph CLUSTER ["TIÊU ĐỀ HỆ THỐNG / CỤM"]
        A["👑 Node A (Primary)<br/>• Read + Write<br/>• Port: 5432"]:::primary
        B["👥 Node B (Replica)<br/>• Read Only<br/>• Async WAL Stream"]:::secondary

        A <-->|"Gossip Protocol"| B
    end
```

---

## 2. Checklist Kiểm Tra Cú Pháp Mermaid Tránh Lỗi (Error Prevention Checklist)

Trước khi lưu file Markdown chứa Mermaid, hãy chạy checklist sau:

- [ ] **Bọc ngoặc kép `["..."]`:** Mọi node label trong Flowchart có chứa `()`, `/`, `&`, `?`, `=`, `<`, `>`, số, hoặc emoji.
- [ ] **Bọc ngoặc kép nhãn mũi tên `|"..."|`:** Mọi edge label có chứa `()` hoặc ký tự đặc biệt.
- [ ] **Không có `direction` trong `subgraph`:** Bỏ hoàn toàn `direction TB` hoặc `direction LR` bên trong các khối `subgraph`.
- [ ] **Không dùng dấu `;` trong `sequenceDiagram`:** Thay dấu chấm phẩy trong headers, cookies bằng dấu phẩy `,` hoặc gạch đứng `|`. Xóa `;` cuối câu lệnh SQL.
- [ ] **Không dùng dấu thăng `#` trong `sequenceDiagram`:** Ký tự `#` bị coi là comment làm cụt nội dung phía sau (`Xem sản phẩm #105` ❌ -> `Xem sản phẩm ID 105` ✅).
- [ ] **Không bọc ngoặc kép khi khai báo `actor / participant ... as ...`:** Viết `actor User as 📱 Người dùng`, KHÔNG viết `actor User as "📱 Người dùng"`.
- [ ] **Dùng `Note over` thay cho khối `alt / else / end` phức tạp:** Tránh sập renderer hoặc vỡ khung trên VS Code WebView.
- [ ] **Đúng thứ tự `Note over A,B`:** Luôn đảm bảo `A` đứng bên trái `B` trong sơ đồ tuần tự.
- [ ] **Không nối vào ID của `subgraph`:** Mũi tên phải nối từ/đến các node cụ thể (`nodeA --> nodeB`).

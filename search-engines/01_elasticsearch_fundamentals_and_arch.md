# 🔍 Elasticsearch: Inverted Index, Kiến Trúc Phân Tán, Query DSL & Vận Hành Production

> **Elasticsearch** là một công cụ tìm kiếm và phân tích dữ liệu phân tán mã nguồn mở (xây dựng trên thư viện lõi **Apache Lucene** bằng Java), giao tiếp qua **RESTful JSON API**.  
> Trong kiến trúc Backend hiện đại, Elasticsearch gánh vác 2 vai trò khổng lồ:
> 1. **Full-Text Search Engine**: Thanh tìm kiếm sản phẩm siêu tốc cho E-Commerce (Shopee, Tiki, Grab) — hỗ trợ tìm gần đúng, gõ sai chính tả, chấm điểm độ liên quan và lọc đa tiêu chí.
> 2. **Log & Metrics Analytics (ELK Stack)**: Trung tâm gom, lưu trữ và tra cứu hàng tỷ dòng Log từ hàng chục Microservices.

---

## 🐢 1. Tại Sao `PostgreSQL LIKE '%iphone%'` Không Thể Thay Thế Elasticsearch?

Khi bảng `products` chỉ có 1.000 dòng, câu SQL `WHERE name LIKE '%iphone%'` chạy rất nhanh. Nhưng khi lên tới **5.000.000 sản phẩm** và yêu cầu trải nghiệm người dùng như Shopee, RDBMS lộ ra **4 giới hạn chí mạng**:

| Vấn đề thực tế | 🗄️ PostgreSQL (`LIKE '%...%'`) | 🔍 Elasticsearch (Apache Lucene) |
| :--- | :--- | :--- |
| **Tốc độ tìm chuỗi con ở giữa** | ❌ Dấu `%` đứng đầu **vô hiệu hóa B-Tree Index** ➔ quét toàn bảng (`Seq Scan`), ăn cạn CPU! | ⚡ Tra bảng **Inverted Index** trong vài mili-giây (`< 10ms`) trên hàng chục triệu bản ghi! |
| **Gõ sai chính tả (*Fuzzy Search*)** | ❌ Khách gõ `"ifone 17 pro"` ➔ Trả về **0 kết quả**! | ✅ Tự tính khoảng cách ký tự (*Levenshtein Distance*) ➔ vẫn trả đúng `"iPhone 17 Pro"`! |
| **Xếp hạng độ liên quan (*Ranking*)** | ❌ Chỉ biết `Đúng` hoặc `Sai` (không biết sản phẩm nào khớp tốt hơn). | ✅ Tự tính điểm **`_score` (thuật toán BM25)** đẩy sản phẩm sát nghĩa nhất lên đầu! |
| **Lọc đa chiều & Đếm số lượng (*Facets*)** | ❌ Phải chạy nhiều câu `GROUP BY` nặng nề mỗi lần khách tích chọn lọc Giá + Hãng + Màu. | ✅ Dùng **Aggregations** trả về đồng thời cả danh sách sản phẩm lẫn bộ đếm theo Hãng/Giá trong 1 lần gọi! |

---

## 📖 2. Bí Mật Tốc Độ: Inverted Index & Text Analysis Pipeline

### 2.1. Inverted Index (Chỉ Mục Đảo Ngược) Là Gì?
Hãy tưởng tượng bạn cầm 1 cuốn sách dày 1.000 trang và muốn tìm mọi trang có nhắc tới từ `"Kafka"`:
- **Forward Index (Kiểu quét bảng SQL)**: Lật từ trang 1 đến trang 1.000 xem từng dòng có chữ `"Kafka"` không ➔ Cực chậm!
- **Inverted Index (Kiểu Elasticsearch)**: Lật thẳng ra **bảng mục lục từ vựng ở trang cuối sách**, tìm chữ `"kafka"` thấy ngay: **`Trang 12, 45, 308`** ➔ Tức thì!

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                 CÁCH ELASTICSEARCH XÂY DỰNG INVERTED INDEX                   │
├──────────────────────────────────────────────────────────────────────────────┤
│  DỮ LIỆU GỐC (DOCUMENTS):                                                    │
│  • Doc 1: "Điện thoại iPhone 17 Pro chính hãng"                              │
│  • Doc 2: "Ốp lưng iPhone 17 siêu mỏng"                                      │
│  • Doc 3: "Tai nghe AirPods Pro chính hãng"                                  │
│                                                                              │
│                      ▼  [ TEXT ANALYSIS PIPELINE ]  ▼                        │
│     (1. Character Filter -> 2. Tokenizer tách từ -> 3. Lowercase / Bỏ dấu)   │
│                                                                              │
│  BẢNG CHỈ MỤC ĐẢO NGƯỢC (INVERTED INDEX TRONG LUCENE):                       │
│  ┌──────────────┬─────────────────────────┬──────────────────────────────┐   │
│  │ Term (Token) │ Danh sách Doc ID        │ Tần suất / Vị trí (BM25)     │   │
│  ├──────────────┼─────────────────────────┼──────────────────────────────┤   │
│  │ "iphone"     │ [ Doc 1, Doc 2 ]        │ Doc1(pos 3), Doc2(pos 3)     │   │
│  │ "17"         │ [ Doc 1, Doc 2 ]        │ Doc1(pos 4), Doc2(pos 4)     │   │
│  │ "pro"        │ [ Doc 1, Doc 3 ]        │ Doc1(pos 5), Doc3(pos 4)     │   │
│  │ "chinh"      │ [ Doc 1, Doc 3 ]        │ ...                          │   │
│  └──────────────┴─────────────────────────┴──────────────────────────────┘   │
│  👉 Khách tìm "iphone pro": Lấy giao [1, 2] ∩ [1, 3] = Doc 1 lên Top 1!      │
└──────────────────────────────────────────────────────────────────────────────┘
```

### 2.2. Text Analysis Pipeline (Bộ Phân Tích Văn Bản)
Mỗi khi lưu dữ liệu (Index-time) hoặc tìm kiếm (Search-time), chuỗi văn bản đều đi qua **Analyzer** gồm 3 bước tuần tự:
1. **Character Filter**: Làm sạch chuỗi thô trước khi cắt (VD: xóa thẻ HTML `<b>iPhone</b>` ➔ `iPhone`, chuyển `&` ➔ `and`).
2. **Tokenizer**: Chặt câu thành từng từ đơn lẻ gọi là **Tokens** (VD: `"iPhone 17-Pro"` ➔ `["iPhone", "17", "Pro"]`).
3. **Token Filter**: Chuẩn hóa từng Token (VD: chuyển chữ thường `lowercase` ➔ `"iphone"`, bỏ dấu tiếng Việt `asciifolding` `"điện"` ➔ `"dien"`, bỏ từ nối vô nghĩa `stop words` như *"the, a, is"*, thêm từ đồng nghĩa `synonym` *"dt" = "điện thoại"*).

---

## 🏛️ 3. Kiến Trúc Phân Tán: Cluster, Node, Index & Shards

Để so sánh dễ hiểu nhất với PostgreSQL bạn đã học:

| Bên 🗄️ PostgreSQL | Bên 🔍 Elasticsearch | Ý nghĩa |
| :--- | :--- | :--- |
| Database / Table | **Index** *(VD: `products`)* | Tập hợp các tài liệu cùng loại |
| Row (Dòng) | **Document** *(1 cục JSON)* | 1 sản phẩm / 1 dòng log |
| Column (Cột) | **Field** | Các trường trong JSON (`name`, `price`, `brand`) |
| Schema | **Mapping** | Định nghĩa kiểu dữ liệu cho từng Field |
| Partition / Replica | **Primary Shard & Replica Shard** | Đơn vị lưu trữ vật lý chia nhỏ & nhân bản |

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                     ELASTICSEARCH CLUSTER (2 NODES)                          │
├─────────────────────────────────────┬────────────────────────────────────────┤
│         🖥️ NODE 1 (Server A)        │         🖥️ NODE 2 (Server B)           │
│  ┌───────────────────────────────┐  │  ┌───────────────────────────────┐     │
│  │ 👑 Primary Shard P0           │  │  │ 👑 Primary Shard P1           │     │
│  │    (Index: products)          │  │  │    (Index: products)          │     │
│  └───────────────┬───────────────┘  │  └───────────────┬───────────────┘     │
│                  │ (Replicate)      │                  │ (Replicate)         │
│                  ▼                  │                  ▼                     │
│  ┌───────────────────────────────┐  │  ┌───────────────────────────────┐     │
│  │ 👥 Replica Shard R1           │  │  │ 👥 Replica Shard R0           │     │
│  │    (Bản sao của P1)           │  │  │    (Bản sao của P0)           │     │
│  └───────────────────────────────┘  │  └───────────────────────────────┘     │
└─────────────────────────────────────┴────────────────────────────────────────┘
  💡 QUY TẮC VÀNG: Primary (P0) và Replica của nó (R0) KHÔNG BAO GIỜ nằm chung 1 Node!
```

```mermaid
graph TD
    classDef client fill:#14532d,stroke:#22c55e,stroke-width:2px,color:#fff,font-weight:bold
    classDef primary fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef replica fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold

    Client["⚙️ Backend App<br/>(REST JSON / Port 9200)"]:::client

    subgraph NODE_1 ["🖥️ NODE 1 (COORDINATING & DATA NODE)"]
        P0["👑 Primary Shard P0<br/>(Nhận Ghi & Đọc)"]:::primary
        R1["👥 Replica Shard R1<br/>(Chỉ Đọc & Dự phòng P1)"]:::replica
    end

    subgraph NODE_2 ["🖥️ NODE 2 (DATA NODE)"]
        P1["👑 Primary Shard P1<br/>(Nhận Ghi & Đọc)"]:::primary
        R0["👥 Replica Shard R0<br/>(Chỉ Đọc & Dự phòng P0)"]:::replica
    end

    Client -->|"Ghi / Tìm kiếm"| P0
    Client -->|"Ghi / Tìm kiếm"| P1
    P0 -.->|"Đồng bộ bản sao"| R0
    P1 -.->|"Đồng bộ bản sao"| R1
```

### ⚡ Đặc Tính Quan Trọng: Near Real-Time (NRT — Trễ ~1 Giây)
- Khi bạn vừa `POST` thêm 1 sản phẩm mới vào Elasticsearch, nó được ghi vào **In-Memory Buffer** + **Translog** (giống WAL của PostgreSQL để chống mất dữ liệu khi mất điện).
- Cứ mặc định mỗi **1 giây (`refresh_interval = 1s`)**, Elasticsearch mới tạo ra 1 **Lucene Segment** mới để dữ liệu có thể tìm kiếm được!
- 👉 **Bẫy phỏng vấn**: *"Vừa ghi document xong, 5 mili-giây sau gọi Search ngay có thấy không?"* ➔ **KHÔNG!** (Trừ khi truyền `?refresh=wait_for` trong test, còn trên Production không được ép refresh liên tục vì cực tốn I/O).

---

## 🎯 4. Mapping & Query DSL Thực Chiến (Những Thứ Hay Sai Nhất!)

### 4.1. Phân biệt sống còn: Kiểu `text` vs Kiểu `keyword`
- **`text`**: Sẽ bị **Analyzer cắt nhỏ thành từng từ** để tìm kiếm toàn văn (Full-Text Search).
  - *Dùng cho*: `product_name`, `description`, `article_content`.
  - *KHÔNG dùng để*: `SORT` hay `GROUP BY` (Aggregations)!
- **`keyword`**: **KHÔNG bị cắt từ**, lưu nguyên chuỗi chính xác 100%.
  - *Dùng cho*: `status` (`"COMPLETED"`), `brand` (`"Apple"`), `sku`, `email`, `tags` — dùng để lọc chính xác (`term`), sắp xếp và thống kê (`aggs`).

### 4.2. Query Context vs Filter Context (Bí Kíp Tối Ưu Tốc Độ X10!)
Trong một câu truy vấn kết hợp (`bool` query), **luôn đặt điều kiện tìm chữ vào `must` (Query Context) và điều kiện lọc cứng vào `filter` (Filter Context)**:

```json
GET /products/_search
{
  "query": {
    "bool": {
      "must": [
        { "match": { "name": { "query": "ifone 17 pro", "fuzziness": "AUTO" } } }
      ],
      "filter": [
        { "term": { "brand.keyword": "Apple" } },
        { "range": { "price": { "gte": 20000000, "lte": 40000000 } } }
      ]
    }
  },
  "aggs": {
    "count_by_brand": { "terms": { "field": "brand.keyword" } }
  }
}
```
- **`must` (Query Context)**: Hỏi *"Khớp tốt đến mức nào?"* ➔ Phải tính điểm `_score` (BM25), **không được cache**.
- **`filter` (Filter Context)**: Hỏi *"Có khớp Đúng/Sai không?"* (`brand = Apple`, `giá từ 20–40tr`) ➔ **Không tính `_score`**, kết quả bitset được **Elasticsearch tự động Cache vào RAM** ➔ Chạy cực kỳ nhanh!

---

## 🏭 5. Kiến Trúc Production: Không Dùng Làm DB Gốc & Đồng Bộ Qua Kafka/CDC

> **Nguyên tắc bất di bất dịch:** **KHÔNG BAO GIỜ coi Elasticsearch là Primary Database (Source of Truth)!**  
> Elasticsearch không có ACID Transaction mạnh như PostgreSQL, dễ xảy ra vấn đề nhất quán khi mạng đứt hoặc Reindex. Mọi dữ liệu gốc phải nằm trong **PostgreSQL**, còn Elasticsearch chỉ đóng vai trò **bản sao chuyên để Tìm kiếm (Read Model / CQRS)**.

```
[ ⚙️ Product Service ] ──(1. ACID Write)──▶ [ 🗄️ PostgreSQL (Source of Truth) ]
                                                       │
                                      (2. Đọc WAL Log bằng Debezium CDC
                                          hoặc Outbox Pattern -> Kafka)
                                                       ▼
                                            [ 🌊 Apache Kafka ]
                                                       │
                                      (3. Search Sync Worker consume & Bulk Index)
                                                       ▼
[ 🌐 Khách tìm "ifone" ] ──(4. Search <10ms)──▶ [ 🔍 Elasticsearch ]
```

```mermaid
graph LR
    classDef api fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef pg fill:#312e81,stroke:#6366f1,stroke-width:2px,color:#fff,font-weight:bold
    classDef kafka fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef es fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    subgraph WRITE_PATH ["LUỒNG GHI (SOURCE OF TRUTH)"]
        API["⚙️ Product Service"]:::api
        PG[("🗄️ PostgreSQL<br/>(ACID Storage)")]:::pg
        API -->|"1. INSERT / UPDATE"| PG
    end

    subgraph SYNC_PIPELINE ["ĐỒNG BỘ BẤT ĐỒNG BỘ (CHỐNG DUAL-WRITE)"]
        CDC["🚚 Debezium CDC<br/>(Đọc PostgreSQL WAL)"]:::kafka
        Kafka["🌊 Apache Kafka<br/>(Topic: products.cdc)"]:::kafka
        PG -->|"2. Capture WAL"| CDC
        CDC -->|"3. Stream Events"| Kafka
    end

    subgraph READ_SEARCH ["LUỒNG TÌM KIẾM SIÊU TỐC"]
        ES["🔍 Elasticsearch<br/>(Inverted Index + BM25)"]:::es
        Kafka -->|"4. Bulk Index"| ES
    end
```

### 📊 Ứng Dụng Số 2: Hệ Sinh Thái ELK Stack (Quản Lý Log Tập Trung)
Nối thẳng với **Nguyên tắc #11 của 12-Factor App** (App chỉ in log ra `stdout`):
- **Filebeat / Fluent Bit** đọc log `stdout` của 50 Docker Containers ➔ đẩy qua **Logstash** (hoặc Kafka) để làm sạch ➔ lưu vào **Elasticsearch** ➔ lập trình viên mở giao diện **Kibana** gõ `traceId: "abc-123"` là tìm ra ngay dòng lỗi trong 0.5 giây giữa hàng tỷ dòng log!

---

## ⚔️ 6. So Sánh Nhanh: Elasticsearch vs OpenSearch vs Apache Solr

| Tiêu chí | 🔍 Elasticsearch | 🔓 OpenSearch *(AWS)* | ☀️ Apache Solr |
| :--- | :--- | :--- | :--- |
| **Lõi tìm kiếm** | Apache Lucene (Java) | Apache Lucene (Fork từ ES 7.10) | Apache Lucene (Java) |
| **Vị thế thị trường** | 👑 Số 1 (~85%+ thị phần Backend) | Đang tăng mạnh trên AWS (100% Apache 2.0 Open Source) | Thị phần thu hẹp, chủ yếu ở hệ thống Enterprise cũ |
| **API & Hệ sinh thái** | REST JSON cực đẹp + **ELK Stack** (Kibana, Beats) | Tương thích gần như 100% API với ES + OpenSearch Dashboards | Hỗ trợ XML/JSON, quản lý cụm phụ thuộc ZooKeeper |
| **Nên học cái nào?** | **✅ Ưu tiên số 1** | Biết ES là dùng được ngay OpenSearch | Chỉ cần biết tên & khái niệm |

---

## ✅ Checklist Ghi Nhớ Phỏng Vấn Elasticsearch
- [ ] **Inverted Index** giúp tìm kiếm nhanh như thế nào so với `SQL LIKE '%...%'`?
- [ ] Phân biệt kiểu **`text`** (có chạy Analyzer, dùng cho `match`) vs **`keyword`** (không cắt từ, dùng cho `term`, `sort`, `aggs`).
- [ ] Tại sao nên đặt điều kiện lọc giá/trạng thái vào **`filter`** thay vì **`must`**? *(Không tính `_score` + được Cache Bitset!)*.
- [ ] Giải thích **Near Real-Time (`refresh_interval = 1s`)** và lý do **không dùng Elasticsearch làm Primary Database**.
- [ ] Cách đồng bộ dữ liệu an toàn từ **PostgreSQL ➔ Elasticsearch** mà không bị lỗi Dual-Write *(Outbox Pattern / Debezium CDC + Kafka)*.

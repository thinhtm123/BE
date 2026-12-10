# 🧪 Search Engines Lab: Thực Hành Elasticsearch + Kibana Dev Tools

Bài Lab này dựng sẵn **Elasticsearch 8** (chế độ 1 node nhẹ cho máy cá nhân) kèm giao diện **Kibana Dev Tools** (`http://localhost:5601`) để bạn tự tay gõ lệnh JSON thử nghiệm **Inverted Index, Text Analyzer, Tìm kiếm sai chính tả (Fuzzy Search), Filter Context và Aggregations** chỉ trong 5 phút!

---

## 🚀 Bước 1: Khởi Động Elasticsearch & Kibana Bằng Docker

Chạy lệnh sau tại thư mục gốc của repo:
```powershell
docker compose -f search-engines/labs/docker-compose.yml up -d
```
*(Chờ khoảng 20–30 giây để Elasticsearch và Kibana khởi động hoàn tất).*

Kiểm tra Elasticsearch đã sống chưa:
```powershell
curl http://localhost:9200
```
*(Thấy trả về JSON có `"tagline": "You Know, for Search"` là thành công!)*

---

## 🖥️ Bước 2: Mở Kibana Dev Tools
1. Mở trình duyệt vào: **http://localhost:5601**
2. Ở menu bên trái (góc trên cùng `☰`), kéo xuống mục **Management** ➔ bấm vào **`Dev Tools`**.
3. Bạn sẽ thấy giao diện **Console** chia 2 cột: bên trái để gõ truy vấn JSON, bấm nút **▶ (Play)** là thấy kết quả tức thì bên phải!

---

## 🔬 Bước 3: 5 Kịch Bản Test Trực Quan Trên Kibana Console

### Test 1: Soi tận mắt bộ máy `Analyzer` cắt câu thành Token
```http
POST /_analyze
{
  "analyzer": "standard",
  "text": "Điện thoại iPhone 17 Pro Max - Giá Rẻ!"
}
```
👉 Quan sát bên phải: Elasticsearch tự chuyển về chữ thường và chặt thành các token `["điện", "thoại", "iphone", "17", "pro", "max", "giá", "rẻ"]`!

### Test 2: Tạo Index `products` với Mapping chuẩn (`text` vs `keyword`)
```http
PUT /products
{
  "mappings": {
    "properties": {
      "name":  { "type": "text" },
      "brand": { "type": "keyword" },
      "price": { "type": "integer" }
    }
  }
}
```

### Test 3: Nạp 4 sản phẩm mẫu bằng `_bulk` API
```http
POST /products/_bulk
{ "index": { "_id": "1" } }
{ "name": "Dien thoai iPhone 17 Pro Max 256GB", "brand": "Apple", "price": 34000000 }
{ "index": { "_id": "2" } }
{ "name": "Op lung iPhone 17 MagSafe chinh hang", "brand": "Apple", "price": 1200000 }
{ "index": { "_id": "3" } }
{ "name": "Dien thoai Samsung Galaxy S26 Ultra", "brand": "Samsung", "price": 31000000 }
{ "index": { "_id": "4" } }
{ "name": "Tai nghe AirPods Pro 3 chinh hang", "brand": "Apple", "price": 6000000 }
```

### Test 4: Sức mạnh của **Fuzzy Search** (Gõ sai chính tả `"ifone"` vẫn tìm ra `"iPhone"`!)
```http
GET /products/_search
{
  "query": {
    "match": {
      "name": {
        "query": "ifone 17 pro",
        "fuzziness": "AUTO"
      }
    }
  }
}
```
👉 Quan sát kết quả: Dù gõ sai chính tả `"ifone"`, Elasticsearch vẫn chấm điểm `_score` cao nhất cho **Doc 1 (`iPhone 17 Pro Max`)** và xếp lên đầu tiên!

### Test 5: Kết hợp **Query + Filter Context + Aggregations** (Chuẩn màn hình lọc Shopee/Tiki)
Tìm các sản phẩm có chữ `"chinh hang"` hoặc `"iphone"`, **lọc cứng** hãng `"Apple"` với giá từ `1 triệu` đến `35 triệu`, đồng thời **đếm tổng số sản phẩm theo từng hãng** trong cùng 1 request:
```http
GET /products/_search
{
  "query": {
    "bool": {
      "must": [
        { "match": { "name": { "query": "ifone", "fuzziness": "AUTO" } } }
      ],
      "filter": [
        { "term": { "brand": "Apple" } },
        { "range": { "price": { "gte": 1000000, "lte": 35000000 } } }
      ]
    }
  },
  "aggs": {
    "products_by_brand": {
      "terms": { "field": "brand" }
    },
    "avg_price": {
      "avg": { "field": "price" }
    }
  }
}
```

---

## 🧹 Dọn Dẹp Khi Học Xong (Tiết Kiệm RAM!)
*(Elasticsearch + Kibana dùng khoảng ~1.5GB RAM, học xong bạn nhớ tắt đi cho nhẹ máy nhé)*:
```powershell
docker compose -f search-engines/labs/docker-compose.yml down
```

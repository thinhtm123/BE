# 🔍 Chuyên Đề: Search Engines (Elasticsearch & Apache Solr)

Thư mục này tổng hợp kiến thức chuyên sâu về **Search Engines (Công cụ tìm kiếm toàn văn)** trong hệ thống Backend hiện đại — tập trung trọng tâm vào **Elasticsearch** (công cụ chiếm ~85–90% thị phần Backend, đồng thời là lõi của hệ sinh thái **ELK Stack**), đi kèm so sánh ngắn gọn với **Apache Solr / OpenSearch** và phòng thực hành Docker + Kibana Dev Tools.

---

## 📚 Danh Mục Tài Liệu

1. ⚡ **[01. Elasticsearch: Inverted Index, Kiến Trúc Phân Tán, Query DSL & Đồng Bộ Production](./01_elasticsearch_fundamentals_and_arch.md)**
   - Tại sao `PostgreSQL LIKE '%iphone%'` không thể thay thế Elasticsearch?
   - Lõi sức mạnh: **Inverted Index (Chỉ mục đảo ngược)** & **Text Analysis Pipeline** (*Character Filter ➔ Tokenizer ➔ Token Filter*).
   - Kiến trúc phân tán: `Cluster ➔ Node ➔ Index ➔ Primary Shard & Replica Shard` và bản chất **Near Real-Time (Refresh 1 giây)**.
   - **Mapping & Query DSL thực chiến**: `text` vs `keyword`, **Query Context vs Filter Context**, Fuzzy Search (tìm sai chính tả), và Aggregations (bộ lọc sản phẩm E-Commerce).
   - **Kiến trúc Production sống còn**: Đồng bộ `PostgreSQL ➔ Debezium CDC / Kafka ➔ Elasticsearch` + Hệ sinh thái **ELK Stack**.
   - So sánh nhanh **Elasticsearch vs OpenSearch vs Apache Solr** & Checklist phỏng vấn Backend.

---

## 🧪 Phòng Thực Hành Thực Chiến (Docker + Kibana Dev Tools)

👉 Hướng dẫn bật cụm & các câu lệnh test thực tế tại: **[`search-engines/labs/README.md`](./labs/README.md)**
* 🐳 **[`labs/docker-compose.yml`](./labs/docker-compose.yml)** — Dựng nhanh **Elasticsearch 8 + Kibana UI (`http://localhost:5601`)** trong 1 lệnh, test trực tiếp API `_analyze`, tìm kiếm gõ sai chính tả (*Fuzzy Search*: `"ifone"`) và bộ lọc giá + hãng (`bool` query + `aggs`).

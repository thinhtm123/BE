# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Bản chất kho lưu trữ

Đây **không phải là một ứng dụng**, mà là **kho tri thức Backend bằng tiếng Việt** (knowledge base + phòng lab thực hành) bám theo lộ trình Backend Developer. Sản phẩm chính là **tài liệu Markdown**; code chỉ là phương tiện minh họa (shell script, SQL script, Java demo đơn file, Node.js demo Kafka, `docker-compose.yml`).

Hệ quả khi làm việc ở đây:
- Không có build system, không có test runner, không có lint. Đừng đi tìm `pom.xml`, `package.json` ở gốc hay CI pipeline.
- "Đúng/sai" của một thay đổi được đánh giá bằng **chất lượng nội dung + sơ đồ render được 100%**, không phải bằng test xanh.
- Toàn bộ văn bản viết bằng **tiếng Việt**, thuật ngữ kỹ thuật giữ nguyên tiếng Anh trong ngoặc. Giữ đúng giọng văn này khi viết thêm.

## Quy tắc soạn thảo (BẮT BUỘC đọc trước khi sửa/tạo file .md)

[GEMINI.md](GEMINI.md) là luật gốc về tài liệu & sơ đồ, và [.agents/skills/technical-diagrams/SKILL.md](.agents/skills/technical-diagrams/SKILL.md) là template + checklist kèm theo. **Đọc GEMINI.md trước khi chỉnh bất kỳ tài liệu nào có sơ đồ.** Tóm tắt những điều dễ vi phạm nhất:

- **Sơ đồ đôi**: nội dung về kiến trúc / luồng xác thực / vòng đời request / cấu trúc dữ liệu phải có **cả ASCII box art** (code block thuần) **và** sơ đồ **Mermaid** đi kèm, cùng chiều phân tầng.
- **Mermaid "bulletproof"**: bọc ngoặc kép mọi node label chứa `()`, `/`, số, emoji (`A["..."]`) và mọi edge label (`-->|"..."|`); trong `sequenceDiagram` tuyệt đối không dùng `;` và `#`; không bọc ngoặc kép cho `actor X as 📱 Tên`; `Note over A,B` phải đúng thứ tự trái→phải; ưu tiên `Note over` thay cho `alt/else/end`; không `direction` bên trong `subgraph`; không nối mũi tên vào ID của subgraph.
- **Flowchart phải gom nhóm bằng `subgraph`**, node dạng card nhiều dòng với `<br/>`, `classDef` có `font-weight:bold`.

Hiện có **~147 file Markdown, 83 file chứa sơ đồ Mermaid** — khi refactor hàng loạt, giữ nguyên quy ước này để không làm vỡ preview.

## Cấu trúc nội dung

Mỗi thư mục = một chuyên đề, theo cùng một khuôn mẫu:

```
<chuyên-đề>/
├── README.md          ← mục lục có mô tả gạch đầu dòng cho từng bài (bắt buộc cập nhật khi thêm bài)
├── NN_<ten_bai>.md    ← bài học, đánh số tăng dần, không bỏ số
└── labs/              ← (tùy chuyên đề) docker-compose + script + README kịch bản thực hành
```

- Khi **thêm một bài mới**: tạo `NN_*.md` theo số kế tiếp **và** thêm mục tương ứng vào `README.md` của chuyên đề (kèm emoji + các gạch đầu dòng tóm tắt nội dung, đúng phong cách các mục đang có). README chính là bản đồ điều hướng duy nhất — repo **không có README.md ở gốc**.
- `spring-boot/` là ngoại lệ về tên: mục lục nằm ở [spring-boot/SPRING_BOOT_ROADMAP.md](spring-boot/SPRING_BOOT_ROADMAP.md), các bài nằm trong `spring-boot/notes/`.
- Một số chuyên đề (`testing/`, `CICD/`) hiện chưa có `README.md`.

Nhóm chuyên đề: nền tảng (`intro/`, `java/`), framework (`spring-boot/`), dữ liệu (`PostgreSQL/`, `more-ab-db/`, `caching/`, `search-engines/`), hạ tầng & vận hành (`containers/`, `docker-practice/`, `nginx/`, `Web Servers/`, `CICD/`, `architecture/`), bảo mật & xác thực (`security/`, `api-security/`, `authen/`), giao tiếp bất đồng bộ (`message-brokers/`), kiểm thử (`testing/`).

## Lệnh chạy lab

Mọi lệnh `docker compose` bên dưới chạy **từ thư mục gốc repo** (đường dẫn compose là tương đối so với gốc).

PostgreSQL dùng chung cho các lab CSDL (`more-ab-db/labs/*.sql`) — port host **5433**, user `postgres` / `mysecretpassword`, db `shop_db`, tự seed từ `docker-practice/init.sql`:

```powershell
docker compose -f docker-practice/docker-compose.yml up -d
```

```powershell
docker exec -it dev_postgres_app psql -U postgres -d shop_db
```

Chạy một file lab SQL (các lab deadlock/lock cần **2 phiên psql song song**, đọc phần kịch bản trong `more-ab-db/labs/README.md` trước):

```powershell
docker exec -i dev_postgres_app psql -U postgres -d shop_db -f - < more-ab-db/labs/lab01_transactions_and_deadlocks.sql
```

Các lab còn lại (UI kèm sẵn, không cần cài gì lên máy):

```powershell
docker compose -f message-brokers/labs/lab01-rabbitmq/docker-compose.yml up -d
```

```powershell
docker compose -f message-brokers/labs/lab02-kafka/docker-compose.yml up -d
```

```powershell
docker compose -f search-engines/labs/docker-compose.yml up -d
```

```powershell
docker compose -f containers/labs/lab-04-fullstack-compose-production/docker-compose.yml up -d
```

Cổng Web UI: RabbitMQ `15672` (admin/admin123) · Kafka UI `8085` · Elasticsearch `9200` · Kibana Dev Tools `5601` · pgAdmin/GUI client nối `5433`.

Dọn dẹp sau mỗi lab (xóa cả volume để lab chạy lại từ trạng thái sạch):

```powershell
docker compose -f <đường/dẫn/docker-compose.yml> down -v
```

Demo Kafka event-driven bằng Node.js (`message-brokers/labs/lab02-kafka/demo-app`, cần broker chạy trước; mỗi script mở một terminal riêng): `npm run order-api`, `npm run email-worker`, `npm run loyalty-worker`, `npm run test-orders`.

Java demo là **file đơn lẻ, chạy trực tiếp không cần compile** (cần JDK 21+ cho `VirtualThreadsDemo`):

```powershell
java java/VirtualThreadsDemo.java
```

Script lab container là **bash + Docker trên Linux kernel** (`containers/labs/lab-0*/`): trên Windows chạy trong WSL/Git Bash với Docker Desktop, `chmod +x *.sh` rồi `./01_inspect_namespaces.sh`. Lab 01 đọc trực tiếp `/sys/fs/cgroup/` nên kết quả chỉ đúng khi Docker chạy trên nhân Linux.

## Lưu ý thực tế của repo

- **Không có `.gitignore`**, nên `message-brokers/labs/lab02-kafka/demo-app/node_modules/` đang bị commit (392 file). Đừng "dọn dẹp" thư mục này nếu chưa được yêu cầu; nếu thêm dependency mới, cân nhắc đề xuất tạo `.gitignore` trước.
- Nhiều README trong `containers/labs/` còn chứa **đường dẫn tuyệt đối macOS cũ** (`file:///Users/thinhnguyen/DEVELOP/BE/...`) trong khi repo hiện nằm trên Windows. Khi sửa các file đó, đổi sang **đường dẫn tương đối**.
- Lệnh trong tài liệu pha trộn `powershell` và `bash` tùy bài; môi trường hiện tại là Windows, nên ưu tiên `powershell` cho lệnh Docker/CLI và `bash` cho script `.sh`.

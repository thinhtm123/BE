# 🌐 Bài 4: Docker Networking Chuyên Sâu, Volumes, Docker Compose & Vận Hành Production

> Chạy được 1 Container đơn lẻ mới chỉ là nửa chặng đường. Trong dự án Backend thực tế, bạn phải kết nối nhiều Container với nhau (**API Server + PostgreSQL + Redis + Nginx**), giải quyết bài toán gọi ngược ra máy Host (`host.docker.internal`), bảo toàn dữ liệu ổ cứng qua các lần nâng cấp, và cấu hình **Restart Policy + Log Rotation** để server chạy hàng năm không bị tràn đĩa.

---

## 🔌 1. Giải Phẫu Docker Networking: Các Câu Hỏi Kinh Điển Khi Đi Làm

### 1.1. Sự thật về `EXPOSE` vs `-p (Publish Port)`
- **`EXPOSE 8080` trong Dockerfile:** **KHÔNG HỀ mở cổng mạng nào ra máy chủ cả!** Nó chỉ là một dòng ghi chú (metadata) báo cho người đọc biết ứng dụng bên trong lắng nghe ở cổng `8080`.
- **`-p 8080:3000` (`--publish <host_port>:<container_port>`):** Mới thực sự tạo quy tắc `iptables / NAT` trên máy chủ để chuyển tiếp gói tin từ cổng `8080` của máy chủ vào cổng `3000` bên trong NET Namespace của Container!
  - ⚠️ **Mẹo bảo mật Production:** Nếu bạn viết `-p 5432:5432` cho PostgreSQL trên VPS Cloud, Docker sẽ tự động xuyên thủng tường lửa `ufw` và mở toang cổng Database 5432 ra toàn bộ Internet (`0.0.0.0:5432`)!
  - 👉 **Cách sửa:** Chỉ mở cho `localhost` của máy chủ bằng cú pháp: **`-p 127.0.0.1:5432:5432`**, hoặc **không publish port của DB ra ngoài** mà chỉ cho Backend gọi qua mạng Bridge nội bộ!

---

### 1.2. Tại sao phải tự tạo `User-Defined Bridge Network` thay vì dùng `bridge` mặc định?

Khi bạn cài Docker, nó tạo sẵn một mạng mặc định tên là `bridge` (`docker0`). Nhưng mạng mặc định này có một nhược điểm chí mạng: **Không có DNS phân giải tên Container!** (Container A chỉ có thể gọi Container B qua địa chỉ IP cứng như `172.17.0.3`, mà IP này lại đổi mỗi khi restart!).

Ngược lại, khi bạn tạo một **User-Defined Bridge Network** (`docker network create backend-net` hoặc qua `docker-compose.yml`), Docker bật sẵn một **Embedded DNS Server (`127.0.0.11`)**:
- Container `api` chỉ cần gọi thẳng hostname **`postgres:5432`** hoặc **`redis:6379`**!

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│           SỰ KHÁC BIỆT: DEFAULT BRIDGE VS USER-DEFINED BRIDGE NETWORK            │
├────────────────────────────────────────┬─────────────────────────────────────────┤
│  1. DEFAULT BRIDGE (`docker0`)         │  2. USER-DEFINED BRIDGE (`backend-net`) │
│  • ❌ KHÔNG tự phân giải tên Container │  • ✅ Có Embedded DNS (`127.0.0.11`)    │
│    (Gõ `ping redis` -> Unknown host!)  │    (Gọi thẳng `redis:6379` cực mượt!)   │
│  • Mọi container không khai báo mạng   │  • Cô lập hoàn toàn từng dự án          │
│    đều bị nhốt chung vào đây.          │    (Dự án A không nhìn thấy DB dự án B) │
└────────────────────────────────────────┴─────────────────────────────────────────┘
```

---

### 1.3. Làm sao từ BÊN TRONG Container gọi ra một DB đang chạy trên máy Mac/Host của bạn?

**Tình huống thực tế:** Bạn đang chạy PostgreSQL trực tiếp trên máy Mac ở cổng `5432` (hoặc container `postgres-learn` đã map ra cổng `5433` của máy Mac). Giờ bạn chạy 1 Container Backend mới và cấu hình `DB_HOST=localhost:5433` ➔ **Lập tức báo lỗi `Connection Refused`!**
- **Tại sao?** Vì bên trong Container, chữ `localhost` (`127.0.0.1`) chính là **bản thân cái Container đó** (do nó có NET Namespace riêng), chứ không phải máy Mac của bạn!
- **Giải pháp chuẩn:** Thay chữ `localhost` bằng tên miền đặc biệt **`host.docker.internal`** (ví dụ: `postgres://user:pass@host.docker.internal:5433/mydb`).
  - *(Trên Linux Server nếu dùng bản Docker cũ, chỉ cần thêm cờ `--add-host=host.docker.internal:host-gateway` là dùng được giống hệt trên Mac/Windows!).*

```mermaid
graph TD
    classDef cont fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold;
    classDef host fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;
    classDef err fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph CONTAINER_NS ["📦 BÊN TRONG NET NAMESPACE CỦA CONTAINER"]
        API["⚙️ Backend App Container"]:::cont
        Loopback["❌ localhost:5433 (127.0.0.1)<br/>Trỏ vào chính Container -> Connection Refused!"]:::err
        API -->|"Nếu cấu hình localhost"| Loopback
    end

    subgraph HOST_MACHINE ["🖥️ MÁY CHỦ HOST (macOS / Linux)"]
        HostDB["🐘 PostgreSQL trên Máy Host (Port 5433)<br/>✅ Kết nối thành công!"]:::host
    end

    API -->|"Dùng host.docker.internal:5433"| HostDB
```

---

## 💾 2. Docker Storage: Named Volumes vs Bind Mounts & Bẫy Quyền `UID/GID`

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                       3 CƠ CHẾ LƯU TRỮ DỮ LIỆU CỦA DOCKER                        │
├────────────────────────┬───────────────────────────┬─────────────────────────────┤
│  1. NAMED VOLUME       │  2. BIND MOUNT            │  3. TMPFS MOUNT             │
│  `pg_data:/var/lib/..` │  `./src:/app/src`         │  `--tmpfs /app/cache`       │
├────────────────────────┼───────────────────────────┼─────────────────────────────┤
│ • Do Docker quản lý    │ • Trỏ thẳng vào 1 thư mục │ • Lưu 100% trên RAM         │
│   trong `/var/lib/...` │   bất kỳ trên máy Host.   │   (Không bao giờ chạm đĩa). │
│ • Tốc độ I/O cao nhất, │ • Dùng khi code ở máy Dev │ • Dùng lưu Secret tạm,      │
│   tự đồng bộ quyền.    │   cần Hot-Reload hoặc đưa │   file giải mã ngắn hạn.    │
│ • ✅ Chuẩn cho DB Prod!│   file `nginx.conf` vào.  │                             │
└────────────────────────┴───────────────────────────┴─────────────────────────────┘
```

### ⚠️ Bẫy quyền truy cập (`Permission Denied` do lệch `UID/GID`) với Bind Mount
- Khi bạn dùng **Bind Mount** (`-v ./uploads:/app/uploads`) trên Linux Server:
  - Thư mục `./uploads` ngoài máy Host thuộc sở hữu của user `ubuntu` (`UID = 1000`).
  - Nhưng bên trong Container, ứng dụng của bạn chạy dưới user `appuser` (`UID = 101`).
  - Khi Container cố ghi file vào `/app/uploads`, nhân Linux thấy `UID 101 != UID 1000` ➔ Chặn đứng với lỗi **`EACCES: permission denied`**!
- **Cách khắc phục:**
  1. Dùng **Named Volume** thay cho Bind Mount trên Production (Docker tự gán quyền thư mục trong Named Volume khớp với user của Image).
  2. Hoặc khi tạo user trong `Dockerfile`, gán `UID = 1000` (hoặc truyền `--user $(id -u):$(id -g)` khi chạy).

---

## 🛡️ 3. Cấu Hình Docker Compose Chuẩn Production (Những Thứ Tutorial Cơ Bản Không Nói)

Một file `docker-compose.yml` chạy ở local dev thì rất ngắn, nhưng để đưa lên server chạy bền bỉ 24/7, bắt buộc phải có **5 lá chắn vận hành** sau:

1. **`restart: unless-stopped` (Restart Policy):** Tự động bật lại container nếu app bị crash hoặc khi máy chủ VPS vừa khởi động lại sau bảo trì điện.
2. **`healthcheck` + `depends_on: condition: service_healthy`:**
   - Nếu chỉ viết `depends_on: - postgres`, Docker chỉ chờ **container Postgres vừa được tạo ra (0.1s)** là đã vội bật Backend API ngay — trong khi Postgres bên trong cần 3 giây để khởi tạo xong engine nhận kết nối ➔ Backend API bị crash vì lỗi `Connection Refused` lúc khởi động!
   - Phải kết hợp `healthcheck` (`pg_isready`) với `condition: service_healthy` để chờ DB thực sự sẵn sàng nhận query!
3. **Giới hạn `logging` (Log Rotation — Cực kỳ quan trọng!):**
   - Mặc định, Docker lưu toàn bộ `stdout/stderr` của container vào file JSON trên ổ cứng **vô thời hạn**. Sau vài tháng, file log phình lên **50GB - 100GB** làm đầy 100% ổ cứng và giết chết Database!
   - Bắt buộc phải giới hạn `max-size: "10m"` và `max-file: "3"`.
4. **Giới hạn tài nguyên (`deploy.resources.limits` / `mem_limit`):** Kích hoạt `cgroups` cho từng service để chống 1 service rò rỉ RAM làm sập cả server.
5. **`init: true`:** Bật `tini` làm `PID 1` để hỗ trợ Graceful Shutdown và dọn Zombie Process.

```yaml
services:
  backend-api:
    build: .
    init: true                        # 1. Dọn Zombie & chuyển tiếp chuẩn SIGTERM
    restart: unless-stopped           # 2. Tự động sống lại nếu crash hoặc reboot server
    ports:
      - "8080:8080"
    environment:
      DATABASE_URL: "postgres://app:secret@postgres:5432/prod_db"
      REDIS_URL: "redis://redis:6379"
    depends_on:
      postgres:
        condition: service_healthy    # 3. Chờ Postgres thực sự sẵn sàng nhận SQL!
      redis:
        condition: service_healthy
    deploy:
      resources:
        limits:
          cpus: "1.0"                 # 4. Khóa trần cgroups: Tối đa 1 CPU & 512MB RAM
          memory: 512M
    logging:                          # 5. Chống phình log làm đầy ổ cứng server!
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
    networks:
      - backend-net

  postgres:
    image: postgres:16-alpine
    restart: unless-stopped
    environment:
      POSTGRES_USER: app
      POSTGRES_PASSWORD: secret
      POSTGRES_DB: prod_db
    volumes:
      - pg_data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U app -d prod_db"]
      interval: 3s
      timeout: 3s
      retries: 5
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
    networks:
      - backend-net

  redis:
    image: redis:7-alpine
    restart: unless-stopped
    command: ["redis-server", "--appendonly", "yes"]
    volumes:
      - redis_data:/data
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 3s
      timeout: 3s
      retries: 5
    networks:
      - backend-net

volumes:
  pg_data:
  redis_data:

networks:
  backend-net:
    driver: bridge
```

```mermaid
sequenceDiagram
    autonumber
    actor Dev as 👨‍💻 docker compose up -d
    participant Compose as ⚙️ Docker Compose Engine
    participant PG as 🐘 Postgres Container
    participant Redis as ⚡ Redis Container
    participant API as 📦 Backend API Container

    Dev->>Compose: Khởi chạy toàn bộ Stack
    Compose->>PG: Khởi tạo Postgres và gắn Named Volume pg_data
    Compose->>Redis: Khởi tạo Redis và gắn Named Volume redis_data
    
    Note over Compose,Redis: Chạy Healthcheck định kỳ mỗi 3 giây
    PG-->>Compose: pg_isready trả về OK (Status: Healthy)
    Redis-->>Compose: redis-cli ping trả về PONG (Status: Healthy)
    
    Compose->>API: Khi cả DB và Cache đã Healthy -> Bắt đầu bật Backend API
    API->>PG: Kết nối qua DNS nội bộ postgres:5432 thành công ngay lần đầu!
    API->>Redis: Kết nối qua DNS nội bộ redis:6379 thành công!
```

---

## 🧪 4. Thực Hành Lab 04 (Trong Thư Mục `labs/`)

Mời bạn mở thư mục **[labs/lab-04-fullstack-compose-production](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-04-fullstack-compose-production/README.md)** để thực hành:
1. Kiểm chứng **Embedded DNS** trên User-Defined Bridge Network và kết nối ngược ra máy Mac qua **`host.docker.internal:5433`** (gọi thẳng vào container `postgres-learn` có sẵn của bạn!).
2. Kiểm chứng **Named Volume Persistence**: Ghi dữ liệu vào container, xóa hẳn container bằng `docker rm -f`, tạo container mới gắn lại Volume cũ và thấy dữ liệu vẫn còn nguyên vẹn 100%.
3. Khởi chạy bộ **`docker-compose.yml` chuẩn Production** có đủ `healthcheck`, `service_healthy`, `init: true`, `cgroups limits` và `log rotation`.

---

## 📚 Lộ Trình Học Tập
- **Bài 1:** [Giải Phẫu Bản Chất Container, Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)
- **Bài 2:** [Kiến Trúc Docker Engine, Vòng Đời, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)
- **Bài 3:** [Giải Phẫu Dockerfile Chuyên Sâu, Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)
- **Bài 4 (Hiện tại):** [Docker Networking, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)
- **Bài 5 (Sau khi hoàn tất Docker):** [Kiến Trúc Kubernetes (K8s) Cho Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/05_kubernetes_architecture.md)

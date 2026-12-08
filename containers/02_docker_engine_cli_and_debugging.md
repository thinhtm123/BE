# ⚙️ Bài 2: Kiến Trúc Docker Engine, Vòng Đời Container, CLI Sinh Tồn & Graceful Shutdown (`SIGTERM`)

> Rất nhiều lập trình viên dùng lệnh `docker run` và `docker stop` hàng ngày nhưng không hiểu chuyện gì thực sự xảy ra bên dưới, dẫn tới hai lỗi kinh điển khi đi làm:
> 1. **Gõ `docker stop` mà Container cứ treo cứng đúng 10 giây mới chịu tắt** (làm đứt ngang các giao dịch đang xử lý).
> 2. **Container vừa khởi động đã tắt ngay (`Exited (1)`)** và không thể dùng `docker exec` chui vào xem lỗi được.

Bài học này sẽ giải phẫu toàn bộ kiến trúc **Docker Engine (`dockerd` ➔ `containerd` ➔ `runc`)**, vòng đời trạng thái của một Container, cơ chế tín hiệu **`SIGTERM` vs `SIGKILL`** và bộ lệnh **Docker CLI Sinh Tồn & Cứu Hộ**.

---

## 🏛️ 1. Giải Phẫu Kiến Trúc Docker Engine: Tại Sao Lại Tách Làm 4 Tầng?

Nhiều người tưởng Docker là một chương trình nguyên khối (Monolith). Thực tế, từ Docker 1.11 trở đi, Docker đã tách thành các thành phần nhỏ theo chuẩn **OCI (Open Container Initiative)** để Kubernetes có thể dùng chung:

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                     KIẾN TRÚC 4 TẦNG CỦA DOCKER ENGINE                           │
├──────────────────────────────────────────────────────────────────────────────────┤
│                                                                                  │
│  [ 1. Docker CLI (`docker`) ]                                                    │
│         │  Gửi lệnh qua REST API (Unix Socket: `/var/run/docker.sock`)           │
│         ▼                                                                        │
│  [ 2. Docker Daemon (`dockerd`) ]                                                │
│         │  Quản lý Images, Networks, Volumes, Build Image                        │
│         │  (Khi cần chạy Container, nó KHÔNG tự tạo mà nhờ `containerd`!)        │
│         ▼  (Giao tiếp qua gRPC)                                                  │
│  [ 3. `containerd` (High-level Container Runtime) ]                              │
│         │  Quản lý vòng đời Container (Start, Stop, Pause, Pull Image)           │
│         ▼                                                                        │
│  [ 4. `containerd-shim` ──► `runc` (Low-level OCI Runtime) ]                     │
│         │  • `runc` gọi thẳng vào Nhân Linux tạo Namespaces + cgroups,           │
│         │    khởi chạy tiến trình Container xong là `runc` TỰ THOÁT NGAY!        │
│         └──► [ 📦 Container Process (Do `containerd-shim` làm cha giám sát) ]    │
└──────────────────────────────────────────────────────────────────────────────────┘
```

```mermaid
sequenceDiagram
    autonumber
    actor Dev as 👨‍💻 Developer (Docker CLI)
    participant Daemon as ⚙️ dockerd (Daemon)
    participant Ctd as 🔧 containerd
    participant Shim as 🛡️ containerd-shim
    participant Runc as ⚡ runc (OCI Runtime)
    participant Kernel as 🐧 Linux Kernel

    Dev->>Daemon: Gửi lệnh POST /containers/create và /start (qua docker.sock)
    Daemon->>Ctd: Gọi gRPC yêu cầu khởi chạy Container
    Ctd->>Shim: Tạo tiến trình giám sát nhẹ containerd-shim
    Shim->>Runc: Gọi runc kèm file cấu hình config.json
    Runc->>Kernel: Gọi System Call clone() tạo Namespaces và cgroups
    Kernel-->>Shim: Tiến trình Container (PID 1) bắt đầu chạy
    Note over Runc: runc hoàn thành nhiệm vụ và tự thoát ngay để giải phóng RAM!
    Note over Shim,Kernel: containerd-shim ở lại giữ stdin/stdout và báo cáo Exit Code
```

### 💡 Câu hỏi phỏng vấn Senior: *"Tại sao phải có `containerd-shim` đứng giữa mà không để `dockerd` làm cha của Container luôn?"*
- Nếu `dockerd` trực tiếp làm tiến trình cha (Parent Process) của tất cả các Container: Mỗi khi bạn **nâng cấp hoặc khởi động lại dịch vụ `dockerd`**, toàn bộ các Container đang chạy trên server sẽ bị **chết chùm theo tiến trình cha**!
- Nhờ tách `containerd-shim` ra làm cha trực tiếp của từng Container, bạn có thể **restart `dockerd` thoải mái mà các Container Database/Backend vẫn chạy bình thường không hề bị gián đoạn (Live Restore)**!

---

### 📜 1.2. Docker & OCI (Open Container Initiative) Là Gì?

Khi Docker mới ra đời (2013), gần như cả thế giới Container bị phụ thuộc vào một công ty duy nhất (Docker Inc.). Để tránh tình trạng độc quyền (**Vendor Lock-in**), năm 2015 Docker cùng Google, Red Hat, Microsoft... dưới sự bảo trợ của **Linux Foundation** đã thành lập **OCI (Open Container Initiative)** — một bộ tiêu chuẩn mở chung cho toàn bộ hệ sinh thái Container.

> **Hiểu ngắn gọn:** OCI giống như **chuẩn cổng USB-C** hay **chuẩn kích thước thùng Container tàu biển**. Không quan trọng thùng hàng được đóng bởi hãng nào (Docker, Podman, Buildah), bất kỳ tàu nào tuân theo chuẩn OCI (containerd, CRI-O, Kubernetes) đều bốc xếp và chạy được 100%!

```
┌──────────────────────────────────────────────────────────────────────────────────┐
│                 3 BỘ TIÊU CHUẨN CỐT LÕI CỦA OCI (OPEN STANDARD)                  │
├──────────────────────────┬───────────────────────────┬───────────────────────────┤
│ 1. IMAGE SPEC            │ 2. RUNTIME SPEC           │ 3. DISTRIBUTION SPEC      │
│ (Chuẩn Đóng Gói)         │ (Chuẩn Thực Thi)          │ (Chuẩn Phân Phối)         │
├──────────────────────────┼───────────────────────────┼───────────────────────────┤
│ Quy định cấu trúc file   │ Quy định cách giải nén    │ Quy định HTTP API chuẩn   │
│ của một Image:           │ Image thành Bundle        │ để push / pull Image      │
│ • Các lớp File (Layers)  │ (rootfs + config.json)    │ giữa Client và Registry:  │
│ • Manifest & Config JSON │ rồi chạy bằng:            │ • Docker Hub, AWS ECR     │
│ ➔ Build bằng Docker,     │   runc, crun, gVisor,     │ • GitHub GHCR, Harbor     │
│   chạy trên Podman/K8s!  │   Kata Containers...      │                           │
└──────────────────────────┴───────────────────────────┴───────────────────────────┘
```

```mermaid
graph TD
    classDef tool fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold
    classDef oci fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fef3c7,font-weight:bold
    classDef runtime fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold

    subgraph BUILD_TOOLS ["CÔNG CỤ BUILD (TẠO IMAGE)"]
        DockerBuild["🐳 Docker Build<br/>(Dockerfile)"]:::tool
        PodmanBuild["🦭 Podman / Buildah<br/>(Daemonless)"]:::tool
    end

    subgraph OCI_STANDARDS ["TIÊU CHUẨN MỞ OCI (LINUX FOUNDATION)"]
        ImgSpec["📦 OCI Image Spec<br/>(Layers + Manifest + Config)"]:::oci
        DistSpec["☁️ OCI Distribution Spec<br/>(Docker Hub / AWS ECR / GHCR)"]:::oci
        RunSpec["⚙️ OCI Runtime Spec<br/>(rootfs + config.json)"]:::oci
    end

    subgraph RUNTIMES ["MÔI TRƯỜNG CHẠY (BẤT KỲ HÃNG NÀO)"]
        Runc["⚡ runc / crun<br/>(Docker & Kubernetes containerd)"]:::runtime
        Kata["🛡️ gVisor / Kata Containers<br/>(Chạy cô lập bảo mật cao)"]:::runtime
    end

    DockerBuild -->|"Đóng gói chuẩn"| ImgSpec
    PodmanBuild -->|"Đóng gói chuẩn"| ImgSpec
    ImgSpec -->|"Push / Pull"| DistSpec
    DistSpec -->|"Giải nén Bundle"| RunSpec
    RunSpec -->|"Thực thi"| Runc
    RunSpec -->|"Thực thi"| Kata
```

#### 🎯 Câu hỏi thực tế: *"Tại sao Kubernetes khai tử Docker (`dockershim`) nhưng Image ta build bằng Docker vẫn chạy ầm ầm trên K8s?"*
- Kubernetes chỉ bỏ tầng trung gian thừa thãi (`dockerd`) để gọi thẳng xuống **`containerd`** hoặc **`CRI-O`** cho nhẹ và nhanh hơn.
- Vì **Docker Image tuân thủ 100% chuẩn OCI Image Spec**, nên bạn vẫn thoải mái viết `Dockerfile`, dùng `docker build` trên máy cá nhân, đẩy lên Registry và deploy lên Kubernetes mà **không cần sửa bất kỳ dòng nào**!

---

## 🔄 2. Vòng Đời Trạng Thái Của Container (Container Lifecycle) & Các Mã Thoát (Exit Codes)

Một Container từ lúc sinh ra đến lúc bị xóa sẽ đi qua các trạng thái sau:

```
                       docker create
         ┌────────────────────────────────────────┐
         ▼                                        │
   [ 🆕 Created ] ──── docker start ────► [ 🟢 Running ] ◄─── docker unpause ─── [ ⏸️ Paused ]
         │                                   │      │                                ▲
         │         ┌────── docker run ───────┘      └──────── docker pause ──────────┘
         │         │
         │         │ • Tiến trình PID 1 tự kết thúc (Exit 0)
         │         │ • Tiến trình gặp lỗi Crash (Exit 1..255)
         │         │ • Bị lệnh `docker stop` (SIGTERM -> SIGKILL)
         │         │ • Bị OOM Killer bắn hạ (Exit 137)
         │         ▼
         │   [ 🔴 Exited / Stopped ] ──── docker start / restart ────► (Quay lại Running)
         │         │
         └─────────┴────────── docker rm ─────────► [ 🗑️ Deleted (Xóa Writable Layer) ]
```

```mermaid
stateDiagram-v2
    [*] --> Created: docker create
    [*] --> Running: docker run
    Created --> Running: docker start
    Running --> Paused: docker pause (Đóng băng bằng cgroup freezer)
    Paused --> Running: docker unpause
    Running --> Exited: docker stop / docker kill / PID 1 kết thúc
    Exited --> Running: docker start / docker restart
    Exited --> [*]: docker rm (Xóa hẳn Container)
    Created --> [*]: docker rm
```

### 📋 Bảng Giải Mã Các Exit Code Kinh Điển Khi Đi Làm

| Mã Exit Code | Ý Nghĩa Kỹ Thuật | Nguyên Nhân Thường Gặp Trong Thực Tế |
| :--- | :--- | :--- |
| **`Exit (0)`** | Thoát bình thường (Thành công) | Tiến trình `PID 1` đã chạy xong việc của nó, hoặc bạn chạy nhầm tiến trình ở chế độ Background (`nginx` thiếu `-g 'daemon off;'`). |
| **`Exit (1)`** | Lỗi ứng dụng (Application Error) | Code bị Exception chưa bắt, thiếu biến môi trường (`DATABASE_URL`), không kết nối được DB lúc khởi động, lỗi cú pháp config. |
| **`Exit (125)`** | Lỗi của chính lệnh `docker run` | Cú pháp cờ Docker sai, hoặc không đủ quyền chạy Docker. |
| **`Exit (126)`** | Không thể thực thi file (`Permission Denied`) | File script `entrypoint.sh` quên cấp quyền thực thi (`chmod +x`). |
| **`Exit (127)`** | Không tìm thấy lệnh (`Command Not Found`) | Gõ sai đường dẫn file binary trong `ENTRYPOINT` hoặc thiếu thư viện `libc`/`musl` trên Alpine. |
| **`Exit (137)`** | `128 + 9 (SIGKILL)` — **Bị giết cưỡng bức** | 1) Bị **Linux OOM Killer** bắn hạ do vượt giới hạn RAM (`--memory`).<br>2) Bị lệnh `docker kill`, hoặc `docker stop` quá 10 giây không chịu tắt! |
| **`Exit (143)`** | `128 + 15 (SIGTERM)` — **Tắt êm đẹp** | Container nhận được tín hiệu `SIGTERM` từ `docker stop` và đã thực hiện **Graceful Shutdown** thành công! |

---

## 🛑 3. Cơ Chế `docker stop`: Bẫy 10 Giây & Graceful Shutdown (`SIGTERM` vs `SIGKILL`)

Đây là kiến thức phân biệt rõ nhất một Backend Developer mới học với một Senior Engineer.

### 3.1. Chuyện gì xảy ra khi bạn gõ `docker stop my-api`?
Docker **KHÔNG** giết chết Container ngay lập tức. Nó thực hiện quy trình nhân đạo gồm 3 bước:
1. **Bước 1:** Docker gửi tín hiệu **`SIGTERM (Signal 15)`** tới tiến trình **`PID 1`** bên trong Container. Ý nghĩa: *"Này App, chuẩn bị tắt máy nhé! Hãy ngừng nhận request mới, xử lý nốt các giao dịch DB đang dở rồi tự thoát đi."*
2. **Bước 2 (Thời gian ân huệ — Grace Period):** Docker bấm đồng hồ chờ mặc định **10 giây** (có thể chỉnh bằng `docker stop -t 30`).
3. **Bước 3:** Nếu sau 10 giây mà `PID 1` vẫn chưa chịu tắt, Docker rút súng bắn tín hiệu **`SIGKILL (Signal 9)`** thẳng vào Kernel ➔ Cưỡng bức giết chết tiến trình ngay lập tức (`Exit Code 137`)!

```
================================================================================
              SO SÁNH: GRACEFUL SHUTDOWN VS BẪY ĐƠ 10 GIÂY (SIGKILL)
================================================================================

 [ TRƯỜNG HỢP 1: APP BẮT ĐƯỢC SIGTERM (Tắt êm đẹp trong 0.2 giây) ]
   docker stop ──(Gửi SIGTERM)──► [ PID 1: Backend App ]
                                    ├─ Ngừng nhận HTTP request mới
                                    ├─ Đóng kết nối PostgreSQL / Redis an toàn
                                    └─ Tự thoát ──► Exit Code 143 (Mất 0.2s!)

 [ TRƯỜNG HỢP 2: PID 1 LÀ `/bin/sh` HOẶC KHÔNG BẮT SIGTERM (Đơ đúng 10 giây!) ]
   docker stop ──(Gửi SIGTERM)──► [ PID 1: /bin/sh -c "node server.js" ]
                                    │  (/bin/sh LỜ ĐI tín hiệu SIGTERM, không
                                    │   chuyển tiếp cho con là `node server.js`!)
                                    ⏳ Chờ 1s... 2s... 5s... 10s (Timeout!)
   dockerd ──────(Bắn SIGKILL)──► 💀 Giết cưỡng bức! ──► Exit Code 137!
```

```mermaid
sequenceDiagram
    autonumber
    actor Admin as 👨‍💻 Dev / K8s Rolling Update
    participant Docker as ⚙️ Docker Daemon
    participant Sh as 🐚 PID 1 (/bin/sh - Sai cách!)
    participant App as 📦 Child Process (Backend App)

    Admin->>Docker: Gõ lệnh docker stop my-container
    Docker->>Sh: Gửi tín hiệu SIGTERM (Signal 15) tới PID 1
    Note over Sh,App: /bin/sh KHÔNG chuyển tiếp SIGTERM xuống cho Backend App!
    Note over Docker,App: Docker kiên nhẫn chờ hết 10 giây Grace Period...
    Docker->>Sh: Hết 10s! Bắn SIGKILL (Signal 9) tiêu diệt toàn bộ Namespace
    Docker->>App: Bị cắt điện đột ngột giữa chừng (Exit Code 137 - Đứt giao dịch!)
```

### 3.2. Tiến trình Zombie (Zombie Processes) & Cờ `--init`
Ngoài việc chuyển tiếp tín hiệu, **`PID 1`** trong Linux còn có một trọng trách thiêng liêng: **Thu dọn xác (Reaping) các tiến trình con mồ côi đã kết thúc**.
- Nếu code Backend của bạn (Node.js, Python, Java) có sinh ra các tiến trình con (ví dụ: gọi `ffmpeg`, `wkhtmltopdf`, chạy shell script phụ) rồi tiến trình con kết thúc nhưng code của bạn không gọi hàm `wait()` của hệ điều hành, các tiến trình con đó sẽ biến thành **Zombie Process (`<defunct>`)**.
- Nếu tích tụ hàng chục nghìn Zombie Process, bảng PID sẽ đầy và container không thể tạo thêm thread/process mới!
- 👉 **Giải pháp chuẩn Production:** Thêm cờ **`--init`** khi chạy `docker run --init` (hoặc `init: true` trong `docker-compose.yml`). Docker sẽ tự động gắn **`tini`** (một hệ thống `init` siêu nhỏ chỉ vài KB) làm `PID 1` để vừa **chuyển tiếp chuẩn xác `SIGTERM` xuống App**, vừa **tự động dọn sạch 100% Zombie Process**!

---

## 🛠️ 4. Bộ Lệnh Docker CLI Sinh Tồn & Kỹ Thuật Cứu Hộ Container Chết

### 4.1. Bảng Lệnh Quản Lý Vòng Đời & Tra Cứu Hàng Ngày

```bash
# 1. Chạy container ở chế độ nền (-d), đặt tên (--name), mở port (-p), tự dọn zombie (--init)
docker run -d --name my-api --init -p 8080:8080 my-image:v1

# 2. Xem danh sách container đang chạy (thêm -a để xem cả những container đã chết/Exited!)
docker ps
docker ps -a

# 3. Xem log theo thời gian thực (-f), chỉ lấy 100 dòng cuối (--tail 100), kèm dấu thời gian (-t)
docker logs -f --tail 100 -t my-api

# 4. Chui vào bên trong một container ĐANG CHẠY để gõ lệnh kiểm tra
docker exec -it my-api sh     # Dùng sh cho Alpine, hoặc bash cho Ubuntu/Debian

# 5. Copy file qua lại giữa máy Host và Container (ngay cả khi container đã dừng!)
docker cp my-api:/app/logs/error.log ./error.log
docker cp ./hotfix-config.json my-api:/app/config.json

# 6. Xem những file nào bên trong container đã bị thay đổi so với Image gốc (A: Thêm, C: Sửa, D: Xóa)
docker diff my-api

# 7. Kiểm tra dung lượng ổ cứng Docker đang chiếm và dọn rác (Unused Containers, Networks, Dangling Images)
docker system df
docker system prune -f
```

### 4.2. Kỹ Thuật Cứu Hộ: Làm Sao Chui Vào Container Khi Nó Vừa Bật Đã Chết (`Exited (1)`)?

**Tình huống thực tế:** Bạn build xong image, chạy `docker run my-api`, nó chết ngay lập tức (`Exited (1)`). Bạn gõ `docker exec -it my-api sh` thì Docker báo lỗi:  
`Error response from daemon: Container ... is not running`!

**3 bước cứu hộ chuẩn Senior:**
1. **Bước 1 — Đọc di thư (`docker logs` & `docker inspect`):**
   ```bash
   docker logs my-api
   docker inspect my-api --format='ExitCode={{.State.ExitCode}} Error={{.State.Error}}'
   ```
2. **Bước 2 — Copy file cấu hình/log từ xác container ra ngoài để soi (`docker cp`):**
   `docker cp` vẫn hoạt động bình thường trên container đã `Exited`!
3. **Bước 3 — Ghi đè `--entrypoint` để mở cửa hậu vào Image:**
   Thay vì để image chạy lệnh khởi động bị lỗi của nó, ta ép nó chạy `/bin/sh` để chui vào bên trong kiểm tra xem file bị thiếu ở đâu, quyền `chmod` đúng chưa:
   ```bash
   docker run --rm -it --entrypoint sh my-image:v1
   ```

---

## 🧪 5. Thực Hành Lab 02 (Trong Thư Mục `labs/`)

Mời bạn mở thư mục **[labs/lab-02-cli-debugging-graceful-shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown/README.md)** để trực tiếp chạy 2 bài thực nghiệm:
1. **[01_sigterm_10s_trap_vs_graceful.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown/01_sigterm_10s_trap_vs_graceful.sh):** Bấm giờ so sánh 1 container bị mắc bẫy `/bin/sh` (tắt mất **10.3 giây**, bị giết bằng `Exit Code 137`) với 1 container bắt đúng `SIGTERM` (tắt êm đẹp trong **0.2 giây**, `Exit Code 143`).
2. **[02_rescue_crashed_container.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown/02_rescue_crashed_container.sh):** Thực hành giải cứu một container vừa bật lên đã chết (`Exited`) bằng `docker logs`, `docker diff`, `docker cp` và `--entrypoint sh`.

---

## 📚 Lộ Trình Học Tập
- **Bài 1:** [Giải Phẫu Bản Chất Container, Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)
- **Bài 2 (Hiện tại):** [Kiến Trúc Docker Engine, Vòng Đời, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)
- **Bài 3 (Tiếp theo):** [Giải Phẫu Dockerfile Chuyên Sâu, Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)
- **Bài 4:** [Docker Networking, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)
- **Bài 5:** [Kiến Trúc Kubernetes (K8s) Cho Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/05_kubernetes_architecture.md)

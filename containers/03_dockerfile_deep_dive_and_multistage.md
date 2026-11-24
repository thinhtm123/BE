# 🧅 Bài 3: Giải Phẫu Dockerfile Chuyên Sâu, Cơ Chế Layer Cache & Multi-Stage Build

> Một `Dockerfile` viết cẩu thả có thể tạo ra một Image nặng **1.2 GB**, mỗi lần sửa 1 dòng code phải chờ `docker build` mất **5 phút**, chạy dưới quyền `root` đầy lỗ hổng bảo mật và làm mất tín hiệu `SIGTERM`.  
> Ngược lại, một `Dockerfile` viết chuẩn kiến trúc sư chỉ nặng **15–30 MB**, build lại trong **2 giây** nhờ tận dụng tối đa **Layer Cache**, và miễn nhiễm với các cuộc tấn công leo thang đặc quyền.

---

## 🧅 1. Bản Chất Của Docker Image: Chồng Bánh Kếo Bất Biến (UnionFS / Overlay2)

Một Docker Image **KHÔNG** phải là một file nguyên khối. Nó là một chồng các **Lớp Chỉ Đọc (Read-Only Layers)** xếp chồng lên nhau thông qua hệ thống file hợp nhất (**Overlay2**).

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                 CƠ CHẾ OVERLAY2 & COPY-ON-WRITE (CoW)                        │
├──────────────────────────────────────────────────────────────────────────────┤
│  [ ✏️ Container Layer (Upperdir - Read/Write) ] ◄── Mọi thay đổi lúc chạy nằm│
│  ═════════════════════════════════════════════════  ở đây. Xóa container=Mất!│
│  [ 🔒 Layer 4: COPY ./src /app/src        (1.2 MB)  - Read-Only ]            │
│  [ 🔒 Layer 3: RUN npm ci --omit=dev      (85.0 MB) - Read-Only ]            │
│  [ 🔒 Layer 2: COPY package*.json ./      (12.0 KB) - Read-Only ]            │
│  [ 🔒 Layer 1: FROM node:20-alpine        (130 MB)  - Read-Only ]            │
└──────────────────────────────────────────────────────────────────────────────┘
```

### Cơ chế Copy-on-Write (CoW) hoạt động thế nào?
- Vì các Layer bên dưới là **Read-Only**, nên nếu bạn chạy **10 Containers** từ cùng một Image `node:20-alpine` (130MB), cả 10 Containers đó **dùng chung đúng 130MB trên ổ đĩa** chứ không tốn `10 x 130MB = 1.3GB`!
- Khi một Container muốn **sửa** một file có sẵn ở Layer dưới (ví dụ sửa `/etc/hosts`), hệ thống Overlay2 sẽ **copy file đó từ Layer Read-Only lên tầng Container Layer (Read/Write)** ở trên cùng rồi mới sửa bản copy đó.
- **Bẫy xóa file trong Dockerfile:** Nếu ở dòng `RUN` số 1 bạn tải một file `500MB`, sang dòng `RUN` số 2 bạn gõ `rm file_500mb` ➔ **Image của bạn VẪN NẶNG THÊM 500MB!** Vì Layer 1 đã bị khóa Read-Only vĩnh viễn, Layer 2 chỉ đặt một "dấu hiệu ẩn file" (*whiteout file*) đè lên chứ không xóa được dữ liệu ở Layer 1!
  - 👉 **Quy tắc:** Tải file, giải nén và xóa rác (`rm -rf /var/lib/apt/lists/*`) bắt buộc phải gộp trong **CÙNG 1 LỆNH `RUN`** nối bằng `&&`!

---

## ⚡ 2. Quy Tắc Vàng Tối Ưu Layer Cache (Giảm Thời Gian Build Từ 5 Phút Xuống 2 Giây)

Docker cache từng dòng lệnh trong `Dockerfile` từ trên xuống dưới.  
**Luật bất di bất dịch của Docker Build Cache:**  
> *"Một khi Layer thứ `N` bị thay đổi (Cache Miss), thì **TOÀN BỘ các Layer từ `N+1` trở xuống đều bị hủy Cache** và phải chạy lại từ đầu!"*

```
================================================================================
          SO SÁNH THỨ TỰ VIẾT DOCKERFILE: NGÂY THƠ VS TỐI ƯU CACHE
================================================================================

 ❌ CÁCH VIẾT SAI (Sửa 1 chữ trong code cũng phải tải lại toàn bộ thư viện!)
 ┌──────────────────────────────────────────┐
 │ FROM node:20-alpine                      │ ──► Cache HIT
 │ WORKDIR /app                             │ ──► Cache HIT
 │ COPY . .                                 │ ──► 💥 CACHE MISS! (Vì bạn vừa sửa file index.js)
 │ RUN npm install                          │ ──► ❌ PHẢI CHẠY LẠI (Tốn 2 phút tải thư viện!)
 └──────────────────────────────────────────┘

 ✅ CÁCH VIẾT CHUẨN (Tách file khai báo thư viện lên trước mã nguồn!)
 ┌──────────────────────────────────────────┐
 │ FROM node:20-alpine                      │ ──► Cache HIT
 │ WORKDIR /app                             │ ──► Cache HIT
 │ COPY package.json package-lock.json ./   │ ──► ⚡ Cache HIT! (Vì bạn không thêm thư viện mới)
 │ RUN npm ci --omit=dev                    │ ──► ⚡ Cache HIT! (0.0s — Bỏ qua cài đặt!)
 │ COPY ./src ./src                         │ ──► Chỉ chạy lại bước copy code (Mất 0.5 giây!)
 └──────────────────────────────────────────┘
```

```mermaid
graph TD
    classDef bad fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold;
    classDef hit fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;
    classDef fast fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph BAD_ORDER ["❌ 1. THỨ TỰ SAI (SỬA 1 DÒNG CODE = MẤT CACHE TOÀN BỘ)"]
        B1["FROM node:20-alpine"]:::hit
        B2["COPY . .<br/>💥 Sửa code -> Vỡ Cache từ đây!"]:::bad
        B3["RUN npm install<br/>❌ Phải tải lại thư viện mất 2 phút"]:::bad
        B1 --> B2 --> B3
    end

    subgraph GOOD_ORDER ["✅ 2. THỨ TỰ CHUẨN (GIỮ CACHE 100% CHO THƯ VIỆN)"]
        G1["FROM node:20-alpine<br/>⚡ Cache HIT"]:::hit
        G2["COPY package*.json ./<br/>⚡ Cache HIT"]:::hit
        G3["RUN npm ci --omit=dev<br/>⚡ Cache HIT (0.0s - Bỏ qua cài đặt!)"]:::hit
        G4["COPY ./src ./src<br/>🚀 Chỉ copy lại code (0.5s)"]:::fast
        G1 --> G2 --> G3 --> G4
    end
```

---

## ⚔️ 3. Phân Biệt 3 Cặp Chỉ Thị Hay Bị Nhầm Nhất Trong `Dockerfile`

### 3.1. `CMD` vs `ENTRYPOINT` (Và `Exec Form` vs `Shell Form`)

#### A. Luôn dùng `Exec Form` (`["executable", "param1"]`), tránh dùng `Shell Form`!
- **Shell Form:** `CMD node server.js`  
  ➔ Docker tự bọc thành `/bin/sh -c "node server.js"`. Lúc này `/bin/sh` chiếm `PID 1`, nuốt mất tín hiệu `SIGTERM` khiến container không thể Graceful Shutdown (như đã học ở Bài 2).
- **Exec Form (Chuẩn 100%):** `CMD ["node", "server.js"]`  
  ➔ Chạy trực tiếp `node` làm `PID 1`, nhận `SIGTERM` tức thì!

#### B. Khi nào dùng `ENTRYPOINT`, khi nào dùng `CMD`?
- **`ENTRYPOINT`:** Xác định **chương trình cố định** sẽ chạy của Container. Đối số truyền thêm ở cuối lệnh `docker run` sẽ được **nối thêm** vào sau `ENTRYPOINT`.
- **`CMD`:** Cung cấp **tham số mặc định** cho `ENTRYPOINT` (hoặc lệnh mặc định dễ dàng bị **ghi đè hoàn toàn** nếu người dùng truyền lệnh khác vào `docker run`).

```dockerfile
# Kết hợp hoàn hảo cả hai:
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
CMD ["--spring.profiles.active=prod"]
```
- Nếu gõ `docker run my-app` ➔ Chạy: `java -jar /app/app.jar --spring.profiles.active=prod`.
- Nếu gõ `docker run my-app --spring.profiles.active=staging` ➔ `CMD` bị thay thế ➔ Chạy: `java -jar /app/app.jar --spring.profiles.active=staging`.

---

### 3.2. `ARG` (Build-time) vs `ENV` (Run-time)

| Tiêu Chí | `ARG` (Build Argument) | `ENV` (Environment Variable) |
| :--- | :--- | :--- |
| **Thời điểm tồn tại** | **Chỉ tồn tại trong lúc `docker build`**. Khi container chạy lên (`docker run`), biến `ARG` biến mất! | Tồn tại cả lúc `docker build` **VÀ tồn tại suốt vòng đời khi Container chạy (`docker run`)**. |
| **Cách truyền từ ngoài** | `docker build --build-arg APP_VERSION=1.2.0 .` | `docker run -e PORT=8080 ...` |
| **Lưu ý bảo mật** | ❌ **KHÔNG dùng `ARG` để truyền Secret/Password!** Vì nó vẫn lộ nguyên hình khi ai đó gõ `docker history <image>`! | Dùng để cấu hình runtime (`PORT`, `NODE_ENV`, `TZ`). |

---

### 3.3. `COPY` vs `ADD`
- **`COPY` (Khuyên dùng 99%):** Chỉ làm đúng 1 việc minh bạch là copy file/thư mục từ máy Host vào Image.
- **`ADD`:** Có 2 tính năng ngầm dễ gây nguy hiểm: tự động giải nén file `.tar.gz` và tự tải file từ URL trên mạng. Chỉ dùng `ADD` khi bạn thực sự muốn tự động giải nén 1 file `.tar` local.

---

## 🚀 4. Multi-Stage Build: Phép Thuật Giảm Dung Lượng Image Từ 900MB Xuống 18MB

Khi viết Backend bằng **Java (Spring Boot / Maven), Go, TypeScript, C++**, bạn cần bộ SDK và trình biên dịch khổng lồ (JDK + Maven nặng ~600MB, Go SDK ~500MB, `node_modules` dev ~400MB) để **biên dịch (compile)** ra file chạy.  
Nhưng khi chạy trên Production, bạn **chỉ cần duy nhất file đã biên dịch** (file `.jar`, file binary Go, hoặc thư mục `dist/`).

**Multi-Stage Build** cho phép bạn dùng nhiều lệnh `FROM` trong cùng 1 `Dockerfile`:
- **Stage 1 (`builder`):** Dùng Image chứa đầy đủ SDK/Compiler để tải thư viện và build code.
- **Stage 2 (`runtime`):** Dùng một Image siêu tối giản (**Alpine Linux ~5MB** hoặc **Google Distroless ~15MB**) và chỉ nhặt đúng file thành phẩm từ Stage 1 sang bằng `COPY --from=builder`! Toàn bộ rác và SDK nặng сотни MB ở Stage 1 bị vứt bỏ hoàn toàn!

```
================================================================================
              KIẾN TRÚC MULTI-STAGE BUILD (LOẠI BỎ 95% DUNG LƯỢNG THỪA)
================================================================================

 ┌───────────────────────────────────────────────┐
 │ 🔨 STAGE 1: BUILDER (FROM golang:1.22-alpine) │
 │  • Chứa Go Compiler, Git, SDK (~350 MB)       │
 │  • Tải thư viện & Compile ra file `/app/api`  │
 └───────────────────────┬───────────────────────┘
                         │
                         │ Chỉ nhặt đúng 1 file binary `/app/api` (8 MB)
                         │ (`COPY --from=builder /app/api /app/api`)
                         ▼
 ┌───────────────────────────────────────────────┐
 │ 🚀 STAGE 2: PRODUCTION (FROM alpine:3.20)     │
 │  • Base OS siêu nhẹ (7 MB) + Binary (8 MB)    │
 │  • Không có mã nguồn `.go`, không có Compiler!│
 │  • Chạy bằng Non-root user (`USER appuser`)   │
 │  👉 TỔNG DUNG LƯỢNG CUỐI CÙNG: CHỈ ~15 MB!    │
 └───────────────────────────────────────────────┘
```

```mermaid
graph TD
    classDef build fill:#78350f,stroke:#f59e0b,stroke-width:2px,color:#fff,font-weight:bold;
    classDef trash fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold;
    classDef prod fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph STAGE_1 ["🔨 STAGE 1: BUILDER (FROM golang:1.22-alpine ~ 350MB)"]
        S1_SDK["📦 Bộ Compiler, Git, SDK & Thư Viện<br/>(Nặng ~340 MB)"]:::trash
        S1_BIN["⚙️ File Thực Thi Đã Biên Dịch (/app/api)<br/>(Chỉ nặng 8 MB)"]:::build
    end

    subgraph STAGE_2 ["🚀 STAGE 2: PRODUCTION (FROM alpine:3.20 ~ 15MB)"]
        S2_FINAL["✅ Base OS Alpine (7MB) + Binary (8MB)<br/>• User: appuser (Non-root)<br/>• Không chứa SDK hay Source Code"]:::prod
    end

    S1_BIN -->|"COPY --from=builder"| S2_FINAL
```

---

## 🛡️ 5. Checklist Bảo Mật & Tối Ưu Dockerfile Chuẩn Production

1. **Luôn có file `.dockerignore`:** Đặt cạnh `Dockerfile` để chặn không cho Docker gửi `.git`, `node_modules`, `.env`, `target/`, file log vào Build Context.
2. **Không bao giờ chạy quyền `root`:** Tạo user thường và chuyển sang user đó trước `ENTRYPOINT`:
   ```dockerfile
   RUN addgroup -S appgroup && adduser -S appuser -G appgroup
   USER appuser
   ```
3. **Khai báo `HEALTHCHECK`:** Giúp Docker tự biết tiến trình bên trong còn phản hồi HTTP 200 không (hay đã bị treo Deadlock):
   ```dockerfile
   HEALTHCHECK --interval=15s --timeout=3s --retries=3 \
     CMD wget -qO- http://localhost:8080/health || exit 1
   ```
4. **Dùng lệnh `docker history <image>`:** Để kiểm tra xem có layer nào trong Image bị phình dung lượng bất thường hay không.

---

## 🧪 6. Thực Hành Lab 03 (Trong Thư Mục `labs/`)

Mời bạn mở thư mục **[labs/lab-03-dockerfile-optimization](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/README.md)** để trực tiếp build và so sánh một Backend API thật với 2 phiên bản:
1. **[Dockerfile.bad](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/Dockerfile.bad):** Bản viết "ngây thơ" (1 stage, sai thứ tự cache, chạy quyền `root`, dùng Shell form).
2. **[Dockerfile.good](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/Dockerfile.good):** Bản tối ưu **Multi-stage Build + Layer Cache + Non-root User + Healthcheck**.
3. **[run_benchmark.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/run_benchmark.sh):** Script tự động build cả 2 bản và in bảng so sánh **Dung lượng Image (MB)**, **Các lớp `docker history`** và **Quyền User (`whoami`)**.

---

## 📚 Lộ Trình Học Tập
- **Bài 1:** [Giải Phẫu Bản Chất Container, Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)
- **Bài 2:** [Kiến Trúc Docker Engine, Vòng Đời, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)
- **Bài 3 (Hiện tại):** [Giải Phẫu Dockerfile Chuyên Sâu, Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)
- **Bài 4 (Tiếp theo):** [Docker Networking, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)
- **Bài 5:** [Kiến Trúc Kubernetes (K8s) Cho Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/05_kubernetes_architecture.md)

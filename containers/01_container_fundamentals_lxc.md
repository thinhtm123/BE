# 📦 Bài 1: Giải Phẫu Bản Chất Container, Linux Namespaces, cgroups & LXC (Kèm Lab Thực Hành)

> **Sự thật lớn nhất trong thế giới DevOps & Backend:**  
> **"Container KHÔNG TỒN TẠI trong nhân Linux!"** Không hề có một thực thể nào tên là "Container" ở cấp độ hệ điều hành.  
> Một Container thực chất chỉ là **một tiến trình bình thường (Normal Process)** đang chạy trên máy chủ, nhưng bị hệ điều hành **"bịt mắt"** (bằng **Linux Namespaces**) để nó tưởng mình đang sống trong một máy tính riêng, và bị **"xích cổ"** (bằng **cgroups**) để nó không ăn hết RAM/CPU của máy chủ.

Tài liệu này sẽ giúp bạn lột bỏ lớp vỏ "hộp đen" của Docker/LXC, hiểu tận gốc cách nhân Linux tạo ra Container và **trực tiếp gõ lệnh kiểm chứng ngay trên máy của bạn**.

---

## 💡 0. Mental Model: Tưởng Tượng Trong Đời Thực (Nhà Trọ vs Chung Cư Cao Cấp vs Phòng Kính Ảo Giác)

Để hiểu tại sao cả thế giới bỏ **Virtual Machine (Máy ảo)** truyền thống để chuyển sang **Container**, hãy hình dung 3 cách cho thuê chỗ ở:

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│ 1. CHẠY TRỰC TIẾP TRÊN MÁY CHỦ (Bare Metal - Không cô lập)                         │
│    Giống như 10 sinh viên ở chung 1 phòng ký túc xá không vách ngăn:                │
│    • Người A nấu mì làm khói mù mịt -> Cả 9 người kia ngạt thở.                     │
│    • App A cần Node.js v14, App B cần Node.js v20 -> Đánh nhau, cài đè thư viện!    │
├─────────────────────────────────────────────────────────────────────────────────────┤
│ 2. MÁY ẢO (Virtual Machine - VMware / VirtualBox)                                   │
│    Giống như xây 10 căn biệt thự riêng biệt hoàn toàn:                              │
│    • Mỗi căn tự xây móng riêng, máy phát điện riêng, bể nước riêng (Guest OS riêng).│
│    • An toàn tuyệt đối, nhưng cực kỳ tốn đất (tốn hàng chục GB RAM & ổ cứng)        │
│      và mất 2-3 phút mới bật xong cầu dao điện (Boot OS).                           │
├─────────────────────────────────────────────────────────────────────────────────────┤
│ 3. CONTAINER (LXC / Docker)                                                         │
│    Giống như 1 tòa nhà chung cư dùng chung móng, điện, nước (Shared Linux Kernel):  │
│    • Mỗi căn hộ có tường cách âm (Namespaces): Bên trong tưởng mình ở nhà riêng.    │
│    • Mỗi căn hộ có cầu chì giới hạn điện/nước riêng (cgroups): Dùng quá là tự ngắt. │
│    • Mở cửa bước vào ở ngay trong 0.05 giây (Chỉ là khởi chạy 1 process!).          │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

### Sơ đồ kiến trúc so sánh: Virtual Machine vs Container

```
  [ KIẾN TRÚC VIRTUAL MACHINE (NẶNG NỀ) ]        [ KIẾN TRÚC CONTAINER (SIÊU NHẸ) ]

  ┌─────────────────┐ ┌─────────────────┐        ┌─────────────────┐ ┌─────────────────┐
  │   Backend API   │ │   PostgreSQL    │        │   Backend API   │ │   PostgreSQL    │
  ├─────────────────┤ ├─────────────────┤        ├─────────────────┤ ├─────────────────┤
  │  Bins / Libs    │ │  Bins / Libs    │        │  Bins / Libs    │ │  Bins / Libs    │
  ├─────────────────┤ ├─────────────────┤        └────────┬────────┘ └────────┬────────┘
  │ Guest OS Ubuntu │ │ Guest OS Debian │                 │                   │
  │ (Tốn 2GB RAM!)  │ │ (Tốn 2GB RAM!)  │                 ▼                   ▼
  └────────┬────────┘ └────────┬────────┘        ┌─────────────────────────────────────┐
           │                   │                 │  Container Runtime (Docker / runc)  │
           ▼                   ▼                 │  (Chỉ làm nhiệm vụ gọi System Call) │
  ┌─────────────────────────────────────┐        └──────────────────┬──────────────────┘
  │    Hypervisor (Giả lập phần cứng)   │                           │ (Dùng chung 100%)
  └──────────────────┬──────────────────┘                           ▼
                     ▼                           ┌─────────────────────────────────────┐
  ┌─────────────────────────────────────┐        │    🐧 HOST LINUX KERNEL DUY NHẤT    │
  │         🐧 HOST OS KERNEL           │        │     (Namespaces + cgroups + VFS)    │
  ├─────────────────────────────────────┤        ├─────────────────────────────────────┤
  │     🖥️ PHYSICAL HARDWARE (CPU/RAM)  │        │     🖥️ PHYSICAL HARDWARE (CPU/RAM)  │
  └─────────────────────────────────────┘        └─────────────────────────────────────┘
```

```mermaid
graph TD
    classDef app fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold;
    classDef heavy fill:#881337,stroke:#f43f5e,stroke-width:2px,color:#fff,font-weight:bold;
    classDef light fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;
    classDef base fill:#1e293b,stroke:#64748b,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph VM_STACK ["🐢 1. VIRTUAL MACHINE (MỖI MÁY 1 HỆ ĐIỀU HÀNH RIÊNG)"]
        VM_App["📦 App + Thư Viện<br/>(Khởi động: 2 - 3 phút)"]:::app
        VM_OS["💿 Guest OS Riêng (Ubuntu / Debian)<br/>❌ Tốn hàng GB RAM & Disk cho mỗi VM"]:::heavy
        VM_Hyp["⚙️ Hypervisor (VMware / KVM)<br/>Giả lập phần cứng ảo nặng nề"]:::heavy
        VM_Base["🐧 Host OS Kernel + 🖥️ Phần Cứng Vật Lý"]:::base

        VM_App --> VM_OS --> VM_Hyp --> VM_Base
    end

    subgraph CONT_STACK ["⚡ 2. CONTAINER (DÙNG CHUNG NHÂN LINUX MÁY CHỦ)"]
        C_App["🐳 Container 1 (API) & 🐘 Container 2 (Postgres)<br/>(Khởi động: 50ms - Chỉ là tiến trình cô lập!)"]:::app
        C_Run["⚡ Container Runtime (containerd / runc)<br/>✅ Không có Guest OS - Siêu nhẹ (Vài MB)"]:::light
        C_Base["🐧 Shared Host Linux Kernel (Namespaces + cgroups)<br/>🖥️ Phần Cứng Vật Lý"]:::base

        C_App --> C_Run --> C_Base
    end
```

> ⚠️ **Lưu ý quan trọng trên macOS và Windows:**  
> Vì Container bắt buộc phải dùng **Nhân Linux (Linux Kernel)**, còn máy Mac của bạn dùng nhân **Darwin (XNU)**, nên khi bạn bật **Docker Desktop** trên Mac, Docker Desktop âm thầm tạo ra **1 máy ảo Linux siêu nhẹ** chạy ẩn bên dưới, và tất cả các Container của bạn đều chạy chung trên nhân của máy ảo Linux đó!

---

## 🔬 1. Giải Phẫu Vũ Khí Số 1: Linux Namespaces (Bức Tường Ảo Giác)

**Linux Namespaces** là tính năng của nhân Linux trả lời câu hỏi: **"Tiến trình này được phép NHÌN THẤY những gì?"**  
Khi Docker khởi chạy một Container, nó gọi lệnh hệ thống `clone()` kèm theo 6 lá cờ Namespace sau đây:

```
┌───────────────────────────────────────────────────────────────────────────────────┐
│                      6 LOẠI LINUX NAMESPACES CỐT LÕI                              │
├──────────┬────────────────────────────┬───────────────────────────────────────────┤
│ Tên NS   │ Cô lập cái gì?             │ Ảo giác mà Container nhìn thấy            │
├──────────┼────────────────────────────┼───────────────────────────────────────────┤
│ 1. PID   │ Process IDs (Mã tiến trình)│ App bên trong luôn thấy mình là `PID 1`!  │
│ 2. NET   │ Network (Card mạng, Port)  │ Có IP riêng, cổng 80/5432 riêng biệt.     │
│ 3. MNT   │ Mount Points (Cây thư mục) │ Có thư mục gốc `/` riêng, không thấy Host.│
│ 4. UTS   │ Hostname & Domain Name     │ Có tên máy riêng (VD: `96409e4f00a6`).    │
│ 5. IPC   │ Inter-Process Communication│ Bộ nhớ chia sẻ (Shared Memory) riêng biệt.│
│ 6. USER  │ User & Group IDs           │ Là `root` (UID 0) bên trong nhưng vô hại! │
└──────────┴────────────────────────────┴───────────────────────────────────────────┘
```

### 🧪 LAB DEMO 1.1: Kiểm Chứng PID & UTS Namespace Ngay Trên Máy Của Bạn

Trên máy bạn hiện đang có sẵn container `postgres-learn` đang chạy. Hãy mở Terminal và chạy thử các lệnh sau để tận mắt thấy "ảo giác" của Namespace:

#### Bước 1: Xem danh sách tiến trình từ BÊN TRONG container `postgres-learn`
```bash
docker exec postgres-learn ps aux
```

**Kết quả thực tế trên máy của bạn:**
```text
PID   USER     TIME  COMMAND
    1 postgres  0:29 postgres
   27 postgres  0:00 postgres: checkpointer 
   28 postgres  0:06 postgres: background writer 
   30 postgres  0:06 postgres: walwriter 
   31 postgres  0:11 postgres: autovacuum launcher 
   32 postgres  0:01 postgres: logical replication launcher 
20628 root      0:00 ps aux
```
👉 **Quan sát kỹ:**
1. Tiến trình `postgres` tự nhìn thấy mã của nó là **`PID 1`** (Tiến trình gốc tối cao!).
2. Nó chỉ nhìn thấy đúng **7 tiến trình** của riêng nó, hoàn toàn mù tịt không biết bên ngoài máy chủ còn hàng trăm tiến trình khác.

#### Bước 2: Soi từ BÊN NGOÀI (Góc nhìn của Nhân Linux Host)
Nếu nhìn từ nhân Linux bên ngoài vào container này bằng lệnh:
```bash
docker top postgres-learn
```
Bạn sẽ thấy tiến trình `postgres` thực chất mang một số PID khác (ví dụ `PID 4182`) trên Host Kernel!
- **Một tiến trình có 2 số Chứng Minh Thư (PID):**
  - Ngoài đời thực (Host Kernel): `PID 4182`
  - Trong phòng kính ảo giác (Container PID Namespace): `PID 1`

> 💥 **Hệ quả sống còn cho Backend Developer:**  
> Trong Linux, nếu **`PID 1` chết**, toàn bộ Namespace đó bị nhân Linux hủy diệt ngay lập tức!  
> Đó là lý do một Container chỉ sống chừng nào tiến trình `PID 1` (tiến trình chính bạn khai báo ở `ENTRYPOINT` / `CMD`) còn chạy ở chế độ **Foreground**. Nếu bạn chạy app ở chế độ Background (`daemon`), `PID 1` kết thúc ngay -> Container tắt phụt ngay lập tức (`Exited (0)`)!

---

## ⛓️ 2. Giải Phẫu Vũ Khí Số 2: Control Groups (`cgroups` — Chiếc Vòng Kim Cô)

Nếu **Namespaces** bịt mắt không cho Container nhìn thấy hàng xóm, thì điều gì ngăn cản một Container bị lỗi vòng lặp vô tận (`while(true)`) ăn sạch 100% CPU và 16GB RAM của máy chủ, làm chết chùm toàn bộ các Container khác?

Đó chính là nhiệm vụ của **Control Groups (`cgroups`)** — cơ chế do các kỹ sư Google đóng góp vào nhân Linux năm 2007.

```
================================================================================
              CÁCH CGROUPS PHÂN CHIA & KHỐNG CHẾ TÀI NGUYÊN PHẦN CỨNG
================================================================================

                   [ 🖥️ Tổng RAM Máy Chủ: 8 GB | CPU: 4 Cores ]
                                        │
                    ┌───────────────────┴───────────────────┐
                    ▼ (cgroup 1)                            ▼ (cgroup 2)
    ┌───────────────────────────────┐       ┌───────────────────────────────┐
    │ 📦 Container: Backend API     │       │ 🐘 Container: PostgreSQL      │
    │ • Memory Limit: 512 MB        │       │ • Memory Limit: 2 GB          │
    │ • CPU Quota: 1.5 Cores        │       │ • CPU Quota: 2.0 Cores        │
    │ • Max PIDs: 100 (Chống ForkBomb│      │ • Block I/O Weight: 500       │
    └───────────────┬───────────────┘       └───────────────────────────────┘
                    │
         (Nếu bị Memory Leak vượt 512MB)
                    ▼
        💀 Linux Kernel OOM Killer
        Bắn chết RIÊNG Container Backend API (Exit Code 137)!
        PostgreSQL bên cạnh vẫn sống khỏe 100%!
```

```mermaid
sequenceDiagram
    autonumber
    participant App as 📦 Container Backend (Limit: 256MB)
    participant CG as ⛓️ Linux cgroups Subsystem
    participant OOM as 💀 Kernel OOM Killer
    participant DB as 🐘 Container Postgres (An toàn)

    App->>CG: Xin cấp phát 100MB RAM
    CG-->>App: Cho phép (Đang dùng 100MB / 256MB)
    
    App->>CG: Bị lỗi Memory Leak, xin thêm 200MB RAM (Tổng 300MB)
    Note over App,CG: Vượt ngưỡng cứng memory.max = 256MB của cgroup!
    CG->>OOM: Báo động vi phạm giới hạn bộ nhớ cgroup
    OOM->>App: Gửi tín hiệu SIGKILL (Kill -9) -> Container chết với Exit Code 137
    Note over DB: Không bị ảnh hưởng chút nào vì nằm ở cgroup khác
```

### 🧪 LAB DEMO 1.2: Thực Hành Khống Chế RAM & CPU Bằng `cgroups`

Hãy tự tay chạy các lệnh sau trên Terminal của bạn để xem `cgroups` hoạt động thật:

#### 1. Xem mức tiêu thụ tài nguyên hiện tại của `postgres-learn`
```bash
docker stats --no-stream postgres-learn
```
**Kết quả trên máy bạn:**
```text
CONTAINER ID   NAME             CPU %   MEM USAGE / LIMIT     MEM %   PIDS
96409e4f00a6   postgres-learn   0.00%   53.66MiB / 7.654GiB   0.68%   7
```
*(Vì lúc tạo `postgres-learn` bạn không đặt giới hạn `--memory`, nên nó được phép ăn tối đa toàn bộ `7.654GiB` RAM của máy ảo Docker!)*

#### 2. Chạy thử 1 Container bị "xích" cứng 64MB RAM và 0.5 CPU Core
Bạn hãy gõ lệnh này vào Terminal:
```bash
docker run -d --name demo-cgroup --memory="64m" --cpus="0.5" alpine sleep 300
```
Sau đó kiểm tra lại bằng `docker stats --no-stream demo-cgroup`:
```text
CONTAINER ID   NAME          CPU %   MEM USAGE / LIMIT   MEM %   PIDS
...            demo-cgroup   0.00%   420KiB / 64MiB      0.64%   1
```
👉 Bạn thấy cột `LIMIT` bây giờ đã bị khóa chặt ở mức **`64MiB`**!

#### 3. Soi trực tiếp file cấu hình `cgroups v2` bên trong nhân Linux
Hãy chui vào bên trong `demo-cgroup` để đọc file của nhân Linux quy định giới hạn RAM của chính nó:
```bash
# Xem giới hạn RAM bằng byte (64MB = 64 * 1024 * 1024 = 67108864 bytes)
docker exec demo-cgroup cat /sys/fs/cgroup/memory.max

# Xem giới hạn CPU (50000 / 100000 microseconds = 0.5 CPU Core)
docker exec demo-cgroup cat /sys/fs/cgroup/cpu.max
```
*(Xong bài test, bạn dọn dẹp container thử nghiệm bằng lệnh: `docker rm -f demo-cgroup`)*.

> 💡 **Mẹo phỏng vấn Senior Backend:**  
> Khi đi làm, nếu thấy Container trên Docker hoặc Pod trên Kubernetes tự nhiên bị khởi động lại kèm mã lỗi **`Exit Code 137`** (`128 + 9 (SIGKILL)`), bạn biết ngay 100% là ứng dụng đã ăn vượt trần `cgroups` Memory Limit và bị **OOM Killer** trảm!

---

## 🧱 3. Vũ Khí Số 3: RootFS (`chroot` / `pivot_root`) & LXC Là Gì?

### 3.1. Tại sao chạy Ubuntu Container trên máy chủ CentOS/macOS lại có lệnh `apt-get`?
Nhiều người thắc mắc: *"Nếu Container dùng chung Kernel với máy chủ, tại sao máy chủ của tôi là Alpine/RedHat mà tôi lại chạy được Container Ubuntu có lệnh `apt`?"*
- Bởi vì một Hệ điều hành gồm 2 phần tách biệt:
  1. **Kernel Space (Nhân Linux):** Quản lý CPU, RAM, Driver phần cứng, Network stack. *(Phần này dùng chung 100%)*.
  2. **User Space (Root File System — `/`):** Các thư mục `/bin`, `/usr`, `/etc`, thư viện `glibc`, công cụ `apt` (của Ubuntu) hay `apk` (của Alpine).
- Mỗi Container được gắn (`pivot_root`) vào một thư mục **RootFS riêng** (bằng **MNT Namespace**). Do đó Container Ubuntu chỉ đơn giản là dùng **Nhân Linux của máy chủ**, nhưng đọc các file chương trình `/bin/bash`, `/usr/bin/apt` từ **bộ thư mục của Ubuntu**!

### 3.2. LXC (Linux Containers) vs Docker — Khác nhau ở điểm nào?

Trên roadmap của bạn có mục **LXC** nằm ngay dưới **Docker**. Đây là sự khác biệt cốt lõi:

| Tiêu Chí | 🐧 LXC (Linux Containers - 2008) | 🐳 Docker (Application Containers - 2013) |
| :--- | :--- | :--- |
| **Triết lý thiết kế** | **System Container (Container Hệ thống):** Giả lập một máy chủ Linux hoàn chỉnh, có `init/systemd`, chạy cả SSH, Cron, DB, Web chung trong 1 LXC. | **Application Container (Container Ứng dụng):** Mỗi Container chỉ chạy **ĐÚNG 1 TIẾN TRÌNH** (1 Container cho API, 1 Container riêng cho Postgres). |
| **Đóng gói & Di chuyển** | Không có chuẩn đóng gói Layer hay Registry mạnh mẽ; cấu hình gắn chặt với máy chủ. | Phát minh ra **Dockerfile + Layered Image (OverlayFS) + Docker Registry** ➔ Push/Pull đi khắp thế giới trong vài giây. |
| **Vòng đời (State)** | Thường được dùng như một VPS lâu dài (Stateful), SSH vào cài đặt sửa chữa trực tiếp. | **Bất biến (Immutable & Ephemeral):** Cần nâng cấp code? Xóa container cũ, tạo container mới từ Image mới! |
| **Ứng dụng hiện nay** | Dùng nhiều trong hạ tầng ảo hóa Proxmox VE để thay thế VM nhẹ. | **Tiêu chuẩn tuyệt đối (99%)** cho Backend, Microservices, CI/CD và Kubernetes. |

---

## 🧪 4. Thực Hành Lab 01 (Đã Tách Riêng Trong Thư Mục `labs/`)

Toàn bộ script thực hành của Bài 1 đã được tách riêng vào thư mục **[labs/lab-01-namespaces-cgroups](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/README.md)**:
1. **[01_inspect_namespaces.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/01_inspect_namespaces.sh)** — Kiểm chứng PID (`PID 1` bên trong vs `PID 37155` bên ngoài), UTS (Hostname) & NET Namespace.
2. **[02_test_cgroups_limit.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/02_test_cgroups_limit.sh)** — Khóa cứng 64MB RAM & 0.5 CPU, đọc trực tiếp `/sys/fs/cgroup/memory.max` và `cpu.max`.
3. **[03_simulate_oom_kill_137.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/03_simulate_oom_kill_137.sh)** — Cố tình làm tràn 16MB RAM để bắt tận tay lỗi **`Exit Code 137` (`OOMKilled: true`)**.

---

## ✅ 5. Tóm Tắt Kiến Thức Cốt Lõi Bài 1 (Checklist Tự Kiểm Tra)

Trước khi bước sang **Bài 2 (Thực hành giải phẫu Docker Image, Layer Cache & tự tay đóng gói 1 Backend App bằng Multi-stage Dockerfile)**, hãy chắc chắn bạn đã nắm vững 4 điểm sau:

- [ ] **Container = Tiến trình Linux bình thường** + **Namespaces** (Cô lập tầm nhìn) + **cgroups** (Giới hạn RAM/CPU) + **RootFS** (Hệ thống file riêng).
- [ ] Tiến trình chính trong Container luôn mang **`PID 1`**. Nếu `PID 1` dừng hoặc chạy ngầm (background), Container sẽ tắt ngay lập tức.
- [ ] **`Exit Code 137`** có nghĩa là Container bị nhân Linux giết (`SIGKILL -9`) vì vượt quá giới hạn RAM của `cgroups` (**OOM Killed**).
- [ ] **LXC** dùng để tạo "máy Linux ảo chứa nhiều dịch vụ", còn **Docker** dùng để đóng gói **"1 tiến trình ứng dụng bất biến"**.

---

## 📚 Lộ Trình Học Tập
- **Bài 1 (Hiện tại):** [Giải Phẫu Bản Chất Container, Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)
- **Bài 2 (Tiếp theo):** [Kiến Trúc Docker Engine, Vòng Đời, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)
- **Bài 3:** [Giải Phẫu Dockerfile Chuyên Sâu, Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)
- **Bài 4:** [Docker Networking, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)
- **Bài 5:** [Kiến Trúc Kubernetes (K8s) Cho Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/05_kubernetes_architecture.md)

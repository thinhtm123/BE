# 🧪 Lab 01: Thực Hành Giải Phẫu Linux Namespaces, cgroups & OOM Killer (Exit Code 137)

> **Mục tiêu bài Lab:**  
> Không chỉ đọc lý thuyết — bạn sẽ trực tiếp chạy 3 kịch bản thực nghiệm trên Docker Engine để tận mắt kiểm chứng:
> 1. **Ảo giác của Namespaces:** Một tiến trình có 2 mã PID khác nhau (bên trong thấy mình là `PID 1`, bên ngoài Host lại là một PID khác).
> 2. **Chiếc vòng kim cô `cgroups`:** Khóa cứng 64MB RAM và 0.5 CPU Core, chui thẳng vào `/sys/fs/cgroup/` của nhân Linux để đọc thông số.
> 3. **Tái hiện lỗi kinh điển `Exit Code 137` (OOM Killed):** Cố tình làm tràn RAM một Container để xem nhân Linux bắn hạ riêng Container đó bằng `SIGKILL (-9)` mà không ảnh hưởng tới máy chủ.

---

## 📂 Danh Sách File Thực Hành Trong Lab 01

- [01_inspect_namespaces.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/01_inspect_namespaces.sh) — Kiểm chứng PID, UTS (Hostname), MNT và NET Namespace.
- [02_test_cgroups_limit.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/02_test_cgroups_limit.sh) — Khóa cứng RAM/CPU bằng `cgroups` và đọc trực tiếp file cấu hình Kernel.
- [03_simulate_oom_kill_137.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups/03_simulate_oom_kill_137.sh) — Giả lập Memory Leak vượt ngưỡng `cgroups` để bắt tận tay lỗi `Exit Code 137 (OOMKilled: true)`.

---

## 🚀 Cách Chạy Thực Hành

Mở Terminal tại thư mục này:

```bash
cd "/Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-01-namespaces-cgroups"
chmod +x *.sh
```

### Bài thực hành 1: Kiểm chứng Namespaces
```bash
./01_inspect_namespaces.sh
```
**Điểm cần quan sát:**
- Bên trong container, lệnh `ps aux` chỉ thấy đúng tiến trình của nó với **`PID 1`**.
- Nhưng lệnh `docker top` chạy từ bên ngoài lại cho thấy số PID thật trên nhân Linux máy chủ là một con số hàng nghìn (ví dụ: `4182` hoặc `25190`).

---

### Bài thực hành 2: Kiểm chứng giới hạn tài nguyên `cgroups`
```bash
./02_test_cgroups_limit.sh
```
**Điểm cần quan sát:**
- Khi truyền `--memory="64m" --cpus="0.5"`, Docker không làm phép thuật gì cả — nó chỉ ghi con số `67108864` (tức `64 * 1024 * 1024 bytes`) vào file `/sys/fs/cgroup/memory.max` và `50000 100000` (50% thời gian CPU) vào `/sys/fs/cgroup/cpu.max` của nhân Linux.

---

### Bài thực hành 3: Tái hiện thảm họa tràn RAM (`Exit Code 137`)
```bash
./03_simulate_oom_kill_137.sh
```
**Điểm cần quan sát:**
- Container được cấp tối đa `16MB` RAM nhưng cố tình nạp một chuỗi lớn vào bộ nhớ `/dev/shm` hoặc biến RAM vượt ngưỡng.
- Nhân Linux lập tức kích hoạt **OOM Killer**, giết chết container và khi kiểm tra `docker inspect`, bạn sẽ thấy:
  - `"OOMKilled": true`
  - `"ExitCode": 137` (`128 + 9 (SIGKILL)`)

---

## 📚 Quay Lại Bài Lý Thuyết
- [Bài 1: Giải Phẫu Bản Chất Container, Linux Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)

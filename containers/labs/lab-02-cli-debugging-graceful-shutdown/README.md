# 🧪 Lab 02: Thực Hành Bẫy 10 Giây `docker stop` (`SIGTERM` vs `SIGKILL`) & Cứu Hộ Container Chết

> **Mục tiêu bài Lab:**
> 1. **Chứng kiến "Bẫy đơ 10 giây" khi dùng `docker stop`:** Tại sao tiến trình chạy qua `/bin/sh -c` không nhận được tín hiệu `SIGTERM`, làm Docker phải chờ hết 10 giây rồi bắn `SIGKILL` (`Exit Code 137`), và cách dùng `exec` / `--init` để tắt êm đẹp trong **0.2 giây** (`Exit Code 143`).
> 2. **Kỹ thuật cứu hộ Container vừa bật đã chết (`Exited (1)`):** Khi `docker exec` bó tay vì container không chạy, thực hành dùng `docker logs`, `docker inspect`, `docker diff`, `docker cp` (lấy file từ xác container) và ghi đè `--entrypoint sh`.

---

## 📂 Danh Sách File Thực Hành

- [01_sigterm_10s_trap_vs_graceful.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown/01_sigterm_10s_trap_vs_graceful.sh) — Bấm giờ so sánh Container bị đơ chờ `SIGKILL` vs Container bắt đúng `SIGTERM` (Graceful Shutdown).
- [02_rescue_crashed_container.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown/02_rescue_crashed_container.sh) — Thực hành 4 bước khám nghiệm & cứu hộ một Container bị crash ngay lúc khởi động.

---

## 🚀 Cách Chạy Thực Hành

```bash
cd "/Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-02-cli-debugging-graceful-shutdown"
chmod +x *.sh
./01_sigterm_10s_trap_vs_graceful.sh
./02_rescue_crashed_container.sh
```

---

## 📚 Quay Lại Bài Lý Thuyết
- [Bài 2: Kiến Trúc Docker Engine, Vòng Đời Container, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)

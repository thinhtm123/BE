# 🧪 Lab 03: Thực Hành So Sánh Dockerfile "Ngây Thơ" vs Multi-Stage Build Chuẩn Production

> **Mục tiêu bài Lab:**  
> Bạn sẽ tự tay chạy script `run_benchmark.sh` để build cùng một ứng dụng Backend bằng 2 file `Dockerfile.bad` và `Dockerfile.good`, qua đó tận mắt chứng kiến:
> 1. **Bẫy xóa file khác Layer (`RUN rm` không làm giảm dung lượng Image!)** thông qua lệnh `docker history`.
> 2. **Sức mạnh của Multi-Stage Build:** Loại bỏ hoàn toàn 50MB SDK/Compiler ở tầng `builder`, giữ cho Image Production chỉ nặng đúng **13.5 MB** (bằng đúng nhân Alpine gốc!).
> 3. **Bảo mật Non-Root User:** Kiểm chứng `Dockerfile.bad` chạy dưới quyền `root (UID 0)` nguy hiểm, trong khi `Dockerfile.good` chạy dưới quyền `appuser (UID 1001)`.

---

## 📂 Danh Sách File Trong Lab 03

- [Dockerfile.bad](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/Dockerfile.bad) — Cách viết sai phổ biến: 1 Stage duy nhất, xóa file tạm ở lệnh `RUN` riêng biệt, chạy quyền `root`.
- [Dockerfile.good](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/Dockerfile.good) — Chuẩn Production: Multi-stage Build (`builder` ➔ `runtime`), Non-root User, Exec Form.
- [Dockerfile.spring-boot.example](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/Dockerfile.spring-boot.example) — Mẫu Multi-Stage Dockerfile chuẩn thực tế cho dự án **Java 21 / Spring Boot (Maven)**.
- [run_benchmark.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization/run_benchmark.sh) — Script tự động build cả 2 Image, đo dung lượng, soi `docker history` và kiểm tra quyền User.

---

## 🚀 Cách Chạy Thực Hành

```bash
cd "/Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-03-dockerfile-optimization"
chmod +x run_benchmark.sh
./run_benchmark.sh
```

---

## 📚 Quay Lại Bài Lý Thuyết
- [Bài 3: Giải Phẫu Dockerfile Chuyên Sâu, Cơ Chế Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)

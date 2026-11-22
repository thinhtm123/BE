# 🧪 Lab 04: Thực Hành Docker Network (DNS & `host.docker.internal`), Named Volumes & Docker Compose Production

> **Mục tiêu bài Lab:**
> 1. **Kiểm chứng Embedded DNS & `host.docker.internal`:** Thấy tận mắt tại sao Default Bridge không phân giải được tên Container, còn User-Defined Bridge thì gọi thẳng tên service mượt mà; đồng thời từ bên trong Container gọi ngược ra ngoài máy Mac tới cổng `5433` (nơi `postgres-learn` của bạn đang chạy!).
> 2. **Kiểm chứng sự bất tử của Named Volume:** Ghi file dữ liệu quan trọng vào Volume, xóa sổ hoàn toàn Container cũ (`docker rm -f`), bật Container mới lên và thấy dữ liệu vẫn còn nguyên 100%.
> 3. **Chạy cụm `docker-compose.yml` chuẩn Production:** Tận mắt thấy `depends_on: condition: service_healthy` buộc Backend chờ PostgreSQL và Redis đạt trạng thái `Healthy` rồi mới khởi chạy.

---

## 📂 Danh Sách File Thực Hành

- [01_network_dns_and_host_internal.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-04-fullstack-compose-production/01_network_dns_and_host_internal.sh) — Thực nghiệm Default Bridge vs User-Defined Bridge DNS & `host.docker.internal`.
- [02_named_volume_persistence.sh](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-04-fullstack-compose-production/02_named_volume_persistence.sh) — Thực nghiệm xóa Container nhưng dữ liệu trong Named Volume vẫn bất tử.
- [docker-compose.yml](file:///Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-04-fullstack-compose-production/docker-compose.yml) — File Docker Compose chuẩn Production (tận dụng các Image `postgres:16-alpine`, `redis:7-alpine`, `alpine:latest` có sẵn trên máy bạn nên chạy lên ngay trong 3 giây!).

---

## 🚀 Cách Chạy Thực Hành

```bash
cd "/Users/thinhnguyen/DEVELOP/BE/containers/labs/lab-04-fullstack-compose-production"
chmod +x *.sh

# 1. Chạy Lab Network & DNS
./01_network_dns_and_host_internal.sh

# 2. Chạy Lab Named Volume Persistence
./02_named_volume_persistence.sh

# 3. Khởi chạy cụm Docker Compose Production
docker compose up -d
docker compose ps
docker compose logs backend-worker

# Dọn dẹp cụm Compose sau khi xem xong
docker compose down -v
```

---

## 📚 Quay Lại Bài Lý Thuyết
- [Bài 4: Docker Networking Chuyên Sâu, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)

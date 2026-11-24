# ☸️ Kubernetes (K8s): Kiến Trúc Container Orchestration Cho Production

> Docker giúp đóng gói và chạy container trên **1 máy chủ**. Nhưng khi hệ thống cần chạy trên **10–100 máy chủ**, tự động khởi động lại khi container chết, tự mở rộng (Auto-scale) khi traffic tăng vọt và cập nhật code **Zero-Downtime** — bạn cần **Container Orchestration**, và **Kubernetes (K8s)** là tiêu chuẩn tuyệt đối hiện nay.

---

## 🏛️ 1. Kiến Trúc Cụm Kubernetes (Control Plane vs Worker Nodes)

Một cụm K8s (Cluster) gồm 2 phần: **Control Plane** (bộ não điều phối) và các **Worker Nodes** (nơi trực tiếp chạy ứng dụng của bạn).

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                       KUBERNETES CLUSTER ARCHITECTURE                        │
├──────────────────────────────────────┬───────────────────────────────────────┤
│     CONTROL PLANE (Master Node)      │        WORKER NODES (Data Plane)      │
├──────────────────────────────────────┼───────────────────────────────────────┤
│ • kube-apiserver: Cổng giao tiếp duy │ • kubelet: Agent nhận lệnh từ Master  │
│   nhất (nhận lệnh `kubectl`, YAML)   │   để bật/tắt các Pods trên node này.  │
│ • etcd: Key-Value DB lưu toàn bộ     │ • kube-proxy: Quản lý quy tắc mạng,   │
│   trạng thái cụm (Source of Truth)   │   điều hướng traffic tới đúng Pod.    │
│ • kube-scheduler: Chọn Worker Node   │ • Container Runtime (containerd):     │
│   nào còn đủ RAM/CPU để đặt Pod mới. │   Chạy các container bên trong Pod.   │
│ • controller-manager: Đảm bảo số Pod │                                       │
│   thực tế luôn khớp số lượng mong muốn│  [ Pod 1 ]   [ Pod 2 ]   [ Pod 3 ]   │
└──────────────────────────────────────┴───────────────────────────────────────┘
```

```mermaid
graph TD
    classDef master fill:#1e293b,stroke:#64748b,stroke-width:2px,color:#fff,font-weight:bold;
    classDef worker fill:#065f46,stroke:#10b981,stroke-width:2px,color:#fff,font-weight:bold;
    classDef app fill:#1e3a8a,stroke:#3b82f6,stroke-width:2px,color:#fff,font-weight:bold;

    subgraph CONTROL_PLANE ["🧠 CONTROL PLANE (MASTER NODE - BỘ NÃO ĐIỀU PHỐI)"]
        API["🛡️ kube-apiserver<br/>(Cổng giao tiếp REST duy nhất)"]:::master
        Etcd["🗄️ etcd<br/>(Lưu toàn bộ trạng thái Cluster)"]:::master
        Sched["⚖️ kube-scheduler & Controller<br/>(Chọn Node & Tự phục hồi Pod)"]:::master

        API <--> Etcd
        API <--> Sched
    end

    subgraph WORKER_NODE ["🖥️ WORKER NODE (DATA PLANE - NƠI CHẠY APP)"]
        Kubelet["⚙️ kubelet + containerd + kube-proxy<br/>(Nhận lệnh từ Master & Quản lý mạng)"]:::worker
        Pod1["📦 Pod 1: Backend API v1"]:::app
        Pod2["📦 Pod 2: Backend API v1"]:::app

        Kubelet --> Pod1
        Kubelet --> Pod2
    end

    API -->|"Ra lệnh khởi tạo & giám sát Pods"| Kubelet
```

---

## 🧩 2. Các Đối Tượng (Objects) Cốt Lõi Backend Cần Nắm

1. **Pod:** Đơn vị nhỏ nhất trong K8s (bọc quanh 1 hoặc vài container dùng chung IP và Volume). *Lưu ý:* Pod rất mong manh — nếu Pod chết, nó bị thay bằng Pod mới với **IP hoàn toàn mới**.
2. **Deployment & ReplicaSet:**
   - Bạn không bao giờ tạo Pod trần trực tiếp. Bạn khai báo **Deployment** (ví dụ: `replicas: 3`).
   - Nếu 1 Pod sập, **ReplicaSet** tự động dựng ngay Pod thứ 3 lên (**Self-healing**).
   - Hỗ trợ **Rolling Update** (cập nhật từng Pod từ v1 lên v2 không downtime) và **Rollback**.
3. **Service:** Vì IP của Pod thay đổi liên tục, **Service** cung cấp một **tên miền nội bộ (DNS) và IP tĩnh ổn định**, đồng thời làm Load Balancer chia tải đều cho các Pod phía sau:
   - `ClusterIP`: Chỉ gọi được bên trong cụm (dùng cho Database, Internal Microservices).
   - `LoadBalancer`: Mở cổng ra Internet thông qua Cloud Load Balancer (AWS ELB, GCP LB).
4. **Ingress:** Tầng Reverse Proxy (thường dùng Nginx Ingress / Envoy) đứng ở ngoài cùng, định tuyến HTTP/HTTPS theo domain và path (ví dụ: `api.shop.com/users` -> User Service, `api.shop.com/orders` -> Order Service) và xử lý TLS/SSL.
5. **ConfigMap & Secret:** Tách cấu hình không nhạy cảm (`ConfigMap`) và mật khẩu/API key (`Secret`) ra khỏi Docker Image.
6. **HPA (Horizontal Pod Autoscaler):** Tự động tăng số lượng Pod từ 3 lên 15 khi CPU/RAM vượt ngưỡng (ví dụ > 75%) và tự thu gọn lại khi hết cao điểm.

---

## ❤️ 3. Health Checks Sống Còn: Liveness vs Readiness Probe

Trong Production, K8s dựa vào 2 cơ chế thăm dò (Probes) để biết app Backend của bạn có thực sự khỏe mạnh hay không:

| Loại Probe | Câu Hỏi Trả Lời | Hành Động Của K8s Khi Thất Bại |
| :--- | :--- | :--- |
| **Readiness Probe** | *"App đã khởi động xong và sẵn sàng nhận request từ khách hàng chưa?"* (ví dụ: đã kết nối xong DB/Redis chưa) | **Ngắt traffic** từ Service vào Pod đó (nhưng **không** khởi động lại Pod). Cực kỳ quan trọng để đạt Zero-Downtime! |
| **Liveness Probe** | *"App có bị treo cứng (Deadlock / Out of Memory) không?"* | **Kill và Restart** lại Pod ngay lập tức. |

---

## 📚 4. Tài Liệu Liên Quan
- [Bài 1: Giải Phẫu Bản Chất Container, Namespaces, cgroups & LXC](file:///Users/thinhnguyen/DEVELOP/BE/containers/01_container_fundamentals_lxc.md)
- [Bài 2: Kiến Trúc Docker Engine, Vòng Đời, CLI Sinh Tồn & Graceful Shutdown](file:///Users/thinhnguyen/DEVELOP/BE/containers/02_docker_engine_cli_and_debugging.md)
- [Bài 3: Giải Phẫu Dockerfile Chuyên Sâu, Layer Cache & Multi-Stage Build](file:///Users/thinhnguyen/DEVELOP/BE/containers/03_dockerfile_deep_dive_and_multistage.md)
- [Bài 4: Docker Networking, Volumes, Docker Compose & Vận Hành Production](file:///Users/thinhnguyen/DEVELOP/BE/containers/04_docker_networking_volumes_compose_prod.md)
- [CI/CD Overview & Architecture](file:///Users/thinhnguyen/DEVELOP/BE/CICD/01_cicd_overview_and_architecture.md)

#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 01.1: KIỂM CHỨNG LINUX NAMESPACES (PID, UTS, NET, MNT)"
echo "=================================================================="

CONTAINER_NAME="lab01-ns-demo"
docker rm -f $CONTAINER_NAME >/dev/null 2>&1 || true

echo "\n▶ [Bước 1] Khởi chạy 1 container Alpine nhẹ với hostname riêng 'my-secret-box'..."
docker run -d --name $CONTAINER_NAME --hostname my-secret-box alpine sleep 120 >/dev/null

echo "\n▶ [Bước 2] UTS Namespace — Kiểm tra Hostname từ BÊN TRONG container:"
docker exec $CONTAINER_NAME hostname

echo "\n▶ [Bước 3] PID Namespace — Góc nhìn BÊN TRONG container (ps aux):"
echo "(Container bị 'bịt mắt', tưởng lệnh 'sleep 120' là PID 1 tối cao của cả hệ thống!)"
docker exec $CONTAINER_NAME ps aux

echo "\n▶ [Bước 4] Góc nhìn BÊN NGOÀI Nhân Linux Host (docker top):"
echo "(Nhìn cột PID thực tế trên Host Kernel — hoàn toàn không phải là số 1!)"
docker top $CONTAINER_NAME

echo "\n▶ [Bước 5] NET Namespace — Địa chỉ IP riêng biệt bên trong container:"
docker exec $CONTAINER_NAME ip -4 addr show eth0 | grep inet

echo "\n▶ [Bước 6] Dọn dẹp container thực hành..."
docker rm -f $CONTAINER_NAME >/dev/null
echo "✅ Hoàn tất Lab 01.1!"

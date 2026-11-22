#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 01.2: KIỂM CHỨNG LINUX CGROUPS (KHÓA CỨNG 64MB RAM & 0.5 CPU)"
echo "=================================================================="

CONTAINER_NAME="lab01-cgroup-demo"
docker rm -f $CONTAINER_NAME >/dev/null 2>&1 || true

echo "\n▶ [Bước 1] Tạo container bị giới hạn cứng: RAM = 64MB, CPU = 0.5 Core..."
docker run -d --name $CONTAINER_NAME --memory="64m" --cpus="0.5" alpine sleep 120 >/dev/null

echo "\n▶ [Bước 2] Kiểm tra qua 'docker stats --no-stream':"
docker stats --no-stream $CONTAINER_NAME

echo "\n▶ [Bước 3] Đọc trực tiếp file cấu hình cgroups v2 trong nhân Linux:"
echo -n "• Giới hạn RAM (/sys/fs/cgroup/memory.max) tính bằng Bytes (64 * 1024 * 1024 = 67108864): "
docker exec $CONTAINER_NAME cat /sys/fs/cgroup/memory.max

echo -n "• Giới hạn CPU (/sys/fs/cgroup/cpu.max) (50000us / 100000us = 50% của 1 Core): "
docker exec $CONTAINER_NAME cat /sys/fs/cgroup/cpu.max

echo "\n▶ [Bước 4] Dọn dẹp container thực hành..."
docker rm -f $CONTAINER_NAME >/dev/null
echo "✅ Hoàn tất Lab 01.2!"

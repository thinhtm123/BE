#!/usr/bin/env zsh

echo "=================================================================="
echo "🧪 LAB 01.3: TÁI HIỆN LỖI TRÀN RAM -> OOM KILLER (EXIT CODE 137)"
echo "=================================================================="

CONTAINER_NAME="lab01-oom-demo"
docker rm -f $CONTAINER_NAME >/dev/null 2>&1 || true

echo "\n▶ [Bước 1] Chạy container chỉ được cấp 16MB RAM (không cho dùng Swap),"
echo "           nhưng cố tình nạp một biến chuỗi ~40MB vào RAM bằng awk/dd..."

# Chạy container giới hạn 16MB RAM và tắt swap (--memory-swap="16m")
# Bên trong dùng lệnh tạo mảng trong RAM vượt quá 16MB
docker run --name $CONTAINER_NAME --memory="16m" --memory-swap="16m" alpine \
  sh -c "awk 'BEGIN { for(i=0;i<500000;i++) a[i]=\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\" }'" || true

echo "\n▶ [Bước 2] Kiểm tra trạng thái sống/chết của Container sau khi vượt ngưỡng RAM:"
docker inspect $CONTAINER_NAME --format='• Status: {{.State.Status}}
• ExitCode: {{.State.ExitCode}} (137 = 128 + 9 SIGKILL)
• OOMKilled: {{.State.OOMKilled}} (Nhân Linux xác nhận đã bắn hạ do tràn RAM!)'

echo "\n▶ [Bước 3] Dọn dẹp container thực hành..."
docker rm -f $CONTAINER_NAME >/dev/null
echo "✅ Hoàn tất Lab 01.3!"

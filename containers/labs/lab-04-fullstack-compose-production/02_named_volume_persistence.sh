#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 04.2: KIỂM CHỨNG DỮ LIỆU BẤT TỬ VỚI NAMED VOLUME"
echo "=================================================================="

VOL_NAME="lab04-persistent-vault"
docker volume rm -f $VOL_NAME >/dev/null 2>&1 || true

echo "\n▶ [Bước 1] Tạo Named Volume '$VOL_NAME' và chạy Container Thế Hệ 1 để ghi giao dịch..."
docker run --rm --name gen1-db -v $VOL_NAME:/data alpine \
  sh -c 'echo "TX_001: User A chuyển 500.000đ cho User B (Committed!)" > /data/ledger.log'
echo "  Đã ghi dữ liệu vào /data/ledger.log và XÓA SỔ hoàn toàn Container Thế Hệ 1!"

echo "\n▶ [Bước 2] Khởi tạo Container Thế Hệ 2 mới tinh, gắn lại Volume '$VOL_NAME' và đọc dữ liệu:"
echo -n "  📜 Dữ liệu đọc được từ Container Thế Hệ 2: "
docker run --rm --name gen2-db -v $VOL_NAME:/data alpine cat /data/ledger.log

echo "\n▶ [Dọn dẹp] Xóa Named Volume thử nghiệm..."
docker volume rm $VOL_NAME >/dev/null
echo "✅ Hoàn tất Lab 04.2!"

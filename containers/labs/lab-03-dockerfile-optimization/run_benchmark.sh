#!/usr/bin/env zsh
set -e

cd "$(dirname "$0")"

echo "=================================================================="
echo "🧪 LAB 03: BENCHMARK DOCKERFILE NGÂY THƠ VS MULTI-STAGE BUILD"
echo "=================================================================="

echo "\n▶ [Bước 1] Đang build 'lab03-api:bad' (Từ Dockerfile.bad)..."
docker build -q -f Dockerfile.bad -t lab03-api:bad . >/dev/null

echo "▶ [Bước 2] Đang build 'lab03-api:good' (Từ Dockerfile.good - Multi-stage)..."
docker build -q -f Dockerfile.good -t lab03-api:good . >/dev/null

echo "\n=================================================================="
echo "📊 KẾT QUẢ SO SÁNH số 1: DUNG LƯỢNG IMAGE (IMAGE SIZE)"
echo "=================================================================="
docker images --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}" | grep -E "REPOSITORY|lab03-api"

echo "\n=================================================================="
echo "🔍 KẾT QUẢ SO SÁNH số 2: SOI 'docker history' CỦA BẢN BAD"
echo "(Chú ý: Dù đã chạy lệnh 'rm -f temp-cache.tar', Layer trên vẫn tốn nguyên 55MB!)"
echo "=================================================================="
docker history lab03-api:bad --format "table {{.CreatedBy}}\t{{.Size}}"

echo "\n=================================================================="
echo "🛡️ KẾT QUẢ SO SÁNH số 3: KIỂM TRA QUYỀN USER KHI CHẠY (ROOT VS NON-ROOT)"
echo "=================================================================="
echo -n "• Khi chạy bản BAD  : "
docker run --rm lab03-api:bad
echo -n "• Khi chạy bản GOOD : "
docker run --rm lab03-api:good

echo "\n▶ [Dọn dẹp] Xóa 2 image thử nghiệm..."
docker rmi -f lab03-api:bad lab03-api:good >/dev/null
echo "✅ Hoàn tất Lab 03!"

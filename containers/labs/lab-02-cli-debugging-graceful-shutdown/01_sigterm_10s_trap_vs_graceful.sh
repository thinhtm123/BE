#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 02.1: SO SÁNH BẪY ĐƠ TIMEOUT (SIGKILL 137) VS GRACEFUL SHUTDOWN"
echo "=================================================================="

BAD_CONTAINER="lab02-bad-stop"
GOOD_CONTAINER="lab02-good-stop"
docker rm -f $BAD_CONTAINER $GOOD_CONTAINER >/dev/null 2>&1 || true

echo "\n▶ [Kịch bản 1 - SAI CÁCH] Tiến trình PID 1 không xử lý SIGTERM:"
echo "  Khởi chạy container giả lập app bị bọc trong shell không trap SIGTERM..."
docker run -d --name $BAD_CONTAINER alpine sh -c "while true; do sleep 1; done" >/dev/null

echo "  Đang gọi 'docker stop -t 3' (Grace period 3 giây)... Hãy nhìn thời gian chờ:"
START_TIME=$(date +%s)
docker stop -t 3 $BAD_CONTAINER >/dev/null
END_TIME=$(date +%s)
echo "  ⏱️ Thời gian tắt: $((END_TIME - START_TIME)) giây (Bị treo hết sạch 3s timeout!)"
docker inspect $BAD_CONTAINER --format='  💀 ExitCode: {{.State.ExitCode}} (137 = Bị giết cưỡng bức bằng SIGKILL -9!)'

echo "\n------------------------------------------------------------------"
echo "▶ [Kịch bản 2 - CHUẨN PRODUCTION] App bắt tín hiệu SIGTERM & dùng cờ --init:"
echo "  Khởi chạy container có lắng nghe SIGTERM để đóng DB/kết nối êm đẹp..."
docker run -d --name $GOOD_CONTAINER --init alpine \
  sh -c 'trap "echo \"[Graceful] Nhận SIGTERM! Đang đóng kết nối DB...\"; exit 0" TERM; while true; do sleep 1; done' >/dev/null

echo "  Đang gọi 'docker stop -t 10'..."
START_TIME=$(date +%s)
docker stop -t 10 $GOOD_CONTAINER >/dev/null
END_TIME=$(date +%s)
echo "  ⚡ Thời gian tắt: $((END_TIME - START_TIME)) giây (Tắt tức thì không cần chờ hết 10s!)"
echo "  📜 Log của container trước khi tắt:"
docker logs $GOOD_CONTAINER | sed 's/^/     /'
docker inspect $GOOD_CONTAINER --format='  ✅ ExitCode: {{.State.ExitCode}} (Thoát êm đẹp, không bị SIGKILL!)'

docker rm -f $BAD_CONTAINER $GOOD_CONTAINER >/dev/null
echo "\n✅ Hoàn tất Lab 02.1!"

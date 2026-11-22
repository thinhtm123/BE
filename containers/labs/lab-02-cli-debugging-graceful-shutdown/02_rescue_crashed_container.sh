#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 02.2: KỸ THUẬT CỨU HỘ CONTAINER VỪA BẬT ĐÃ CHẾT (EXITED 1)"
echo "=================================================================="

CRASH_CONTAINER="lab02-crashed-api"
docker rm -f $CRASH_CONTAINER >/dev/null 2>&1 || true

echo "\n▶ [Tình huống] Một container Backend khởi chạy nhưng tạo file dump rồi crash ngay (exit 1)..."
docker run --name $CRASH_CONTAINER alpine \
  sh -c 'echo "FATAL: Missing DATABASE_URL in /etc/app-crash.dump" > /etc/app-crash.dump && echo "[ERROR] Cannot connect to DB!" >&2 && exit 1' || true

echo "\n▶ [Bước 1] Thử dùng 'docker exec' vào container đã chết (Sẽ thất bại!):"
docker exec $CRASH_CONTAINER ls 2>&1 | sed 's/^/  ❌ /' || true

echo "\n▶ [Bước 2] Khám nghiệm 1 — Kiểm tra ExitCode và đọc 'docker logs':"
docker inspect $CRASH_CONTAINER --format='  • Status: {{.State.Status}} | ExitCode: {{.State.ExitCode}}'
echo "  • Nội dung docker logs:"
docker logs $CRASH_CONTAINER 2>&1 | sed 's/^/    /'

echo "\n▶ [Bước 3] Khám nghiệm 2 — Dùng 'docker diff' xem container đã sửa/tạo file nào trước khi chết:"
echo "  (A = Added, C = Changed, D = Deleted)"
docker diff $CRASH_CONTAINER | sed 's/^/    /'

echo "\n▶ [Bước 4] Khám nghiệm 3 — Dùng 'docker cp' rút file '/etc/app-crash.dump' từ XÁC container ra máy Host:"
docker cp $CRASH_CONTAINER:/etc/app-crash.dump ./recovered-crash.dump
echo -n "  • Nội dung file rút ra được: "
cat ./recovered-crash.dump
rm -f ./recovered-crash.dump

docker rm -f $CRASH_CONTAINER >/dev/null
echo "\n✅ Hoàn tất Lab 02.2!"

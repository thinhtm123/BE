#!/usr/bin/env zsh
set -e

echo "=================================================================="
echo "🧪 LAB 04.1: DEFAULT BRIDGE VS USER-DEFINED BRIDGE DNS & HOST.DOCKER.INTERNAL"
echo "=================================================================="

NET_NAME="lab04-custom-net"
docker rm -f lab04-redis-default lab04-redis-custom >/dev/null 2>&1 || true
docker network rm $NET_NAME >/dev/null 2>&1 || true

echo "\n▶ [Thử nghiệm 1] Trên mạng 'bridge' MẶC ĐỊNH (Không có Embedded DNS):"
docker run -d --name lab04-redis-default alpine sleep 60 >/dev/null
echo "  Thử ping theo tên container 'lab04-redis-default' từ một container khác cùng mạng mặc định:"
docker run --rm alpine ping -c 1 lab04-redis-default 2>&1 | sed 's/^/  ❌ /' || true

echo "\n▶ [Thử nghiệm 2] Tạo mạng USER-DEFINED BRIDGE '$NET_NAME' (Có Embedded DNS 127.0.0.11):"
docker network create $NET_NAME >/dev/null
docker run -d --name lab04-redis-custom --network $NET_NAME alpine sleep 60 >/dev/null
echo "  Thử ping theo tên container 'lab04-redis-custom' trong mạng '$NET_NAME':"
docker run --rm --network $NET_NAME alpine ping -c 1 lab04-redis-custom | grep -E "PING|bytes from" | sed 's/^/  ✅ /'

echo "\n▶ [Thử nghiệm 3] Từ BÊN TRONG Container kết nối ngược ra máy Mac (host.docker.internal:5433):"
echo "  Kiểm tra kết nối TCP từ trong Container ra cổng 5433 của máy Mac (container postgres-learn):"
docker run --rm alpine sh -c "nc -zv host.docker.internal 5433" 2>&1 | sed 's/^/  ✅ /'

echo "\n▶ [Dọn dẹp] Xóa container và mạng thử nghiệm..."
docker rm -f lab04-redis-default lab04-redis-custom >/dev/null
docker network rm $NET_NAME >/dev/null
echo "✅ Hoàn tất Lab 04.1!"

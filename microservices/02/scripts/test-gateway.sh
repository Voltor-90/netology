#!/usr/bin/env bash
set -euo pipefail

CDIR="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT=netology-microservices-02
BASE=http://localhost

cd "$CDIR"

echo "=== Запуск стенда (повторный запуск безопасен) ==="
docker compose -p "$PROJECT" up -d --build >/dev/null 2>&1
sleep 3

echo
echo "=== Контейнеры ==="
docker compose -p "$PROJECT" ps --format 'table {{.Name}}\t{{.Status}}'

echo
echo "=== Получение токена (bob / qwe123) ==="
TOKEN=$(curl -s -X POST -H 'Content-Type: application/json' \
  -d '{"login":"bob","password":"qwe123"}' "$BASE/token")
echo "token: $TOKEN"
[ -n "$TOKEN" ]

echo
NEWUSER="alice_$(date +%s)"
echo "=== Регистрация нового пользователя $NEWUSER ==="
curl -s -w ' -> HTTP %{http_code}\n' -X POST -H 'Content-Type: application/json' \
  -d "{\"login\":\"$NEWUSER\",\"password\":\"secret\"}" "$BASE/register"

echo
echo "=== GET /user с токеном ==="
curl -s -w ' -> HTTP %{http_code}\n' -H "Authorization: Bearer $TOKEN" "$BASE/user"

echo
echo "=== GET /user без токена ==="
curl -s -w ' -> HTTP %{http_code}\n' "$BASE/user"

echo
echo "=== GET /user с неверным токеном ==="
curl -s -w ' -> HTTP %{http_code}\n' -H 'Authorization: Bearer badtoken' "$BASE/user"

echo
echo "=== Загрузка картинки POST /upload ==="
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT
printf '%s' 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==' | base64 -d > "$TMPDIR/test.png"
UPLOAD=$(curl -s -w '\n%{http_code}' -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: octet/stream' \
  --data-binary @"$TMPDIR/test.png" "$BASE/upload")
echo "$UPLOAD"
FN=$(printf '%s' "$UPLOAD" | head -1 | sed 's/.*"filename":"\([^"]*\)".*/\1/')
echo "filename: $FN"

echo
echo "=== Загрузка не-картинки (ожидается 400) ==="
echo "not an image" > "$TMPDIR/notimage.txt"
curl -s -w ' -> HTTP %{http_code}\n' -X POST \
  -H "Authorization: Bearer $TOKEN" \
  -H 'Content-Type: octet/stream' \
  --data-binary @"$TMPDIR/notimage.txt" "$BASE/upload"

echo
echo "=== GET /images/$FN без токена (ожидается 401) ==="
curl -s -w ' -> HTTP %{http_code}\n' "$BASE/images/$FN"

echo
echo "=== GET /images/$FN с токеном ==="
curl -s -o "$TMPDIR/downloaded.png" -w 'HTTP %{http_code}, %{size_download} bytes\n' \
  -H "Authorization: Bearer $TOKEN" "$BASE/images/$FN"
if cmp -s "$TMPDIR/downloaded.png" "$TMPDIR/test.png"; then
  echo "скачанный файл совпадает с загруженным"
else
  echo "ОШИБКА: скачанный файл отличается"
  exit 1
fi

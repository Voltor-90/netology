#!/usr/bin/env bash
set -euo pipefail

PROJECT=netology-microservices-02

echo "=== Создание бакета (логи createbuckets) ==="
docker logs "$PROJECT-createbuckets-1" 2>&1 || true

echo
echo "=== Объекты в бакете images ==="
docker compose -p "$PROJECT" exec -T storage sh -c \
  'mc alias set s http://localhost:9000 storage qwerty123456 >/dev/null && mc ls --recursive s/images'

#!/usr/bin/env bash
# Собирает кластер из уже запущенных контейнеров (docker compose up -d):
#   1. три мастера — vm1-a (Shard 1), vm2-a (Shard 2), vm3-a (Shard 3)
#   2. три реплики — vm1-b (Replica 2 для Shard 2), vm2-b (Replica 3 для Shard 3),
#      vm3-b (Replica 1 для Shard 1)
# Скрипт идемпотентен только для пустого кластера: запускать один раз.
set -euo pipefail

PROJECT="${PROJECT:-netology-microservices-04-redis-cluster}"

cli() {
  local node="$1"; shift
  docker exec "${PROJECT}-${node}-1" redis-cli "$@"
}

master_id() {
  cli "$1" cluster myid | tr -d '"'
}

echo "==> Создаю кластер из трёх мастеров"
cli vm1-a --cluster create vm1-a:6379 vm2-a:6379 vm3-a:6379 --cluster-replicas 0 --cluster-yes

echo "==> Добавляю реплики"
# vm1-b — Replica 2 для Shard 2 (мастер vm2-a)
cli vm1-b --cluster add-node vm1-b:6379 vm1-a:6379 --cluster-slave --cluster-master-id "$(master_id vm2-a)"
# vm2-b — Replica 3 для Shard 3 (мастер vm3-a)
cli vm2-b --cluster add-node vm2-b:6379 vm1-a:6379 --cluster-slave --cluster-master-id "$(master_id vm3-a)"
# vm3-b — Replica 1 для Shard 1 (мастер vm1-a)
cli vm3-b --cluster add-node vm3-b:6379 vm1-a:6379 --cluster-slave --cluster-master-id "$(master_id vm1-a)"

echo "==> Проверка"
cli vm1-a --cluster check vm1-a:6379

#!/usr/bin/env bash
# Настраивает шаблон индексов logstash-* и ILM-политику:
# первичные шарды создаются на горячей ноде (data_hot), через 1 минуту
# индекс переносится на тёплую ноду (data_warm).
set -euo pipefail

for _ in $(seq 1 60); do
  if curl -fsS http://127.0.0.1:9200/_cluster/health >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

# Чтобы ILM срабатывала быстрее стандартных 10 минут.
curl -fsS -X PUT http://127.0.0.1:9200/_cluster/settings \
  -H 'Content-Type: application/json' \
  -d '{"persistent":{"indices.lifecycle.poll_interval":"10s"}}' >/dev/null

curl -fsS -X PUT http://127.0.0.1:9200/_ilm/policy/logstash-tiered-policy \
  -H 'Content-Type: application/json' \
  -d '{
    "policy": {
      "phases": {
        "hot": {
          "min_age": "0ms",
          "actions": {}
        },
        "warm": {
          "min_age": "1m",
          "actions": {
            "allocate": {
              "include": {"_tier_preference": "data_warm"}
            },
            "set_priority": {"priority": 50}
          }
        }
      }
    }
  }' >/dev/null

curl -fsS -X PUT http://127.0.0.1:9200/_index_template/logstash-tiered \
  -H 'Content-Type: application/json' \
  -d '{
    "index_patterns": ["logstash-*"],
    "priority": 200,
    "template": {
      "settings": {
        "number_of_shards": 1,
        "number_of_replicas": 0,
        "index.routing.allocation.include._tier_preference": "data_hot",
        "index.lifecycle.name": "logstash-tiered-policy"
      }
    }
  }' >/dev/null

echo "ILM-политика и шаблон индексов созданы."

# Elastic Stack — сбор логов Docker

## Запуск стенда

Перед первым запуском Elasticsearch нужно увеличить лимит виртуальных областей памяти:

```bash
sudo sysctl -w vm.max_map_count=262144
echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-elasticsearch.conf
```

Запуск контейнеров и настройка шаблона индексов с ILM-политикой:

```bash
cd /media/sf_/netology/monitoring/04
docker compose -p netology-monitoring-04 up -d
./setup/create-template.sh
```

Kibana: <http://127.0.0.1:5601>. Elasticsearch: <http://127.0.0.1:9200>. Logstash принимает JSON по TCP на `127.0.0.1:5044` и события Beats от Filebeat на `127.0.0.1:5045`. Все порты опубликованы только на loopback.

## Задание 1 — стек Elasticsearch, Logstash, Kibana и Filebeat

В стеке пять контейнеров:

- `elk-es-hot` — Elasticsearch с ролями `master`, `data_hot`, `data_content`, `ingest`;
- `elk-es-warm` — Elasticsearch с ролью `data_warm`, входит в тот же кластер `netology-elk`;
- `elk-logstash` — Logstash;
- `elk-kibana` — Kibana;
- `elk-filebeat` — Filebeat.

Logstash принимает JSON-сообщения по TCP на порту 5044 (`codec => json_lines`) и события Beats от Filebeat на порту 5045. Docker-логи Filebeat читает через input `container` из `/var/lib/docker/containers/*/*.log`, добавляет метаданные контейнеров через `add_docker_metadata` и отправляет их в Logstash. События от Filebeat попадают в индекс `logstash-docker-YYYY.MM.dd`, JSON-сообщения по TCP — в `logstash-json-YYYY.MM.dd`.

Шаблон `logstash-tiered` и ILM-политика `logstash-tiered-policy` создаются скриптом [`setup/create-template.sh`](setup/create-template.sh). Индекс создаётся на горячей ноде, через минуту политика переносит его на тёплую ноду. Проверка кластера после запуска:

```
$ curl -s http://127.0.0.1:9200/_cat/nodes?v
ip         heap.percent ram.percent cpu load_1m load_5m load_15m node.role master name
172.19.0.5           27          99  67    2.46    1.01     0.64 w         -      es-warm
172.19.0.2           54          98  73    2.46    1.01     0.64 hims      *      es-hot

$ curl -s 'http://127.0.0.1:9200/_cat/indices/logstash-*?v'
health status index                      pri rep docs.count store.size
green  open   logstash-docker-2026.12.22   1   0      11873      3.6mb
green  open   logstash-json-2026.12.22     1   0          2     15.3kb

$ curl -s 'http://127.0.0.1:9200/_cat/shards/logstash-*?v'
index                      shard prirep state   docs   store ip         node
logstash-docker-2026.12.22 0     p      STARTED 11873  3.6mb 172.19.0.5 es-warm
logstash-json-2026.12.22   0     p      STARTED     2 15.3kb 172.19.0.5 es-warm
```

Скриншот `docker ps` через несколько минут после старта:

![docker ps](screenshots/01-docker-ps.png)

## Задание 2 — index patterns и Discover

В Kibana созданы два index-pattern:

- `logstash-docker-*` — логи docker-контейнеров из Filebeat (назначен по умолчанию);
- `logstash-json-*` — JSON-сообщения, отправленные в Logstash по TCP.

![Index patterns в Kibana](screenshots/02-kibana-index-patterns.png)

В Discover видны события из `logstash-docker-*`: сообщения контейнеров, поля metadata (имя контейнера, образ, compose-проект) и разобранное поле `container_log`.

![Discover с docker-логами](screenshots/03-kibana-discover.png)

Для проверки TCP-входа в Logstash отправлено тестовое JSON-сообщение:

```bash
printf '{"event":"tcp_json_test","source":"netology-monitoring-04","message":"проверка приёма JSON по TCP"}\n' | nc 127.0.0.1 5044
```

В Discover по pattern `logstash-json-*` находятся два тестовых события с полями `event`, `message`, `source`. Поиск: `event:tcp_json_test`.

![Discover с JSON-событиями из Logstash](screenshots/04-kibana-discover-json.png)

## Файлы конфигурации

- [`docker-compose.yml`](docker-compose.yml) — Elasticsearch (hot и warm), Logstash, Kibana и Filebeat.
- [`logstash/pipeline/logstash.conf`](logstash/pipeline/logstash.conf) — приём TCP JSON и Beats, маршрутизация в индексы.
- [`logstash/config/logstash.yml`](logstash/config/logstash.yml) — настройки Logstash.
- [`filebeat/filebeat.yml`](filebeat/filebeat.yml) — сбор логов контейнеров и отправка в Logstash.
- [`setup/create-template.sh`](setup/create-template.sh) — шаблон индексов и ILM-политика hot → warm.

Остановить контейнеры, сохранив данные в volumes:

```bash
docker compose -p netology-monitoring-04 down
```

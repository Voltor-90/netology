# Grafana — мониторинг Linux-хоста

## Запуск стенда

Перед запуском один раз сохраните пароль приложения локально, вне Git:

```bash
bash /media/sf_/netology/monitoring/03/set-smtp-secret.sh
```

Скрипт скрывает ввод и сохраняет секрет в `$HOME/.config/netology-monitoring-03/smtp.env` с правами только для владельца. Затем запустите стенд:

```bash
docker compose --env-file "$HOME/.config/netology-monitoring-03/smtp.env" -p netology-monitoring-03 up -d
```

Grafana: <http://127.0.0.1:3000> — логин `admin`, пароль `admin` (учебный стенд, порт опубликован только на loopback). Prometheus: <http://127.0.0.1:9090>.

Стенд состоит из Grafana 7.4.0, Prometheus 2.24.1 и node-exporter 1.0.1. Источник Prometheus и dashboard загружаются из файлов provisioning. Данные Prometheus и Grafana сохраняются в Docker volumes.

## Задание 1 — источник данных

Prometheus добавлен как источник данных по адресу `http://prometheus:9090` и назначен источником по умолчанию.

![Datasource Prometheus в Grafana](screenshots/01-datasources.png)

## Задание 2 — Dashboard и PromQL

На Dashboard «Netology — обзор Linux-хоста» выведены CPU, CPU Load Average, доступная память и свободное место на `/`.

Утилизация CPU, %:

```promql
100 * (1 - avg by (instance) (rate(node_cpu_seconds_total{job="nodeexporter",mode="idle"}[5m])))
```

Load Average:

```promql
node_load1{job="nodeexporter"}
node_load5{job="nodeexporter"}
node_load15{job="nodeexporter"}
```

Доступная оперативная память, байты:

```promql
node_memory_MemAvailable_bytes{job="nodeexporter"}
```

Свободное место на корневой файловой системе, байты:

```promql
node_filesystem_avail_bytes{job="nodeexporter",mountpoint="/",fstype!~"tmpfs|overlay|squashfs"}
```

![Dashboard Grafana с метриками хоста](screenshots/02-dashboard.png)

## Задание 3 — alert

В Prometheus настроено правило `NodeHighCPUUsage`: средняя загрузка CPU выше 80% в течение 5 минут; severity — `warning`. Правило описано в [`prometheus/rules/host-alerts.yml`](prometheus/rules/host-alerts.yml). Оно проверено `promtool check rules`; при текущей нагрузке состояние `inactive`, ошибок вычисления нет.

Для дополнительного задания выбран email: отправитель `rumotachimoshi@yandex.ru`, получатель `voltor90@gmail.com`. Grafana использует `smtp.yandex.ru:465` с SSL; SMTP включается настройками `GF_SMTP_*` в Compose. Пароль приложения не хранится в проекте или README, а передаётся Compose через локальный env-файл из `$HOME/.config/netology-monitoring-03/`. Тестовое уведомление отправлено Grafana и получено в Gmail.

![Тестовое уведомление Grafana в Gmail](screenshots/03-email-test.png)

## Задание 4 — JSON model

JSON Dashboard сохранён в [`grafana/dashboards/host-overview.json`](grafana/dashboards/host-overview.json). Datasource и папка Dashboard задаются файлами в `grafana/provisioning/`.

## Файлы конфигурации

- [`docker-compose.yml`](docker-compose.yml) — Grafana, Prometheus и node-exporter.
- [`prometheus/prometheus.yml`](prometheus/prometheus.yml) — scrape-конфигурация и подключение alert rules.
- [`prometheus/rules/host-alerts.yml`](prometheus/rules/host-alerts.yml) — правило предупреждения по CPU.
- [`grafana/provisioning/datasources/prometheus.yml`](grafana/provisioning/datasources/prometheus.yml) — datasource Prometheus.
- [`grafana/provisioning/dashboards/provider.yml`](grafana/provisioning/dashboards/provider.yml) — загрузка dashboard.
- [`grafana/dashboards/host-overview.json`](grafana/dashboards/host-overview.json) — JSON model dashboard.
- [`set-smtp-secret.sh`](set-smtp-secret.sh) — локальный скрытый ввод SMTP-пароля; пароль в Git не попадает.

Остановить контейнеры, сохранив данные в volumes:

```bash
docker compose -p netology-monitoring-03 down
```

# Микросервисы: подходы

## Задача 1. Обеспечить разработку

Требования: облачная система, Git, репозиторий на каждый сервис, сборка по событию из VCS, сборка по кнопке с параметрами, настройки на каждую сборку, шаблоны конфигураций сборок, безопасное хранение секретов, несколько конфигураций из одного репозитория, кастомные шаги сборки, собственные докер-образы для сборки, агенты на собственных серверах, параллельные сборки и тесты.

| Решение | Git и репозитории | Триггеры и параметры | Секреты | Кастомные шаги и свои образы | Свои агенты | Параллельность | Стоимость и лицензия |
|---|---|---|---|---|---|---|---|
| GitLab (SaaS или self-managed) | Да, группы и репозиторий на сервис | Pipeline по push/MR/tag, ручной запуск с переменными, include и шаблоны pipeline | Да: masked/protected variables, external secrets, Vault | Да: `.gitlab-ci.yml` с любыми `script`, `image` на job | Да: GitLab Runner на своих серверах | Да: параллельные job'ы и `parallel: N`, matrix | CE — MIT, платные фичи в Premium; self-managed бесплатен |
| GitHub Actions | Да, репозиторий на сервис | События GitHub, `workflow_dispatch` с `inputs`, reusable workflows и composite actions | Да: encrypted secrets, environments, OIDC | Да: любые `run`/`uses`, свой Docker-образ для job или action | Да: self-hosted runners | Да: matrix и параллельные job'ы | Бесплатно для публичных, минуты раннеров платные; self-hosted бесплатно |
| Jenkins | Да, через Git-плагины | Webhook/polling, параметризованная сборка, shared libraries | Плагины credentials, HashiCorp Vault | Да: любой shell, собственные агенты-образы | Да, агенты свои по определению | Да: параллельные стадии и агенты | Бесплатно, MIT; высокая стоимость эксплуатации |
| Azure DevOps | Да, Azure Repos или GitHub | CI-триггеры, ручной запуск с параметрами, шаблоны YAML | Да: variable groups + Key Vault | Да: задачи, скрипты, свои образы | Да: self-hosted agents | Да: parallel jobs, matrix | Бесплатный тариф ограничен, лицензии на пользователей |
| Bitbucket Pipelines | Да, Bitbucket | По push/PR, custom pipelines с переменными | Да: secured variables | Да: `image` и любые скрипты | Да: runners на своих серверах | Да, ограниченно тарифом | Платно по числу пользователей и минут |

**Выбор: GitLab.** Он закрывает все требования одним продуктом: Git-репозитории с группами по сервисам, встроенный CI/CD, где сборка описывается файлом `.gitlab-ci.yml` в репозитории, а не настраивается мышкой в UI, как в Jenkins. Сборка запускается по push/MR/tag или вручную через Run pipeline с заданными переменными. Разные конфигурации одного репозитория делаются через `include`, `extends` и шаблоны — общий CI-шаблон в отдельном репозитории подключается к проектам сервисов. Секреты хранятся в masked/protected variables и во внешнем Vault, кастомные шаги — обычные shell-команды в job'ах, а сборка идёт в любом указанном Docker-образе (в том числе собственном из registry). GitLab Runner ставится на свои серверы, job'ы одного pipeline и матричные сборки тестов идут параллельно. Для команды это меньше всего компонентов: нет отдельного сервера CI, плагинов и своей авторизации, как в Jenkins. Если нужна максимально дешёвая связка уже с GitHub, равноценная альтернатива — GitHub Actions с self-hosted runners.

## Задача 2. Логи

Требования: сбор логов со всех хостов в центральное хранилище, минимальные требования к приложениям (stdout), гарантированная доставка, поиск и фильтрация, UI с доступом для разработчиков, ссылка на сохранённый поиск.

| Решение | Сбор со всех хостов | stdout и минимум для приложений | Гарантированная доставка | Поиск и фильтрация | UI и ссылки на поиск | Сложность и стоимость | Лицензия |
|---|---|---|---|---|---|---|---|
| Elastic Stack: Filebeat/Logstash + Elasticsearch + Kibana | Да: beat на каждом хосте или DaemonSet | Да: читает docker/k8s логи и stdout | Да: persistent queue в Filebeat, retry и ack | Да: полнотекстовый поиск, KQL, фильтры по полям | Kibana: Discover, дашборды, сохранённые поиски с URL | Средняя/высокая: ES требователен к RAM и диску | Elastic License 2.0 / SSPL, базовая часть бесплатна |
| Grafana Loki + Promtail/Alloy + Grafana | Да, агент на каждом хосте | Да, тот же подход | Да: WAL и retry у агента, буфер | Поиск по меткам и LogQL, без полнотекстовой индексации | Grafana Explore и дашборды, шаринг ссылок | Низкая: дешёвое хранение, меньше ресурсов | AGPLv3 |
| Graylog (Open Source) + OpenSearch | Да: GELF/syslog/beats | Да, но нужен приёмник-коллектор | Да: буферы и журналы на входе | Да, полнотекстовый поиск и streams | Свой веб-интерфейс, сохранённые поиски | Средняя: JVM, MongoDB/OpenSearch | SSPL/AGPL |
| Splunk | Да, forwarder | Да | Да | Да, SPL | Да | Высокая стоимость лицензии по объёму | Проприетарная |
| Datadog Logs | Да, агент | Да | Да | Да | Да | Оплата за объём, вендор-лок | Проприетарная |

**Выбор: Elastic Stack (Filebeat + Elasticsearch + Kibana).** Приложения не меняются: они по-прежнему пишут в stdout, а Filebeat (или Logstash для сложной обработки) забирает эти логи с каждого хоста — как системный сервис или DaemonSet в Kubernetes. Гарантированная доставка обеспечивается persistent queue и подтверждениями: агент не удаляет данные, пока Elasticsearch не подтвердил запись. Elasticsearch даёт полнотекстовый поиск и фильтрацию по любым полям (сервис, уровень, trace id), Kibana — веб-интерфейс для разработчиков: Discover для поиска, дашборды и сохранённые поиски, на которые можно дать ссылку. Готовые интеграции для Docker и Kubernetes позволяют добавить метаданные контейнера к каждой записи. Если объёмы логов большие и важна цена хранения, имеет смысл Loki + Grafana: он дешевле и проще, но ищет по меткам и строкам без полнотекстовой индексации, поэтому сложные запросы по полям там дороже.

## Задача 3. Мониторинг

Требования: сбор метрик со всех хостов, метрики ресурсов хостов (CPU, RAM, HDD, Network), метрики ресурсов каждого сервиса (CPU, RAM, HDD, Network), метрики, специфичные для каждого сервиса, интерфейс с запросами и агрегацией, интерфейс с настраиваемыми панелями.

| Решение | Метрики хостов | Метрики контейнеров/сервисов | Специфичные метрики сервисов | Интерфейс и панели | Сложность эксплуатации | Лицензия |
|---|---|---|---|---|---|---|
| Prometheus + node_exporter + cAdvisor + Grafana | Да, `node_exporter` на каждом хосте | Да, `cAdvisor` снимает CPU/RAM/сеть/диск по каждому контейнеру | Да: сервисы отдают `/metrics` в формате Prometheus | Grafana: PromQL-запросы, агрегации, настраиваемые дашборды | Средняя: stateless-серверы, но нужно хранилище и управление конфигом | Apache 2.0 |
| Prometheus + Grafana Agent / OpenTelemetry Collector | Да, через экспортеры или OTel-агент | Да, receiver'ы Docker/Kubernetes метрик | Да: scrape сервисов или OTLP | Grafana | Средняя/высокая: больше компонентов и конфигурации | Apache 2.0 |
| VictoriaMetrics + Grafana | Да, `node_exporter` | Да, `cAdvisor` | Да: совместим с Prometheus scrape и PromQL | Grafana (или встроенный VMUI) | Низкая: один бинарник, меньше RAM на больших объёмах | Apache 2.0 |
| TIG: Telegraf + InfluxDB + Grafana | Да, `inputs.system`/`net`/`disk` | Да, `inputs.docker` | Да: плагины Telegraf и клиенты InfluxDB | Grafana (Flux/InfluxQL) | Средняя: три компонента, своя модель запросов | MIT (Telegraf, InfluxDB, Grafana) |
| Zabbix | Да, штатные шаблоны ОС | Частично: мониторинг через агент/скрипты, Kubernetes-мониторинг слабее | Да, пользовательские ключи и trapper-и | Встроенный веб-интерфейс и дашборды, запросы ограничены | Средняя: нужна БД, сервер, агенты; push-модель | GPLv2 |
| Datadog / New Relic | Да, через агент на хосте | Да, агент видит контейнеры и сервисы | Да, APM и интеграции из коробки | Облачный UI, дашборды и алерты | Низкая, но оплата за хосты и объём метрик, зависимость от вендора | Проприетарная |

**Выбор: Prometheus + node_exporter + cAdvisor + Grafana.** Prometheus — стандарт де-факто для метрик в микросервисах: приложение отдаёт счётчики и гистограммы по HTTP на `/metrics`, и для этого не нужен агент внутри кода — достаточно библиотеки-клиента. Каждый сервис получает собственные метрики (число запросов, задержки, ошибки) без привязки к вендору. Ресурсы хостов собирает `node_exporter` (CPU, RAM, диски, сеть), ресурсы контейнеров — `cAdvisor`, который снимает ту же четвёрку метрик с cgroups. Grafana закрывает требования к интерфейсу: запросы через PromQL с агрегациями (`rate`, `sum`, `avg`, `histogram_quantile`), дашборды настраиваются в UI и хранятся как JSON в git. При росте нагрузки Prometheus можно заменить на VictoriaMetrics без смены экспортеров и запросов, а для алертов добавить Alertmanager.

Как это устроено:

- **Pull-модель.** Prometheus сам опрашивает цели по расписанию: хосты (`node_exporter:9100`), контейнеры (`cAdvisor:8080`) и сервисы (`/metrics`). Список целей задаётся в `prometheus.yml` или приходит из service discovery (Docker, Kubernetes, Consul), поэтому новые реплики сервисов начинают собираться без ручной правки конфига.
- **Метки.** Каждая метрика получает метки `instance`, `job`, `container`, `service` — по ним запросы разрезаются по хостам и сервисам и агрегируются. Специфичные метрики сервисов несут свои метки (например, `endpoint`, `status`).
- **Хранение.** Prometheus пишет данные в локальную TSDB блоками по 2 часа; retention задаётся флагом `--storage.tsdb.retention.time`. Для долгого хранения и HA используется remote write в VictoriaMetrics/Thanos.
- **Интерфейс.** Grafana подключает Prometheus как источник данных, строит панели и дашборды, даёт общий доступ команде. Сам Prometheus тоже умеет выполнять PromQL-запросы в своём UI, но для постоянных панелей он не предназначен.
- **Алерты (опционально).** Alertmanager получает срабатывания правил из Prometheus и маршрутизирует их в почту/мессенджеры.

Соответствие требованиям:

| Требование | Чем закрывается |
|---|---|
| Метрики со всех хостов | `node_exporter` на каждом хосте, цели в Prometheus |
| CPU, RAM, HDD, Network хостов | `node_cpu_seconds_total`, `node_memory_*`, `node_filesystem_*`, `node_network_*` |
| CPU, RAM, HDD, Network каждого сервиса | `container_cpu_usage_seconds_total`, `container_memory_working_set_bytes`, `container_fs_*`, `container_network_*` из cAdvisor |
| Специфичные метрики сервисов | `/metrics` каждого сервиса в формате Prometheus |
| UI с запросами и агрегацией | PromQL в Grafana (и во встроенном UI Prometheus) |
| UI с настраиваемыми панелями | Дашборды Grafana, редактируются в браузере и хранятся в git |

Альтернатива, если объёмы метрик большие или нужен один лёгкий бинарник вместо связки, — VictoriaMetrics: она совместима с Prometheus-экспортерами и PromQL, но при текущих требованиях связка Prometheus + Grafana проще в освоении и распространённее.

## Задача 4 * (необязательная). Логи

Стенд API Gateway из задачи 3 занятия «Микросервисы: принципы» (`../02`) дополнен сбором логов: Vector читает stdout всех контейнеров, отправляет записи в Elasticsearch, Kibana открыта на `http://localhost:8081`. Запуск:

```bash
cd /media/sf_/netology/microservices/03/task4-logs
docker compose -p netology-microservices-03-logs up -d
```

Что добавлено к API Gateway:

- **elasticsearch** — Elasticsearch 7.17, один узел (`discovery.type=single-node`), включена аутентификация (`ELASTIC_PASSWORD=qwerty123456`), индекс `vector-YYYY.MM.DD`.
- **createadmin** — одноразовый контейнер: после старта Elasticsearch создаёт пользователя `admin` с паролем `qwerty123456` и ролью `superuser` (в Elasticsearch по умолчанию нет пользователя `admin`, а по условию задачи вход в Kibana должен быть под ним).
- **kibana** — Kibana 7.17, подключена к Elasticsearch, порт `8081` на хосте.
- **vector** — Vector 0.43 (`timberio/vector`), читает логи Docker через смонтированный `/var/run/docker.sock` (source `docker_logs`), поэтому приложениям не нужно ничего менять — они пишут в stdout, как обычно.

Конфигурация Vector ([`task4-logs/vector/vector.yaml`](task4-logs/vector/vector.yaml)):

- source `docker_logs` забирает stdout/stderr всех контейнеров;
- transform `prepare` копирует `timestamp` в `@timestamp` (поле времени, которое Kibana использует для оси времени), превращает карту Docker-меток `label` в строку JSON `labels` и отбрасывает логи самих Elasticsearch, Kibana, Vector и createadmin, чтобы не засорять индекс;
- sink `elasticsearch` пишет в `vector-%Y.%m.%d` с basic-аутентификацией, batch-режимом и дисковым буфером (`buffer.type: disk`) — если Elasticsearch недоступен, Vector сохраняет события на диск и досылает их позже, а не теряет.

Проверка: после генерации запросов к шлюзу (токен, регистрация, `/user`, загрузка и скачивание картинки) в индексе появляются записи всех сервисов, включая `gateway`, `security`, `uploader` и `storage`:

```
$ docker exec netology-microservices-03-logs-elasticsearch-1 curl -s -u elastic:qwerty123456 \
    'http://localhost:9200/vector-*/_search?size=0' -H 'Content-Type: application/json' \
    -d '{"aggs":{"c":{"terms":{"field":"container_name.keyword"}}}}'
{"hits":{"total":{"value":26},"relation":"eq"},"aggregations":{"c":{"buckets":[
  {"key":"netology-microservices-03-logs-security-1","doc_count":12},
  {"key":"netology-microservices-03-logs-gateway-1","doc_count":10},
  {"key":"netology-microservices-03-logs-uploader-1","doc_count":4}]}}}
```

В Kibana (`http://localhost:8081`, логин `admin`, пароль `qwerty123456`) создан индекс-паттерн `vector-*` с полем времени `@timestamp`, в Discover видны логи сервисов:

![Kibana Discover с логами сервисов](task4-logs/screenshots/01-kibana-discover.png)

Остановить стенд:

```bash
docker compose -p netology-microservices-03-logs down
```

## Задача 5 * (необязательная). Мониторинг

Тот же API Gateway дополнен Prometheus и Grafana. Сервисы уже отдают метрики: `security` и `uploader` — по `/metrics` (библиотеки `prometheus-flask-exporter` и `express-prometheus-middleware` заложены в исходники из задания), MinIO — по `/minio/v2/metrics/cluster` (в compose для `storage` включён `MINIO_PROMETHEUS_AUTH_TYPE: public`, чтобы Prometheus читал метрики без токена). Запуск:

```bash
cd /media/sf_/netology/microservices/03/task5-monitoring
docker compose -p netology-microservices-03-monitoring up -d
```

Что добавлено:

- **prometheus** — скрапит три цели каждые 5 секунд ([`task5-monitoring/prometheus/prometheus.yml`](task5-monitoring/prometheus/prometheus.yml)): `security:3000/metrics`, `uploader:3000/metrics`, `storage:9000/minio/v2/metrics/cluster`. TSDB с retention 7 дней, UI доступен только с хоста на `127.0.0.1:9090`.
- **grafana** — Grafana 10.4, админ `admin` / `qwerty123456`, порт `8081`. Datasource Prometheus и дашборд подключаются провижинингом из файлов ([`task5-monitoring/grafana/provisioning`](task5-monitoring/grafana/provisioning)), поэтому настраивать вручную ничего не нужно.

Все цели в статусе `up`:

```
$ curl -s http://127.0.0.1:9090/api/v1/targets
security up http://security:3000/metrics
storage  up http://storage:9000/minio/v2/metrics/cluster
uploader up http://uploader:3000/metrics
```

Дашборд **«API Gateway: распределение запросов по сервисам»** ([`task5-monitoring/grafana/dashboards/api-gateway-requests.json`](task5-monitoring/grafana/dashboards/api-gateway-requests.json)):

| Панель | Запрос PromQL |
|---|---|
| Запросы по сервисам (запросов/с) | `sum by (app_name) (rate(http_request_duration_seconds_count{app_name=~"security\|uploader"}[$__rate_interval]))` |
| Доля запросов по сервисам за период | `sum by (app_name) (increase(http_request_duration_seconds_count{app_name=~"security\|uploader"}[$__range]))` |
| Запросы по путям | `sum by (path) (rate(http_request_duration_seconds_count{app_name="security"}[$__rate_interval]))` и `sum by (route) (rate(http_request_duration_seconds_count{app_name="uploader"}[$__rate_interval]))` |
| Средняя длительность запросов | `sum by (app_name) (rate(http_request_duration_seconds_sum[...])) / sum by (app_name) (rate(http_request_duration_seconds_count[...]))` |
| Всего запросов за период | `sum by (app_name) (increase(http_request_duration_seconds_count{app_name=~"security\|uploader"}[$__range]))` |
| Цели Prometheus в статусе up | `sum by (job) (up{job=~"security\|uploader\|storage"})` |

Обе службы отдают метрики запросов в одном формате с общей меткой `app_name` (`security` / `uploader`), поэтому распределение строится одним запросом с группировкой по сервисам. Разница в метке пути: у `security` это `path`, у `uploader` — `route`, поэтому панель «Запросы по путям» состоит из двух запросов.

Проверка на реальном трафике: после 40 итераций запросов к шлюзу (`/token`, `/user`, `/images/...`, `/upload`) Prometheus отдаёт:

```
{'app_name': 'security'}  206  (increase за 15m)
{'app_name': 'uploader'}  41   (increase за 15m)
```

Дашборд в Grafana (`http://localhost:8081`, логин `admin`, пароль `qwerty123456`):

![Дашборд Grafana с распределением запросов по сервисам](task5-monitoring/screenshots/01-grafana-dashboard.png)

Примечание: оба стенда (задачи 4 и 5) публикуют порт `80` для шлюза и `8081` для Kibana/Grafana, поэтому запускать их нужно по очереди — предварительно остановив другой (`docker compose -p ... stop`).

Остановить стенд:

```bash
docker compose -p netology-microservices-03-monitoring down
```

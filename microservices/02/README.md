# Микросервисы: принципы

## Задача 1. API Gateway

Требования к решению: маршрутизация запросов к сервисам на основе конфигурации, проверка аутентификационной информации в запросах, терминация HTTPS.

| Решение | Маршрутизация по конфигурации | Проверка аутентификации | Терминация HTTPS | Изменение конфигурации | Сложность эксплуатации | Лицензия |
|---|---|---|---|---|---|---|
| NGINX OSS | Да, `location`/`upstream` в конфигурации | Частично: `auth_request` к внешнему сервису, JWT через njs/OpenResty или сторонние модули | Да | Перезагрузка конфигурации (`nginx -s reload`); динамика только в NGINX Plus | Низкая: один процесс, конфиг в файле | BSD-2-Clause |
| Kong Gateway | Да, сервисы и маршруты через Admin API или декларативный конфиг | Да, плагины JWT, key-auth, OAuth2, OIDC | Да | Да, через Admin API без перезапуска | Средняя: нужна БД PostgreSQL (или DB-less режим) | Apache 2.0 (часть плагинов — Enterprise) |
| Apache APISIX | Да, маршруты в etcd | Да, плагины jwt-auth, openid-connect, ldap-auth и др. | Да | Да, горячая перезагрузка через etcd | Средняя: дополнительные компоненты etcd и Admin API | Apache 2.0 |
| Traefik | Да, через провайдеры Docker/Kubernetes/файлы | Частично: ForwardAuth, JWT-плагин | Да, TLS и ACME из коробки | Да, автоматически по меткам и CRD | Низкая | MIT |
| Envoy | Да, статические конфиги или xDS | Да, JWT-фильтр и ext_authz | Да | Да, через xDS | Высокая: сложный конфиг, обычно через Istio/контроллер | Apache 2.0 |
| HAProxy | Да, ACL и бэкенды в конфигурации | Частично: проверка через внешний сервис/Lua | Да | Перезапуск или `reload` | Средняя | GPLv2 |
| KrakenD | Да, декларативный JSON-конфиг | Да, встроенная проверка JWT | Да | Перезагрузка | Низкая | Apache 2.0 |
| Amazon API Gateway | Да | Да, authorizers (JWT, Cognito, Lambda) | Да, управляемый сертификат | Да, через API/консоль | Низкая, но привязка к AWS и оплата за запросы | Проприетарная |

**Выбор: NGINX.** Он закрывает все три обязательных требования: маршрутизация задаётся конфигурацией, HTTPS терминируется штатно, а проверка токена делается через `auth_request` без написания кода — шлюз сам обращается к сервису `security` и пропускает запрос только при ответе 2xx. Для команды это самый простой в эксплуатации вариант: один лёгкий контейнер, конфигурация лежит в git, нет внешней БД и отдельного control plane. Если позже понадобятся готовые плагины управления API (лимиты, квоты, OAuth2, портал разработчика), имеет смысл перейти на Kong или APISIX — они дают больше возможностей, но требуют дополнительных компонентов. В задаче 3 решение проверено на практике.

## Задача 2. Брокер сообщений

Требования: кластеризация для надёжности, хранение сообщений на диске в процессе доставки, высокая скорость, поддержка разных форматов сообщений, разделение прав доступа к потокам, простота эксплуатации.

| Брокер | Кластеризация и отказоустойчивость | Хранение на диске | Скорость | Форматы сообщений | Права доступа к потокам | Простота эксплуатации |
|---|---|---|---|---|---|---|
| RabbitMQ | Кластер, quorum-очереди на Raft | Да: durable-очереди и persistent-сообщения | Средняя: десятки тысяч сообщений/с, низкая задержка | AMQP 0-9-1, STOMP, MQTT, произвольные бинарные данные в теле | Vhost, права configure/write/read на очереди и обменники, topic-авторизация | Средняя: Erlang, но есть веб-интерфейс и готовые образы |
| Apache Kafka | Кластер брокеров, репликация партиций, KRaft-контроллеры | Да: лог на диске с retention по времени/размеру | Высокая: сотни тысяч — миллионы сообщений/с, батчинг | Произвольные байты; схемы через Schema Registry (Avro, Protobuf, JSON Schema) | ACL на топики, группы потребителей и кластер, SASL, квоты | Средняя/высокая: много параметров, но зрелая экосистема и managed-варианты |
| NATS JetStream | Кластер на Raft, репликация стримов | Да: file storage (плюс memory storage) | Очень высокая, минимальная задержка | Произвольные байты и заголовки | Аккаунты, пользователи и права на субъекты (subject-level) | Низкая: один бинарник, простой CLI и конфиг |
| Apache Pulsar | Кластер брокеров, BookKeeper для хранения, репликация | Да: журналы BookKeeper | Высокая | Произвольные байты, схемы через Schema Registry | Namespace/topic-политики, роли, токены | Высокая: брокеры, BookKeeper, ZooKeeper/метаданные |
| ActiveMQ Artemis | Кластер и HA (shared store или репликация) | Да: журнал на диске | Средняя | AMQP, STOMP, MQTT, OpenWire, произвольные данные | Роли и права на адреса и очереди | Средняя |
| Redis Streams | Репликация Sentinel и кластер; асинхронная репликация | Частично: AOF/RDB, но гарантии доставки слабее, чем у специализированных брокеров | Очень высокая | Произвольные байты | ACL по пользователям, ключам и командам | Низкая |

**Выбор: Apache Kafka.** Она лучше всех подходит под сочетание «высокая скорость + хранение на диске + кластеризация»: сообщения пишутся в реплицируемый лог, потребитель может перечитать их после сбоя, а пропускная способность на порядок выше, чем у RabbitMQ. Права разграничиваются ACL на уровне топиков и групп потребителей, форматы не ограничены — тело сообщения произвольное, схема при необходимости проверяется через Schema Registry. Плата за это — более сложная эксплуатация: много параметров, нужен KRaft-контроллер и мониторинг лага потребителей, поэтому в продакшене её обычно разворачивают через managed-сервис или оператор Strimzi. Если приоритетом была бы минимальная сложность эксплуатации при тех же требованиях, альтернативой был бы NATS JetStream — он проще Kafka, но менее распространён и имеет меньше готовых инструментов для потоковой обработки.

## Задача 3 (необязательная). API Gateway на NGINX

Шлюз принимает запросы на `http://localhost` (порт 80 хоста) и проксирует их во внутренние сервисы. Проверка токена вынесена во внутренний location `/auth`: NGINX через `auth_request` отправляет запрос в `security` на `GET /v1/token/validation`, передавая заголовок `Authorization`, и пропускает запрос дальше только при ответе 2xx.

| Метод шлюза | Доступ | Внутренний сервис |
|---|---|---|
| `POST /register` | Анонимный | `security` → `POST /v1/user` |
| `POST /token` | Анонимный | `security` → `POST /v1/token` |
| `GET /user` | Bearer-токен | `security` → `GET /v1/user` |
| `POST /upload` | Bearer-токен | `uploader` → `POST /v1/upload` |
| `GET /images/{file}` | Bearer-токен | `storage` (MinIO) → `GET /images/{file}` |

В сервисе `security` из учебных материалов не было эндпоинтов `POST /v1/user` и `GET /v1/user`, а `GET /v1/token/validation` при невалидном токене возвращал строку с кодом 200 — из-за этого `auth_request` пропускал бы запрос с любым мусором вместо токена. В `security/src/server.py` добавлены регистрация и выдача данных пользователя, а проверка токена теперь возвращает 401 при неверном или отсутствующем токене. Остальные сервисы (`uploader`, MinIO) взяты из материалов задания; для MinIO использован публичный образ `bitnamilegacy/minio` (официальный `minio/minio` стал недоступен в Docker Hub), в бакете `images` анонимно разрешено скачивание, чтобы шлюз мог проксировать картинки без S3-подписи.

Запуск:

```bash
cd /media/sf_/netology/microservices/02
docker compose -p netology-microservices-02 up -d --build
```

Все контейнеры поднимаются, `createbuckets` создаёт бакет и завершается с кодом 0:

```
NAME                                   STATUS
netology-microservices-02-gateway-1    Up 4 seconds
netology-microservices-02-security-1   Up 11 seconds
netology-microservices-02-storage-1    Up 11 seconds (healthy)
netology-microservices-02-uploader-1   Up 4 seconds
```

Получение токена и регистрация нового пользователя:

```
$ curl -s -X POST -H 'Content-Type: application/json' -d '{"login":"bob","password":"qwe123"}' http://localhost/token
eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...

$ curl -s -w ' %{http_code}\n' -X POST -H 'Content-Type: application/json' -d '{"login":"alice","password":"secret"}' http://localhost/register
{"login":"alice"}
 201

$ curl -s -X POST -H 'Content-Type: application/json' -d '{"login":"alice","password":"secret"}' http://localhost/token
eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

Доступ к защищённым методам (в примере токен сохранён в переменную `$TOKEN`):

```
$ curl -s -w ' %{http_code}\n' -H "Authorization: Bearer $TOKEN" http://localhost/user
{"login":"bob"}
 200

$ curl -s -w ' %{http_code}\n' http://localhost/user
{"error":"Unauthorized"}
 401

$ curl -s -w ' %{http_code}\n' -H 'Authorization: Bearer badtoken' http://localhost/user
{"error":"Unauthorized"}
 401
```

Загрузка и получение файла:

```
$ curl -s -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: octet/stream' --data-binary @1.png http://localhost/upload
{"filename":"fd06ceaf-2f60-4519-a98a-df5bad7d45db.png"}

$ curl -s -o downloaded.png -w '%{http_code} %{size_download} bytes\n' -H "Authorization: Bearer $TOKEN" http://localhost/images/fd06ceaf-2f60-4519-a98a-df5bad7d45db.png
200 110912 bytes

$ cmp downloaded.png 1.png && echo identical
identical
```

Без токена картинка не отдаётся (`401`), а загрузка не-картинки отклоняется сервисом `uploader` (`400`, `Failed to detect file mime type`):

```
$ curl -s -w '%{http_code}\n' -o /dev/null http://localhost/images/fd06ceaf-2f60-4519-a98a-df5bad7d45db.png
401

$ curl -s -w ' %{http_code}\n' -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: octet/stream' --data-binary @notimage.txt http://localhost/upload
{"error":"Failed to detect file mime type"} 400
```

Все проверки собраны в скрипт `scripts/test-gateway.sh`; его вывод:

![Вывод scripts/test-gateway.sh](screenshots/01-gateway-test.png)

В MinIO оба загруженных файла лежат в бакете `images`, что подтверждается листингом через `mc` (скрипт `scripts/check-storage.sh`):

```
$ docker compose -p netology-microservices-02 exec -T storage sh -c 'mc alias set s http://localhost:9000 storage qwerty123456 >/dev/null && mc ls --recursive s/images'
[2026-12-25 11:06:25 UTC] 108KiB STANDARD 7e56165c-454d-44b5-a792-17436e70c71c.png
[2026-12-25 11:06:29 UTC] 108KiB STANDARD fd06ceaf-2f60-4519-a98a-df5bad7d45db.png
```

![Вывод scripts/check-storage.sh](screenshots/02-storage-check.png)

В учебном задании получение файла показано без заголовка `Authorization`, но в описании маршрута `GET /v1/user/{image}` требуется проверка токена, поэтому в конфигурации она включена. Для продакшена шлюзу не хватает только терминации HTTPS: в конфигурацию добавляется `listen 443 ssl` с сертификатами, и HTTP-порт перенаправляется на HTTPS.

## Файлы

- [`docker-compose.yml`](docker-compose.yml) — MinIO, создание бакета, `security`, `uploader`, `gateway`.
- [`gateway/nginx.conf`](gateway/nginx.conf) — маршрутизация и проверка токена через `auth_request`.
- [`security/src/server.py`](security/src/server.py), [`security/Dockerfile`](security/Dockerfile), [`security/requirements.txt`](security/requirements.txt) — сервис безопасности с регистрацией, логином и валидацией токена.
- [`uploader/src/server.js`](uploader/src/server.js), [`uploader/Dockerfile`](uploader/Dockerfile), [`uploader/package.json`](uploader/package.json) — приём изображения и загрузка в MinIO.
- [`.env`](.env) — имя бакета и учётные данные MinIO для локального запуска.
- [`scripts/test-gateway.sh`](scripts/test-gateway.sh) — запуск стенда и полная проверка шлюза (токен, регистрация, 401 без токена, загрузка и скачивание картинки).
- [`scripts/check-storage.sh`](scripts/check-storage.sh) — логи создания бакета и список объектов в `images`.

Остановить стенд:

```bash
docker compose -p netology-microservices-02 down
```

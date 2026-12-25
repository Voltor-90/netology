# Микросервисы: масштабирование

## Задача 1. Кластеризация

Требования: поддержка контейнеров, обнаружение сервисов и маршрутизация запросов, горизонтальное масштабирование, автоматическое масштабирование, явное разделение ресурсов, доступных извне и внутри системы, конфигурация через переменные среды с безопасным хранением секретов.

| Решение | Контейнеры | Обнаружение сервисов и маршрутизация | Горизонтальное и автомасштабирование | Разделение внешнего и внутреннего | Конфигурация и секреты | Сложность и стоимость | Лицензия |
|---|---|---|---|---|---|---|---|
| Kubernetes | Да, стандарт де-факто: Pod/Deployment/StatefulSet | Да: Service и CoreDNS, Ingress/Gateway API для внешнего входа | Да: `replicas`, HPA/VPA/KEDA по метрикам и событиям | Да: Service/Ingress для внешнего трафика, NetworkPolicy для внутреннего | Да: ConfigMap, Secret (etcd с шифрованием), интеграция с Vault/External Secrets | Средняя/высокая: много компонентов, но готовые managed-кластеры (EKS/GKE/AKS) | Apache 2.0 |
| Docker Swarm | Да, штатный оркестратор Docker | Да: встроенный DNS и routing mesh | Да: `replicas`, ручное масштабирование; автомасштабирования из коробки нет | Частично: publish port и overlay-сети, внешний вход только через маршрутизацию Swarm | Да: configs и secrets (шифруются при хранении) | Низкая: входит в Docker Engine, но развитие практически остановлено | Apache 2.0 |
| Nomad (HashiCorp) | Да, плюс VM и raw-процессы | Да: через интеграцию с Consul/Vault; свой Ingress нужен отдельно | Да: `count`, autoscaler по метрикам | Да: job groups и сети, маршрутизация через Consul/Ingress | Да: переменные job, Vault для секретов | Средняя: один бинарник, но окружение собирается из Nomad+Consul+Vault | BUSL-1.1 (было MPL при 1.5) |
| Amazon ECS / Fargate | Да, AWS-нативно | Да: Service Discovery, ALB/NLB | Да: Service Auto Scaling по CloudWatch | Да: task в private subnet, вход через ALB | Да: task definition, Secrets Manager/SSM | Низкая: managed, но привязка к AWS и оплата за ресурсы | Проприетарная |
| OpenShift | Да, тот же Kubernetes | Да: Service, Ingress/Route | Да: HPA, как в Kubernetes | Да: Routes/Ingress, NetworkPolicy, проекты | Да: ConfigMap/Secret, Vault, встроенный DevSandbox | Высокая: полная платформа с CI/CD и реестром, платные подписки | Apache 2.0 (OKD), коммерческая поддержка |

**Выбор: Kubernetes.** Он закрывает все требования из коробки и одинаково работает в облаке, на своих серверах и в гибридной схеме. Контейнеры описываются декларативно: Deployment для stateless-сервисов и StatefulSet для баз с устойчивой идентичностью. Каждый сервис получает стабильное имя через Service, а CoreDNS разрешает его внутри кластера — приложения не знают IP'ов друг друга, поэтому реплики можно свободно добавлять и удалять. Внешний трафик входит через Ingress/Gateway API в конкретный Service, внутренний ограничивается NetworkPolicy: явная граница между «снаружи» и «внутри». Масштабирование — это изменение числа реплик (вручную или через HPA по CPU/памяти и другим метрикам, включая KEDA по очереди событий). Конфигурация — ConfigMap и Secret; Secret'ы в etcd шифруются, а для жёстких требований их подставляет Vault или External Secrets Operator. Минус — порог входа и много компонентов, но это компенсируется зрелостью экосистемы, переносимостью и готовыми managed-кластерами, поэтому для микросервисной платформы Kubernetes — самый предсказуемый выбор. Docker Swarm проще, но заморожен и не умеет автомасштабирование; Nomad лёгкий, но всё равно требует Consul и Vault рядом; ECS дешёв в освоении, но запирает в AWS.

Как это устроено:

- **Кластер.** Control plane (API-сервер, etcd, scheduler, controller-manager) хранит желаемое состояние, worker-ноды запускают Pod'ы. В managed-облаке control plane обслуживает провайдер.
- **Деплой и реплики.** Deployment задаёт образ, переменные, ресурсы (`requests`/`limits`), число реплик; RollingUpdate постепенно заменяет Pod'ы. HPA смотрит на метрики из `metrics-server`/Prometheus и меняет `replicas`.
- **Обнаружение и маршрутизация.** Service с селектором по меткам даёт стабильный DNS-имя и балансировку на Pod'ы. Ingress/Gateway API принимает внешний HTTP/HTTPS и направляет на Service; для L4 — LoadBalancer/NodePort.
- **Секреты.** Secret передаётся в Pod как переменные среды или файл. Для аудита и ротации — внешний источник (Vault, облачный Secret Manager) через CSI-драйвер или оператор.
- **Ресурсная изоляция.** `requests`/`limits`, LimitRange, ResourceQuota и NetworkPolicy задают, сколько ресурсов и какой сетевой доступ есть у каждого namespace и сервиса.

## Задача 2 * (необязательная). Распределённый кеш

Собран Redis Cluster из трёх шард с репликами по схеме задания: каждая ВМ держит один мастер и реплику чужой шарды.

| ВМ | Мастер (шарда) | Реплика |
|---|---|---|
| VM1 | Shard 1 — `vm1-a`, слоты 0–5460 | Replica 2 — `vm1-b`, реплика Shard 2 |
| VM2 | Shard 2 — `vm2-a`, слоты 5461–10922 | Replica 3 — `vm2-b`, реплика Shard 3 |
| VM3 | Shard 3 — `vm3-a`, слоты 10923–16383 | Replica 1 — `vm3-b`, реплика Shard 1 |

Стенд — [`task2-redis-cluster/docker-compose.yml`](task2-redis-cluster/docker-compose.yml): 6 контейнеров `redis:7-alpine` с `--cluster-enabled yes`, `--appendonly yes` и `--cluster-node-timeout 5000`. Префикс имени (`vm1-`, `vm2-`, `vm3-`) соответствует ВМ из схемы, их общая сеть docker заменяет сеть между ВМ. Реплика каждой шарды живёт на другой ВМ, поэтому падение одной ВМ оставляет кластер рабочим.

Запуск и сборка кластера (скрипт [`task2-redis-cluster/scripts/create-cluster.sh`](task2-redis-cluster/scripts/create-cluster.sh)):

```bash
cd /media/sf_/netology/microservices/04/task2-redis-cluster
docker compose -p netology-microservices-04-redis-cluster up -d
bash scripts/create-cluster.sh
```

Скрипт создаёт кластер из трёх мастеров (`--cluster-replicas 0`), а затем добавляет реплики с явным указанием мастера (`--cluster add-node ... --cluster-slave --cluster-master-id`), чтобы размещение совпало со схемой. Именно порядок `vm1-b` → Shard 2, `vm2-b` → Shard 3, `vm3-b` → Shard 1 даёт «перекрёстные» реплики.

Проверка топологии (`redis-cli cluster nodes` на `vm1-a`, IP сопоставлены с контейнерами):

```
vm1-a 172.23.0.3 master 0-5460            vm3-b 172.23.0.6 slave  (реплика vm1-a)
vm2-a 172.23.0.5 master 5461-10922        vm1-b 172.23.0.7 slave  (реплика vm2-a)
vm3-a 172.23.0.4 master 10923-16383       vm2-b 172.23.0.2 slave  (реплика vm3-a)
```

Данные распределяются по шардам по CRC16-слотам; клиент с `-c` получает `MOVED` и идёт на нужный узел:

```
$ for i in $(seq 1 30); do docker exec ...-vm1-a-1 redis-cli -c set session:$i user-$i; done
vm1-a dbsize: 13
vm2-a dbsize: 10
vm3-a dbsize: 7
$ redis-cli cluster info
cluster_state:ok
cluster_slots_assigned:16384
cluster_known_nodes:6
cluster_size:3
```

Отказоустойчивость: останавливаем мастер Shard 1 (`vm1-a`), через `cluster-node-timeout` кластер выбирает реплику `vm3-b` новым мастером и передаёт ей слоты 0–5460, данные при этом не теряются:

```
$ docker stop netology-microservices-04-redis-cluster-vm1-a-1
$ redis-cli cluster nodes | grep -E 'master|slave'
172.23.0.3 master,fail
172.23.0.6 master 0-5460        <- бывшая реплика vm3-b (Replica 1) стала мастером
...
$ redis-cli cluster info | grep cluster_state
cluster_state:ok
$ redis-cli -c get session:1
user-1
ok=30/30 ключей прочитаны после падения мастера
```

После возврата `vm1-a` кластер сам приводит его обратно в строй как реплику нового мастера (`myself,slave`, `replicates 291646dc...`), `redis-cli --cluster check` снова показывает три мастера, три реплики и полное покрытие 16384 слотов.

Остановить стенд:

```bash
docker compose -p netology-microservices-04-redis-cluster down
```

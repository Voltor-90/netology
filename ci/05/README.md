# TeamCity — задание 05

## Репозитории и стенд

- Форк с приложением и TeamCity DSL: [Voltor-90/example-teamcity](https://github.com/Voltor-90/example-teamcity)
- Ветка с изменением `Welcomer`: [feature/add_reply](https://github.com/Voltor-90/example-teamcity/tree/feature/add_reply)
- TeamCity DSL: [`.teamcity/settings.kts`](https://github.com/Voltor-90/example-teamcity/blob/master/.teamcity/settings.kts)
- TeamCity: http://84.252.130.234:8111/
- Nexus: http://62.84.114.99:8081/
- Артефакт в Nexus: [plaindoll-0.0.2.jar](http://62.84.114.99:8081/repository/maven-releases/org/netology/plaindoll/0.0.2/plaindoll-0.0.2.jar)

## Выполнено

1. TeamCity настроен на форк `Voltor-90/example-teamcity`; Maven-конфигурация обнаружена автоматически. Первая сборка `master` прошла успешно: 5 тестов.
2. В TeamCity настроены два Maven-шага: `master` выполняет `mvn clean deploy`, остальные ветки — `mvn clean test`.
3. Maven `settings.xml` загружен в настройки проекта TeamCity и выбран для шага deploy. Файл содержит credentials и не включён в Git.
4. В `pom.xml` указан Nexus `maven-releases`. Сборка `master` опубликовала `plaindoll-0.0.2.jar` в Nexus.
5. Конфигурация сборки экспортирована в Kotlin DSL и добавлена в `.teamcity/`. В конфигурации также задано собирать `target/*.jar` в артефакты TeamCity.
6. В `feature/add_reply` добавлен `Welcomer.sayReply()` с репликой, содержащей `hunter`, и тест `welcomerSaysReplyContainingHunter`. Автоматическая сборка ветки прошла: 6 тестов.
7. `feature/add_reply` влита в `master`. Сборка после merge прошла: 6 тестов. До настройки Artifact Paths в этой сборке не было JAR-артефактов TeamCity.
8. После настройки Artifact Paths финальная сборка `master` прошла: 6 тестов; TeamCity собрал JAR-файлы, Nexus получил артефакт.

Примечание: одна промежуточная сборка `master` не смогла повторно загрузить `0.0.2`, потому что Nexus запрещал перезапись уже опубликованного релиза. Для временного учебного стенда политика `maven-releases` изменена на Allow redeploy; последующие deploy-сборки прошли успешно.

## Скриншоты

Первая сборка `master`:

![Первая успешная сборка master](screenshots/01-first-master-build.png)

Условия шагов по веткам:

![Maven-команды с условиями веток](screenshots/02-branch-steps.png)

Успешная публикация в Nexus:

![Сборка master с deploy](screenshots/03-master-deploy-build.png)

Артефакт в Nexus:

![Артефакт plaindoll в Nexus](screenshots/04-nexus-artifact.png)

Сборки `master` и `feature/add_reply`:

![Успешные сборки веток](screenshots/05-feature-add-reply-build.png)

Сборка `master` после merge без TeamCity JAR-артефактов:

![Нет TeamCity-артефактов до настройки Artifact Paths](screenshots/06-master-no-artifact.png)

Сборка `master` после настройки JAR-артефактов:

![TeamCity JAR-артефакты](screenshots/07-master-build-with-jar.png)

Credentials не включены в этот репозиторий.

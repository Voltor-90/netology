# my_own_namespace.yandex_cloud_elk

Учебная Ansible collection для создания текстового файла на managed host.

## Состав

- `my_own_namespace.yandex_cloud_elk.my_own_module` — создаёт файл и перезаписывает его, если содержимое изменилось.
- `write_text_file` — роль, вызывающая модуль. Переменные по умолчанию: `text_file_path` и `text_file_content`.

## Использование модуля

```yaml
- name: Записать файл
  hosts: all
  tasks:
    - name: Создать текстовый файл
      my_own_namespace.yandex_cloud_elk.my_own_module:
        path: /tmp/example.txt
        content: Пример текста
```

## Использование роли

```yaml
- name: Применить роль
  hosts: all
  roles:
    - role: my_own_namespace.yandex_cloud_elk.write_text_file
      vars:
        text_file_path: /tmp/example.txt
        text_file_content: Пример текста
```

## Сборка

Из этой директории выполните `ansible-galaxy collection build`. Для публикации замените placeholder repository в `galaxy.yml` на URL собственного репозитория и загрузите collection в GitHub.

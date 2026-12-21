#!/usr/bin/env bash
set -euo pipefail

secret_dir="${HOME:?}/.config/netology-monitoring-03"
secret_file="$secret_dir/smtp.env"
mkdir -p "$secret_dir"
chmod 700 "$secret_dir"

if [[ -e "$secret_file" ]]; then
  printf 'Secret file already exists; refusing to overwrite: %s\n' "$secret_file" >&2
  exit 1
fi

read -r -s -p 'Вставь пароль приложения Яндекса (ввод скрыт): ' password
printf '\n'
password="${password//[[:space:]]/}"
if [[ -z "$password" ]]; then
  printf 'Пароль пустой; файл не создан.\n' >&2
  exit 1
fi

# Yandex displays app passwords in groups; whitespace is removed above.
# Store the value in the user's private home directory, never in the repo.
(umask 077; printf 'GRAFANA_SMTP_PASSWORD=%s\n' "$password" > "$secret_file")
chmod 600 "$secret_file"
unset password
printf 'Секрет сохранён локально: %s (права 600).\n' "$secret_file"

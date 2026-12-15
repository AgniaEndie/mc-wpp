service := "gravitlauncher"
workdir := "/app/data"
datadir := "/app/data"
socket  := "control-file"

# Показать список всех доступных команд
default:
    @just --list

# Запустить контейнеры в фоне
up:
    docker compose up -d

# Алиас для совместимости со старым скриптом
start: up

# Остановить и удалить контейнеры
down:
    docker compose down

# Остановить контейнеры без удаления
stop:
    docker compose stop

# Перезапустить контейнеры
restart:
    docker compose restart

# Смотреть логи лаунчера в реальном времени
logs:
    docker compose logs -f {{service}}

# Подключиться к консоли (stdout/stdin) лаунчера
attach:
    docker compose attach {{service}}

# Статус контейнеров
ps:
    docker compose ps

# Потребление ресурсов (CPU/RAM)
stats:
    docker compose stats

# Открыть bash внутри контейнера лаунчера
shell:
    docker compose exec -it -w {{workdir}} {{service}} /bin/bash

# Отправить команду в control-file сокет лаунчера
control +cmd:
    @echo "{{cmd}}" | docker compose exec -T -w {{workdir}} {{service}} socat UNIX-CONNECT:{{socket}} -

# Загрузить модуль в лаунчер (пример: just load-module MyModule)
load-module module: (control "modules load " + module)

# Открыть LaunchServerConfig.json в редакторе внутри контейнера
edit-config editor="nano":
    docker compose exec -it {{service}} {{editor}} {{datadir}}/LaunchServerConfig.json

# Скопировать файл с хоста в контейнер
cp-to src dst:
    docker cp "{{src}}" "$(docker compose ps -q {{service}}):{{dst}}"

# Скопировать файл из контейнера на хост
cp-from src dst:
    docker cp "$(docker compose ps -q {{service}}):{{src}}" "{{dst}}"

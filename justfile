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

# Скачать Liberica JRE 21 Full (с JavaFX) для Win/Linux/macOS и прописать в LaunchServer.json
setup-java:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p /mc/mc-wpp/launcher/updates
    cd /mc/mc-wpp/launcher/updates

    VER="21.0.13.1+5"
    HOST="download.bell-sw.com"
    BASE="https://${HOST}/java/${VER}/bellsoft-jre${VER}"

    # Windows x64
    rm -rf java-win-x64 && mkdir -p java-win-x64
    curl -fL -A "Mozilla/5.0" "${BASE}-windows-amd64-full.zip" -o win.zip
    unzip -q win.zip -d tmp_win && mv tmp_win/*/* java-win-x64/ && rm -rf tmp_win win.zip

    # Linux x64
    rm -rf java-linux-x64 && mkdir -p java-linux-x64
    curl -fL -A "Mozilla/5.0" "${BASE}-linux-amd64-full.tar.gz" -o lin.tar.gz
    tar -xzf lin.tar.gz -C java-linux-x64 --strip-components=1 && rm -f lin.tar.gz

    # macOS ARM64
    rm -rf java-macos-arm64 && mkdir -p java-macos-arm64
    curl -fL -A "Mozilla/5.0" "${BASE}-macos-aarch64-full.zip" -o mac.zip
    unzip -q mac.zip -d tmp_mac && mv tmp_mac/*/* java-macos-arm64/ && rm -rf tmp_mac mac.zip


    # Обновляем LaunchServer.json через jq
    CFG="/mc/mc-wpp/launcher/LaunchServer.json"
    jq '.launcher.customJavaDownload = {
          "windows-x86-64": "java-win-x64",
          "linux-x86-64": "java-linux-x64",
          "macos-aarch64": "java-macos-arm64"
        }
        | .launcher.forceUseCustomJava = true
        | .launcher.api.microsoft.enabled = true' "$CFG" > "${CFG}.tmp" && mv "${CFG}.tmp" "$CFG"

    cd /mc/mc-wpp
    just restart
    sleep 4
    just control "build"

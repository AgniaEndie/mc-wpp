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

# Скачать Azul Zulu JRE 21 + JavaFX для Win/Linux/macOS и прописать в LaunchServer.json
setup-java:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p /mc/mc-wpp/launcher/updates
    cd /mc/mc-wpp/launcher/updates

    HOST="api.azul.com"
    API_URL="https://${HOST}/metadata/v1/zulu/packages"

    fetch_zulu() {
        local os=$1 arch=$2 dir=$3 ext=$4
        echo "[INFO] Fetching Zulu JRE 21 FX for $dir ($os/$arch)..."
        rm -rf "$dir" && mkdir -p "$dir"
        
        URL=$(curl -sGL "$API_URL" \
            --data-urlencode "java_version=21" \
            --data-urlencode "os=${os}" \
            --data-urlencode "arch=${arch}" \
            --data-urlencode "archive_type=${ext}" \
            --data-urlencode "java_package_type=jre" \
            --data-urlencode "javafx_bundled=true" \
            --data-urlencode "release_status=ga" \
            --data-urlencode "availability_types=CA" \
            --data-urlencode "latest=true" \
            | jq -r '.[0].download_url')

        echo "[INFO] Downloading: $URL"
        curl -fL "$URL" -o "zulu.${ext}"

        if [ "$ext" = "zip" ]; then
            unzip -q "zulu.zip" -d tmp_z && mv tmp_z/*/* "$dir/" && rm -rf tmp_z "zulu.zip"
        else
            tar -xzf "zulu.tar.gz" -C "$dir" --strip-components=1 && rm -f "zulu.tar.gz"
        fi
    }

    fetch_zulu "windows" "x64" "java-win-x64" "zip"
    fetch_zulu "linux" "x64" "java-linux-x64" "tar.gz"
    fetch_zulu "macos" "aarch64" "java-macos-arm64" "tar.gz"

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
sync:
    just control "config profileprovider sync"
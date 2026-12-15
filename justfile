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

    fetch_jre() {
        local os=$1 arch=$2 dir=$3 ext=$4
        echo "[INFO] Downloading $dir ($os/$arch)..."
        rm -rf "$dir" && mkdir -p "$dir"
        URL=$(curl -sL "https://download.bell-sw.com/v1/liberica/releases{os}&arch=${arch}&package-type=jre&bundle-type=full&output=text&fields=downloadUrl" | head -n 1)
        curl -fL "$URL" -o "jre.${ext}"
        if [ "$ext" = "zip" ]; then
            python3 -c "import zipfile, os; z=zipfile.ZipFile('jre.zip'); top=z.namelist()[0].split('/')[0]; z.extractall('.'); os.rename(top, '$dir')"
        else
            tar -xzf "jre.${ext}" -C "$dir" --strip-components=1
        fi
        rm -f "jre.${ext}"
    }

    fetch_jre "windows" "x86" "java-win-x64" "zip"
    fetch_jre "linux" "x86" "java-linux-x64" "tar.gz"
    fetch_jre "macos" "arm" "java-macos-arm64" "tar.gz"

    python3 -c '
    import json
    p = "/mc/mc-wpp/launcher/LaunchServer.json"
    with open(p, "r", encoding="utf-8") as f:
        d = json.load(f)
    d["launcher"]["customJavaDownload"] = {
        "windows-x86-64": "java-win-x64",
        "linux-x86-64": "java-linux-x64",
        "macos-aarch64": "java-macos-arm64"
    }
    d["launcher"]["forceUseCustomJava"] = True
    d["launcher"]["api"]["microsoft"]["enabled"] = True
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
    '

    cd /mc/mc-wpp
    just restart
    sleep 4
    just control "build"

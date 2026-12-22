# =============================================================================
# Dotfiles 编排 (Just Orchestrator)
# 维护本仓库 + 调用已安装的 ./wots。引擎源码与构建见 ../wots-src
# =============================================================================

dotfiles := justfile_directory()
wots := dotfiles / "wots"
WIN_USER := "zion"

# 同步前手动确认文件路径（"true" 开启 / "false" 跳过确认）
CONFIRM := "false"
confirm_flag := if CONFIRM == "true" { "" } else { "--yes" }

c_reset := '\033[0m'
c_yellow := '\033[1;33m'

default:
    @just --list --unsorted

# =============================================================================
# 系统维护
# =============================================================================

# [一键执行] 保护工作区 -> 更新依赖 -> 备份元数据 -> 清理开发缓存 -> 同步远程 -> 恢复本地
[group('0. 系统维护')]
refresh:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py refresh

# [1/6] 检查并保护工作区状态
[group('0. 系统维护')]
protect:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py protect

# [2/6] 更新系统包与开发环境
[group('0. 系统维护')]
update:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py update

# [3/6] 导出元数据并收集系统自动变更
[group('0. 系统维护')]
backup:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py backup

alias clean := cleanup

[doc('查看 Home 实际占用和常用缓存，按大小排序')]
[group('0. 系统维护')]
clean-report:
    #!/usr/bin/env bash
    du -xhd1 "$HOME" | sort -hr | head -25
    for dir in "${XDG_CACHE_HOME:-$HOME/.cache}" "${GRADLE_USER_HOME:-$HOME/.gradle}/caches" "${ANDROID_USER_HOME:-$HOME/.android}" "${XDG_DATA_HOME:-$HOME/.local/share}" "${BUN_INSTALL:-$HOME/.bun}/install" "${PUB_CACHE:-$HOME/.pub-cache}"; do
        if [[ -d $dir ]]; then du -xhd1 "$dir"; fi
    done | sort -hr | head -35

[doc('永久清空所有 Linux 用户的回收站')]
[group('0. 系统维护')]
clean-trash:
    @sudo trash-empty -f --all-users

[doc('清理 Pixi、Python、Go 和 JS 开发缓存，跳过未安装的工具')]
[group('0. 系统维护')]
clean-packages:
    #!/usr/bin/env bash
    set -eu
    run_if_installed() {
        command -v "$1" >/dev/null || return 0
        "$@" || echo "清理失败，继续执行：$*" >&2
    }
    run_if_installed pixi clean cache -y
    run_if_installed uv cache prune
    run_if_installed pip cache purge
    run_if_installed go clean -cache
    run_if_installed bun pm cache prune
    run_if_installed pnpm store prune
    run_if_installed npm cache clean --force

[doc('清理当前 Windows 用户的 Scoop 旧版本和下载缓存')]
[group('0. 系统维护')]
clean-scoop-apps:
    @scoop cleanup -a -k

[doc('清理 Scoop 全局应用旧版本和下载缓存，需要管理员权限')]
[group('0. 系统维护')]
clean-scoop-global:
    @scoop cleanup -a -g -k

[doc('清理 Arch 缓存中不再安装的软件包，可能提示确认')]
[group('0. 系统维护')]
clean-arch-cache:
    @yay -Sc

[doc('交互式更新 Android SDK 已安装组件')]
[group('0. 系统维护')]
update-android-sdk:
    @sdkmanager --update

[doc('清理 pkg 临时目录中的旧哈希文件及空目录，默认保留 24 小时（PKG_TMP_HOURS）')]
[group('0. 系统维护')]
clean-pkg-tmp:
    #!/usr/bin/env bash
    set -eu
    hours="${PKG_TMP_HOURS:-24}"
    if [[ ! $hours =~ ^[1-9][0-9]{0,5}$ ]]; then
        echo 'PKG_TMP_HOURS 必须是 1 到 999999 之间的整数' >&2
        exit 1
    fi
    minutes=$((hours * 60 - 1))
    pkg="${XDG_CACHE_HOME:-$HOME/.cache}/pkg"
    [[ -d $pkg ]] || exit 0
    find "$pkg" -regextype posix-extended -mindepth 2 -maxdepth 2 -type f -mmin "+$minutes" -amin "+$minutes" \
        -regex '.*/tmp-[[:alnum:]]{6}/[0-9a-f]{64}' -delete
    find "$pkg" -mindepth 1 -maxdepth 1 -type d -name 'tmp-??????' -mmin "+$minutes" -empty -delete

[doc('清理 30 天未用的 Gradle 本地构建缓存和旧 daemon 日志，保留依赖及 Wrapper')]
[group('0. 系统维护')]
clean-gradle:
    #!/usr/bin/env bash
    set -eu
    gradle="${GRADLE_USER_HOME:-$HOME/.gradle}"
    build="$gradle/caches/build-cache-1"
    if [[ -d $build ]]; then
        find "$build" -regextype posix-extended -maxdepth 1 -type f -mtime +30 -atime +30 -regex '.*/[0-9a-f]{32}' -delete
    fi
    if [[ -d $gradle/daemon ]]; then
        find "$gradle/daemon" -mindepth 2 -maxdepth 2 -type f -name 'daemon-*.out.log' -mtime +30 -delete
    fi

[doc('清理超过 14 天的验收截图和日志、超过 30 天的 SDK 索引，保留设备和签名')]
[group('0. 系统维护')]
clean-android:
    #!/usr/bin/env bash
    set -eu
    qa="${XDG_CACHE_HOME:-$HOME/.cache}/android-qa"
    if [[ -d $qa ]]; then
        find "$qa" -mindepth 2 -maxdepth 2 -type f -mtime +14 \( -name 'screen-*.png' -o -name 'emulator.log' -o -name 'adb.log' \) -print -delete
    fi
    sdk_cache="${ANDROID_USER_HOME:-$HOME/.android}/cache"
    if [[ -d $sdk_cache ]]; then
        find "$sdk_cache" -maxdepth 1 -type f -mtime +30 \( -name 'sdkbin-*' -o -name 'sdkinf-*' \) -delete
    fi

[doc('按需清空 Bun、uv、Go 模块和 Hugging Face 下载缓存，下次使用需重新下载')]
[group('0. 系统维护')]
clean-downloads:
    #!/usr/bin/env bash
    set -eu
    if command -v bun >/dev/null; then bun pm cache rm; fi
    if command -v uv >/dev/null; then uv cache clean; fi
    if command -v go >/dev/null; then go clean -modcache; fi
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/huggingface"
    rm -rf -- "$cache/hub" "$cache/download"

[doc('按需清空 Dart Pub 包缓存，全局工具可能需要重新激活')]
[group('0. 系统维护')]
clean-pub:
    @dart pub cache clean --force

[doc('按需卸载所有 Playwright 下载的浏览器，使用前需重新安装')]
[group('0. 系统维护')]
clean-playwright:
    @playwright uninstall --all

# 清理缓存
[group('0. 系统维护')]
cleanup: _clean _clean-reminder

_clean: clean-packages clean-pkg-tmp clean-gradle clean-android

_clean-reminder:
    @printf '\n{{ c_yellow }}可选清理（本次未执行，按需手动运行）{{ c_reset }}\n'
    @printf '  %-24s %s\n' \
        'just clean-downloads'  '清空 Bun、uv、Go 模块和 Hugging Face 缓存，下次使用需重新下载' \
        'just clean-pub'        '清空 Dart Pub 缓存，全局工具可能需要重新激活' \
        'just clean-playwright' '卸载 Playwright 下载的浏览器，使用前需重新安装' \
        'just clean-trash'      '永久清空所有 Linux 用户的回收站' \
        'just clean-arch-cache' '清理未安装的 Arch 包缓存' \
        'just clean-scoop-apps' '清理当前用户的 Scoop 旧版本' \
        'just clean-scoop-global' '清理 Scoop 全局应用旧版本，需要管理员权限'
    @printf '\n查看磁盘占用：just clean-report\n'

# [5/6] 同步代码至远端仓库 (Pull & Push)
[group('0. 系统维护')]
sync-remote:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py sync

# [6/6] 还原用户先前的未完成状态
[group('0. 系统维护')]
restore:
    @cd "{{ dotfiles }}" && python3 scripts.meta/refresh.py restore

# 手动恢复并核对文件后，按完整备份 ID 归档恢复记录，保留 stash
[group('0. 系统维护')]
restore-finish oid:
    @python3 scripts.meta/refresh.py restore-finish {{ quote(oid) }}

# =============================================================================
# 配置管理（调用 ./wots）
# =============================================================================

[group('1. 配置管理')]
create +args:
    @{{ wots }} create --win-user {{ WIN_USER }} {{ args }}

# [同步] 同步所有包 (CONFIRM=true 时同步前确认路径)
[group('1. 配置管理')]
sync *args:
    @{{ wots }} sync --win-user {{ WIN_USER }} {{ confirm_flag }} {{ args }}

# [同步] 按类型同步 (user/config/root/winuser/winroot)
[group('1. 配置管理')]
sync-type type *args:
    @{{ wots }} sync --win-user {{ WIN_USER }} --type {{ type }} {{ confirm_flag }} {{ args }}

# [同步] 按包名同步 (支持后缀: git.user → 自动识别 User)
[group('1. 配置管理')]
sync-app app *args:
    @{{ wots }} sync --win-user {{ WIN_USER }} --app {{ app }} {{ confirm_flag }} {{ args }}

# [同步] 干运行预览
[group('1. 配置管理')]
sync-dry *args:
    @{{ wots }} sync --win-user {{ WIN_USER }} --dry-run {{ args }}

# [同步] 同步 root 包 (sudo, 跳过确认)
[group('1. 配置管理')]
sync-root *args:
    @sudo {{ wots }} sync --win-user {{ WIN_USER }} --type root --bypass {{ args }}

[group('1. 配置管理')]
stats *args:
    @{{ wots }} stats --win-user {{ WIN_USER }} {{ args }}

[group('1. 配置管理')]
stats-json:
    @{{ wots }} stats --win-user {{ WIN_USER }} --json

[group('1. 配置管理')]
list *args:
    @{{ wots }} list --win-user {{ WIN_USER }} {{ args }}

[group('1. 配置管理')]
list-json:
    @{{ wots }} list --win-user {{ WIN_USER }} --json

[group('1. 配置管理')]
list-type type *args:
    @{{ wots }} list --win-user {{ WIN_USER }} --type {{ type }} {{ args }}

[group('1. 配置管理')]
diff *args:
    @{{ wots }} diff --win-user {{ WIN_USER }} {{ args }}

[group('1. 配置管理')]
diff-type type *args:
    @{{ wots }} diff --win-user {{ WIN_USER }} --type {{ type }} {{ args }}

[group('1. 配置管理')]
diff-app app *args:
    @{{ wots }} diff --win-user {{ WIN_USER }} --app {{ app }} {{ args }}

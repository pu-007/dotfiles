# =============================================================================
# Dotfiles 编排 (Just Orchestrator)
# 维护本仓库 + 调用已安装的 ./wots。引擎源码与构建见 ../wots-src
# =============================================================================

dotfiles := justfile_directory()
timestamp := `date +'%Y-%m-%d %H:%M:%S'`
stash_msg := "WOTS_AUTO_STASH_" + timestamp
wots := dotfiles / "wots"
WIN_USER := "zion"

# 同步前手动确认文件路径（"true" 开启 / "false" 跳过确认）
CONFIRM := "false"
confirm_flag := if CONFIRM == "true" { "" } else { "--yes" }

c_reset := '\033[0m'
c_green := '\033[1;32m'
c_blue := '\033[1;34m'
c_yellow := '\033[1;33m'
c_red := '\033[1;31m'
c_gray := '\033[1;90m'
c_bold := '\033[1m'

default:
    @just --list --unsorted

# =============================================================================
# 系统维护
# =============================================================================

# [一键执行] 保护工作区 -> 更新依赖 -> 备份元数据 -> 清缓存及所有用户回收站 -> 同步远程 -> 恢复本地
[group('0. 系统维护')]
refresh: protect update backup _clean sync-remote restore && _clean-reminder
    @echo -e "\n{{ c_green }}{{ c_bold }}=== Refresh done at $(date +'%H:%M:%S') ==={{ c_reset }}"

# [1/6] 检查并保护工作区状态
[group('0. 系统维护')]
protect:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "\n{{ c_blue }}▶ [1/6] 检查并保护工作区状态...{{ c_reset }}"
    cd "{{ dotfiles }}"

    if ! git diff --quiet || ! git diff --cached --quiet || [ -n "$(git ls-files --others --exclude-standard)" ]; then
        echo -e "{{ c_yellow }}  ↳ 发现未提交的更改，正在执行安全 Stash 隔离 (ID: {{ timestamp }})...{{ c_reset }}"
        git stash push --include-untracked -m "{{ stash_msg }}" > /dev/null
    else
        echo -e "{{ c_gray }}  ↳ 工作区干净，无需隔离。{{ c_reset }}"
    fi

# [2/6] 更新系统包与开发环境
[group('0. 系统维护')]
update:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "\n{{ c_blue }}▶ [2/6] 更新系统包与开发环境...{{ c_reset }}"

    [ -f "$HOME/.zinit/bin/zinit.zsh" ] && { echo -e "{{ c_gray }}  ↳ 更新 zinit...{{ c_reset }}"; zsh -ic "zinit update --all" || true; } || true
    command -v yay &>/dev/null && { echo -e "{{ c_gray }}  ↳ 更新 yay 包...{{ c_reset }}"; yay -Syu --noconfirm || true; } || true
    command -v pkgfile &>/dev/null && { echo -e "{{ c_gray }}  ↳ 更新 pkgfile...{{ c_reset }}"; sudo pkgfile --update 2>/dev/null || true; } || true

    mkdir -p "./zsh.user/.config/zsh"
    command -v fzf &>/dev/null && fzf --zsh > ./zsh.user/.config/zsh/fzf.zsh || true
    command -v starship &>/dev/null && starship init zsh > ./zsh.user/.config/zsh/starship.zsh || true
    command -v zoxide &>/dev/null && zoxide init zsh > ./zsh.user/.config/zsh/zoxide.zsh || true

    if command -v nvim &>/dev/null; then
        echo -ne "{{ c_gray }}  ↳ 同步 Neovim 插件 (静默进行中) "
        nvim --headless "+Lazy! sync" +qa >/tmp/wots_nvim_lazy.log 2>&1 &
        NVIM_PID=$!
        while kill -0 $NVIM_PID 2>/dev/null; do
            echo -ne "."
            sleep 0.5
        done
        echo -e " Done.{{ c_reset }}"
    fi

    command -v npm &>/dev/null && { echo -e "{{ c_gray }}  ↳ 更新 NPM 全局依赖...{{ c_reset }}"; sudo npm install -g aicommit2 || true; } || true
    command -v komorebic.exe &>/dev/null && { echo -e "{{ c_gray }}  ↳ 更新 komorebic 配置...{{ c_reset }}"; komorebic.exe fetch-app-specific-configuration || true; } || true

# [3/6] 导出元数据并收集系统自动变更
[group('0. 系统维护')]
backup:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "\n{{ c_blue }}▶ [3/6] 导出元数据并收集系统自动变更...{{ c_reset }}"
    mkdir -p "{{ dotfiles }}/packages.meta"

    safe_backup() {
        local cmd="$1"
        local backup_cmd="$2"
        local dest_file="$3"
        if command -v "$cmd" &>/dev/null; then
            if eval "$backup_cmd" > "${dest_file}.tmp" 2>/dev/null; then
                mv "${dest_file}.tmp" "$dest_file"
            else
                rm -f "${dest_file}.tmp"
            fi
        fi
    }

    safe_backup "pacman" "pacman -Qqe" "{{ dotfiles }}/packages.meta/pacman.txt"
    safe_backup "npm" "npm list -g --depth=0" "{{ dotfiles }}/packages.meta/npm.txt"
    safe_backup "uv" "uv tool list" "{{ dotfiles }}/packages.meta/uv.txt"
    safe_backup "pip" "pip list" "{{ dotfiles }}/packages.meta/pip.txt"

    cd "{{ dotfiles }}"
    git add packages.meta/
    git add -u

    if ! git diff --cached --quiet; then
        CHANGED_FILES=$(git diff --cached --name-only | awk -F'/' '{print $NF}' | sort -u | paste -sd ", " -)
        echo -e "{{ c_yellow }}  ↳ 发现系统自动产生的变更，准备静默提交: [$CHANGED_FILES]{{ c_reset }}"

        COMMIT_TITLE="chore(sync): auto-update dependencies ({{ timestamp }})"
        COMMIT_DESC="Files dynamically updated by automated script: - $CHANGED_FILES"

        git commit --no-verify -m "$COMMIT_TITLE" -m "$COMMIT_DESC" > /dev/null
        echo -e "{{ c_green }}  ↳ 自动化变更已保存至本地 Git 树。{{ c_reset }}"
    else
        echo -e "{{ c_gray }}  ↳ 依赖和元数据无变更，跳过提交。{{ c_reset }}"
    fi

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

[doc('清理 Pixi、Python、Go、JS 和系统包缓存，跳过未安装的工具')]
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
    run_if_installed yay -Sc --noconfirm
    run_if_installed scoop cleanup -a -g -k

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

# [4/6] 清理缓存并永久清空所有 Linux 用户的回收站
[group('0. 系统维护')]
cleanup: _clean _clean-reminder

_clean: clean-trash clean-packages clean-pkg-tmp clean-gradle clean-android

_clean-reminder:
    @printf '\n{{ c_yellow }}可选清理（本次未执行，按需手动运行）{{ c_reset }}\n'
    @printf '  %-24s %s\n' \
        'just clean-downloads'  '清空 Bun、uv、Go 模块和 Hugging Face 缓存，下次使用需重新下载' \
        'just clean-pub'        '清空 Dart Pub 缓存，全局工具可能需要重新激活' \
        'just clean-playwright' '卸载 Playwright 下载的浏览器，使用前需重新安装'
    @printf '\n查看磁盘占用：just clean-report\n'

# [5/6] 同步代码至远端仓库 (Pull & Push)
[group('0. 系统维护')]
sync-remote:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "\n{{ c_blue }}▶ [5/6] 同步代码至远端仓库 (Pull & Push)...{{ c_reset }}"
    cd "{{ dotfiles }}"

    if ! git pull --rebase --autostash; then
        echo -e "{{ c_red }}  ↳ Pull 遇到严重冲突或网络错误！正在中止 Rebase 以保护当前工作区...{{ c_reset }}"
        git rebase --abort 2>/dev/null || true
        echo -e "{{ c_yellow }}  ↳ 放弃本次 Push，请手动检查冲突，但本地代码不受影响。{{ c_reset }}"
    else
        echo -e "{{ c_gray }}  ↳ Pull 完成，正在推送...{{ c_reset }}"
        if git push; then
            echo -e "{{ c_green }}  ↳ 远端同步成功。{{ c_reset }}"
        else
            echo -e "{{ c_red }}  ↳ 推送失败，请检查网络或远端写权限！{{ c_reset }}"
        fi
    fi

# [6/6] 还原用户先前的未完成状态
[group('0. 系统维护')]
restore:
    #!/usr/bin/env bash
    set -euo pipefail
    echo -e "\n{{ c_blue }}▶ [6/6] 还原用户先前的未完成状态...{{ c_reset }}"
    cd "{{ dotfiles }}"

    STASH_REF=$(git stash list | grep "{{ stash_msg }}" | head -n 1 | cut -d: -f1 || true)

    if [ -n "$STASH_REF" ]; then
        echo -e "{{ c_yellow }}  ↳ 找到用户执行前的状态备份 ($STASH_REF)，正在精准还原...{{ c_reset }}"
        if git stash pop --index "$STASH_REF" > /dev/null; then
            echo -e "{{ c_green }}  ↳ 状态恢复完毕。{{ c_reset }}"
        else
            echo -e "{{ c_red }}  ↳ 恢复 Stash 时发现文件冲突！该 Stash 仍保留在栈中，请手动解决 (git status){{ c_reset }}"
        fi
    else
        echo -e "{{ c_gray }}  ↳ 初始状态无修改，无需恢复。{{ c_reset }}"
    fi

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

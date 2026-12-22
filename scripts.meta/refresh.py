"""Run the dotfiles maintenance recipes from the repository root."""

import fcntl
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import uuid


ZSH = Path('zsh.user/.config/zsh')
LOCKFILE = Path('nvim.config/nvim/lazy-lock.json')
PACKAGES = Path('packages.meta')
SOURCE_ROOT = Path.home() / 'Source'
EXPORTS = {
    PACKAGES / 'pacman.txt': ['pacman', '-Qqe'],
    PACKAGES / 'npm.txt': ['npm', 'list', '-g', '--depth=0'],
    PACKAGES / 'uv.txt': ['uv', 'tool', 'list'],
    PACKAGES / 'pip.txt': ['pip', 'list'],
}
INIT = {
    ZSH / 'fzf.zsh': ['fzf', '--zsh'],
    ZSH / 'starship.zsh': ['starship', 'init', 'zsh'],
    ZSH / 'zoxide.zsh': ['zoxide', 'init', 'zsh'],
}


def step(number, title):
    print(f'\n▶ [{number}/6] {title}')


def git(*args):
    return subprocess.check_output(['git', *args], text=True).rstrip('\n')


def run(*args, **kwargs):
    subprocess.run(args, check=True, **kwargs)


def check_idle():
    for name in ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'BISECT_LOG',
                 'rebase-merge', 'rebase-apply', 'sequencer'):
        if (git_dir / name).exists():
            raise RuntimeError(f'检测到未完成的 Git 操作 {name}，请先处理 git status。')
    if git('ls-files', '-u'):
        raise RuntimeError('请先解决 Git 冲突。')


def status(*paths):
    return git('status', '--porcelain', '-uall', '--ignore-submodules=none', '--', *paths)


def check_clean():
    changes = status().splitlines()
    if not git('ls-files', '--', 'scripts.meta/refresh.py'):
        changes = [line for line in changes if line != '?? scripts.meta/refresh.py']
    if changes:
        raise RuntimeError(f'工作区有额外改动，停止同步。\n' + '\n'.join(changes))


def branch():
    name = git('branch', '--show-current')
    if not name:
        raise RuntimeError('当前 HEAD 游离，请先切换到本地分支。')
    return name


def upstream(local):
    target = git('for-each-ref', '--format=%(upstream:remotename) %(upstream:remoteref)',
                 f'refs/heads/{local}')
    remote, _, ref = target.partition(' ')
    if not remote or remote == '.' or ref != f'refs/heads/{local}':
        raise RuntimeError(f'请为 {local} 配置同名远端上游分支。')
    return remote, ref


def protect(local):
    step(1, '检查并保护工作区状态')
    if state.exists():
        raise RuntimeError('有待恢复的备份，请检查 git stash list 并执行 just restore。')
    if not status():
        print('  ↳ 工作区干净。')
        return
    # Save the unique marker before Git starts so an interrupted push is recoverable.
    marker = 'WOTS_AUTO_STASH_' + uuid.uuid4().hex
    state.write_text(f'{local} {marker}')
    print(f'  ↳ 备份暂存区、工作区和未跟踪文件 {marker}')
    stash = ['git', 'stash', 'push', '-q', '--include-untracked', '-m', marker]
    if not git('ls-files', '--', 'scripts.meta/refresh.py'):
        stash.extend(['--', '.', ':(exclude)scripts.meta/refresh.py'])
    run(*stash)
    oid = find_stash(marker)
    state.write_text(f'{local} {oid}')
    print(f'  ↳ 已备份 {oid}')
    check_clean()


def find_stash(marker):
    for line in git('stash', 'list', '--format=%H %gs').splitlines():
        oid, _, subject = line.partition(' ')
        if subject.endswith(': ' + marker):
            return oid
    raise RuntimeError(f'找不到 {marker}，请检查 git status 和 git stash list。')


def restore():
    step(6, '恢复工作区和暂存区')
    if not state.exists():
        print('  ↳ 无待恢复的备份。')
        return
    local, saved = state.read_text().split()
    oid = find_stash(saved) if saved.startswith('WOTS_AUTO_STASH_') else saved
    print(f'  ↳ 恢复 {oid}')
    check_idle()
    if branch() != local:
        raise RuntimeError(f'请切回 {local} 后执行 just restore。')
    try:
        run('git', 'stash', 'apply', '--index', '-q', oid)
    except subprocess.CalledProcessError:
        # Applying a stash can succeed partially. Never replay it automatically.
        raise RuntimeError(f'恢复可能只完成了一部分。备份 {oid} 已保留，请检查 git status 和 git stash list。') from None
    state.unlink()
    # An unrelated stash may have been created during refresh.
    if git('stash', 'list', '-1', '--format=%H') == oid:
        run('git', 'stash', 'drop', '-q', 'stash@{0}')
    else:
        print(f'  ↳ stash 栈已变化，保留已恢复的备份 {oid}。')
    print('  ↳ 工作区已恢复。')


def check_ignored():
    added = git('diff', '--no-renames', '--name-only', '-z', '--diff-filter=A', 'HEAD', 'FETCH_HEAD')
    if not added:
        return
    # Git can silently overwrite ignored files, including a directory replaced by a file.
    ignored = git('ls-files', '-oz', '--ignored', '--exclude-standard')
    files = set(ignored.split('\0'))
    for name in added.rstrip('\0').split('\0'):
        path = Path(name)
        if name in files or any(str(p) in files for p in path.parents) or path.is_dir():
            raise RuntimeError(f'远端新增路径会覆盖本地文件，请先处理 {name}')


def sync(local, remote, ref):
    step(5, f'同步 {local} 到 {remote}/{local}')
    check_idle()
    check_clean()
    if branch() != local or upstream(local) != (remote, ref):
        raise RuntimeError('分支或上游已变化，停止同步。')
    run('git', 'fetch', '--no-tags', remote, ref)
    check_ignored()
    try:
        run('git', 'rebase', '--no-autostash', 'FETCH_HEAD')
    except (subprocess.CalledProcessError, KeyboardInterrupt):
        if any((git_dir / name).exists() for name in ('rebase-merge', 'rebase-apply')):
            print('  ↳ 正在中止本次 rebase ...')
            run('git', 'rebase', '--abort')
        raise
    check_idle()
    check_clean()
    if branch() != local:
        raise RuntimeError('分支已变化，停止推送。')
    run('git', 'push', remote, f'HEAD:{ref}')
    print('  ↳ 远端同步成功。')


# Keep lazy.nvim writes in a temporary lockfile until all tasks have succeeded.
LAZY_SYNC = """
local config = require('lazy.core.config')
config.options.lockfile = vim.env.WOTS_LAZY_LOCK
require('lazy').sync({wait = true, show = false})
for _, plugin in pairs(config.plugins) do
  for _, task in ipairs(plugin._.tasks or {}) do
    if task:has_errors() then error('Lazy sync failed: ' .. plugin.name) end
  end
end
"""


def lazy_sync():
    with tempfile.TemporaryDirectory() as directory:
        lock = Path(directory) / LOCKFILE.name
        if LOCKFILE.exists():
            shutil.copyfile(LOCKFILE, lock)
        lua = 'local ok, err = pcall(function() ' + LAZY_SYNC + ' end) '
        lua += 'if not ok then print(err) vim.cmd("cquit 1") end'
        result = subprocess.run(['nvim', '--headless', '+lua ' + lua, '+qa'],
                                env=dict(os.environ, WOTS_LAZY_LOCK=str(lock)),
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if result.returncode:
            print(result.stdout.decode(errors='replace'), file=sys.stderr)
            result.check_returncode()
        data = lock.read_bytes()
        if not isinstance(json.loads(data), dict):
            raise RuntimeError('Lazy 锁文件格式异常。')
        return data


def update(warnings):
    step(2, '更新系统包与开发环境')
    failed = []
    home = Path.home()
    if any((home / path).is_file() for path in ('.local/share/zinit/zinit.git/zinit.zsh', '.zinit/bin/zinit.zsh')):
        print('  ↳ 更新 Zinit')
        run('zsh', '-ic', 'zinit update --all')
    for tool, args in [
        ('yay', ['yay', '-Syu', '--noconfirm']),
        ('flutter', ['flutter', 'upgrade']),
        ('pkgfile', ['sudo', 'pkgfile', '--update']),
        ('npm', ['sudo', 'npm', 'install', '-g', 'aicommit2']),
        ('komorebic.exe', ['komorebic.exe', 'fetch-app-specific-configuration']),
    ]:
        if not shutil.which(tool):
            print(f'  ↳ 未安装，跳过 {tool}')
            continue
        print('  ↳', ' '.join(args))
        if tool == 'npm':
            with subprocess.Popen(args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  text=True, errors='replace') as proc:
                for line in proc.stdout:
                    print(line, end='')
                    if 'install scripts blocked' in line:
                        warnings.append('npm 拦截了安装脚本，请检查上方 npm 输出。')
                code = proc.wait()
        else:
            code = subprocess.call(args)
        if code:
            failed.append(f'{tool} ({code})')
    if failed:
        raise RuntimeError('更新失败：' + ', '.join(failed))
    refresh_projects(failed)
    if failed:
        raise RuntimeError('项目依赖刷新失败：' + ', '.join(failed))
    outputs = generate(INIT)
    if shutil.which('nvim'):
        print('  ↳ 同步 Neovim 插件')
        outputs[LOCKFILE] = lazy_sync()
    return outputs


def refresh_projects(failed):
    if not SOURCE_ROOT.is_dir():
        return
    projects = {}
    excluded = {'.git', '.gradle', '.dart_tool', 'build', 'node_modules', 'target', 'vendor'}
    for directory, names, files in os.walk(SOURCE_ROOT, followlinks=False):
        names[:] = [name for name in names if name not in excluded]
        root = Path(directory)
        if 'gradlew' in files:
            projects.setdefault(root, set()).add('gradle')
        if 'pubspec.yaml' in files:
            projects.setdefault(root, set()).add('flutter')
    for root, kinds in sorted(projects.items()):
        if 'gradle' in kinds:
            wrapper = root / 'gradlew'
            if not os.access(wrapper, os.X_OK):
                failed.append(f'{root}: gradlew 不可执行')
                continue
            print(f'  ↳ 刷新 Gradle 依赖 {root}')
            tasks = ['dependencies']
            for directory, names, files in os.walk(root, followlinks=False):
                names[:] = [name for name in names if name not in excluded]
                module = Path(directory)
                if module != root and {'build.gradle', 'build.gradle.kts'} & set(files):
                    project_path = ':'.join(module.relative_to(root).parts)
                    tasks.append(f':{project_path}:dependencies')
            result = subprocess.run([str(wrapper), '--refresh-dependencies', *tasks], cwd=root)
            if result.returncode:
                failed.append(f'{root}: Gradle 依赖刷新退出码 {result.returncode}')
        if 'flutter' in kinds:
            if not shutil.which('flutter'):
                failed.append(f'{root}: 未安装 Flutter')
                continue
            print(f'  ↳ 按锁文件获取 Flutter 依赖 {root}')
            result = subprocess.run(['flutter', 'pub', 'get', '--enforce-lockfile'], cwd=root)
            if result.returncode:
                failed.append(f'{root}: Flutter 依赖刷新退出码 {result.returncode}')


def generate(commands):
    outputs = {}
    for path, args in commands.items():
        if not shutil.which(args[0]):
            print(f'  ↳ 未安装，跳过 {args[0]}')
            continue
        data = subprocess.check_output(args)
        if not data.strip() and args[0] != 'uv':
            raise RuntimeError(f'{args[0]} 输出为空，保留原文件 {path}')
        outputs[path] = data
    return outputs


def write_file(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as output:
        temp = Path(output.name)
        try:
            output.write(data)
            output.close()
            if path.exists():
                shutil.copymode(path, temp)
            else:
                temp.chmod(0o644)
            temp.replace(path)
        finally:
            temp.unlink(missing_ok=True)


def save(outputs, commit):
    dirty = status(*outputs) if outputs else ''
    if dirty:
        raise RuntimeError(f'生成目标有本地改动，请先检查。\n{dirty}')
    original = {}
    for path, data in outputs.items():
        if path.is_symlink() or path.resolve() != Path.cwd() / path:
            raise RuntimeError(f'生成路径包含符号链接 {path}')
        if not path.exists():
            if subprocess.call(['git', 'check-ignore', '-q', '--', path]) == 0:
                raise RuntimeError(f'生成路径被 Git 忽略 {path}')
            original[path] = None
        elif path.read_bytes() != data:
            original[path] = path.read_bytes()
    if not original:
        print('  ↳ 生成文件无变更。')
        return
    paths = list(original)
    title = 'chore(sync): auto-update dependencies (' + time.strftime('%F %T') + ')'
    description = 'Generated files:\n' + '\n'.join(f'- {path}' for path in paths)
    print(description)
    head = git('rev-parse', 'HEAD')
    try:
        for path in paths:
            write_file(path, outputs[path])
        if commit:
            new = [path for path in paths if original[path] is None]
            if new:
                run('git', 'add', '--intent-to-add', '--', *new)
            run('git', 'commit', '--only', '-m', title, '-m', description, '--', *paths)
    except (Exception, KeyboardInterrupt):
        if git('rev-parse', 'HEAD') == head:
            for path, previous in original.items():
                if path.is_file() and path.read_bytes() == outputs[path]:
                    if previous is None:
                        run('git', 'restore', '--staged', '--', path)
                        path.unlink()
                    else:
                        write_file(path, previous)
        raise


def clean(warnings):
    step(4, '清理开发缓存')
    operations = [
        ('pixi', ['pixi', 'clean', 'cache', '-y']),
        ('uv', ['uv', 'cache', 'prune']),
        ('pip', ['pip', 'cache', 'purge']),
        ('go', ['go', 'clean', '-cache']),
        ('bun', ['bun', 'pm', 'cache', 'prune']),
        ('pnpm', ['pnpm', 'store', 'prune']),
        ('npm', ['npm', 'cache', 'clean', '--force']),
    ]
    for tool, args in operations:
        if not shutil.which(tool):
            continue
        print('  ↳', ' '.join(args))
        try:
            run(*args)
        except subprocess.CalledProcessError as error:
            warnings.append(f'{tool} 缓存清理失败，退出码 {error.returncode}')
    for recipe in ('clean-pkg-tmp', 'clean-gradle', 'clean-android'):
        result = subprocess.run(['just', recipe], check=False)
        if result.returncode:
            warnings.append(f'{recipe} 清理失败，退出码 {result.returncode}')


def refresh():
    warnings = []
    try:
        local = branch()
        remote, ref = upstream(local)
        check_idle()
        with open(git_dir / 'wots-refresh.lock', 'w') as lock:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            failure = None
            try:
                protect(local)
                outputs = update(warnings)
                step(3, '导出元数据并收集系统自动变更')
                outputs.update(generate(EXPORTS))
                save(outputs, commit=True)
                clean(warnings)
                sync(local, remote, ref)
            except (Exception, KeyboardInterrupt) as error:
                failure = error
            try:
                restore()
            except (Exception, KeyboardInterrupt) as error:
                failure = RuntimeError(f'{failure}；工作区恢复失败：{error}' if failure else str(error))
            if failure:
                raise failure
    except BlockingIOError:
        raise RuntimeError('已有 refresh 正在运行。') from None
    for warning in warnings:
        print('⚠ ' + warning, file=sys.stderr)
    print('\n可选清理，按需手动运行')
    print('  just clean-trash')
    print('  just clean-scoop-apps   清理当前用户 Scoop 旧版本')
    print('  just clean-scoop-global 清理 Scoop 全局应用，需要管理员权限')
    print('  just update-android-sdk 更新 Android SDK 组件并确认许可')
    print('  just clean-downloads / clean-pub / clean-playwright')
    print('  just clean-report')
    print('\n=== Refresh done at ' + time.strftime('%H:%M:%S') + ' ===')


def main():
    global git_dir, state
    git_dir = Path(git('rev-parse', '--absolute-git-dir'))
    state = git_dir / 'wots-refresh-state'
    action = sys.argv[1] if len(sys.argv) > 1 else 'refresh'
    if action == 'refresh':
        refresh()
    elif action == 'protect':
        local = branch()
        check_idle()
        protect(local)
    elif action == 'restore':
        restore()
    elif action == 'update':
        update([])
    elif action == 'backup':
        save(generate(EXPORTS), commit=True)
    elif action == 'sync':
        local = branch()
        remote, ref = upstream(local)
        sync(local, remote, ref)
    else:
        raise RuntimeError(f'未知操作 {action}')


if __name__ == '__main__':
    try:
        main()
    except (Exception, KeyboardInterrupt) as error:
        print(f'\n✗ {error}', file=sys.stderr)
        sys.exit(1)

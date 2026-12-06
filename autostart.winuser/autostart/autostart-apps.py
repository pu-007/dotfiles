import asyncio
import ctypes
from ctypes import wintypes
import logging
from pathlib import Path
import subprocess
from dataclasses import dataclass
from time import time
from typing import Union

# ==========================================
# 1. 日志配置 (每次启动覆写同目录 autostart.log)
# ==========================================

LOG_FILE = Path(__file__).resolve().parent / "autostart.log"

logging.basicConfig(
    filename=LOG_FILE,
    filemode="w",
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(message)s",
    datefmt="%H:%M:%S",
    encoding="utf-8",
)
logger = logging.getLogger("autostart")

# ==========================================
# 2. Win32 API 轻量封装 (零第三方依赖)
# ==========================================

user32 = ctypes.windll.user32
shell32 = ctypes.windll.shell32

WM_CLOSE = 0x0010
SW_SHOWNORMAL = 1
SW_MINIMIZE = 6

WNDENUMPROC = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)

user32.IsWindowVisible.argtypes = [wintypes.HWND]
user32.IsWindowVisible.restype = wintypes.BOOL
user32.GetWindowTextLengthW.argtypes = [wintypes.HWND]
user32.GetWindowTextLengthW.restype = ctypes.c_int
user32.GetWindowTextW.argtypes = [wintypes.HWND, wintypes.LPWSTR, ctypes.c_int]
user32.GetWindowTextW.restype = ctypes.c_int
user32.PostMessageW.argtypes = [
    wintypes.HWND,
    wintypes.UINT,
    wintypes.WPARAM,
    wintypes.LPARAM,
]
user32.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]
shell32.ShellExecuteW.argtypes = [
    wintypes.HWND,
    wintypes.LPCWSTR,
    wintypes.LPCWSTR,
    wintypes.LPCWSTR,
    wintypes.LPCWSTR,
    ctypes.c_int,
]
shell32.ShellExecuteW.restype = ctypes.c_ssize_t


def _find_windows_by_title(target: str) -> list[int]:
    """不区分大小写，查找所有包含目标标题的可见窗口句柄"""
    # WARN: 此处为子串模糊匹配，若后续手动重跑脚本，标题包含关键词的浏览器或编辑器窗口可能被误关
    matched: list[int] = []
    target_lower = target.lower()

    def _enum_cb(hwnd, _lparam):
        if user32.IsWindowVisible(hwnd):
            length = user32.GetWindowTextLengthW(hwnd)
            if length > 0:
                buf = ctypes.create_unicode_buffer(length + 1)
                user32.GetWindowTextW(hwnd, buf, length + 1)
                if target_lower in buf.value.lower():
                    matched.append(hwnd)
        return True

    user32.EnumWindows(WNDENUMPROC(_enum_cb), 0)
    return matched


def _operate_windows(hwnds: list[int], action: str):
    for hwnd in hwnds:
        if action == "close":
            user32.PostMessageW(hwnd, WM_CLOSE, 0, 0)
        else:
            user32.ShowWindow(hwnd, SW_MINIMIZE)


# ==========================================
# 3. 任务类型定义 (Task Definitions)
# ==========================================


@dataclass
class AppLaunch:
    """定义一个应用程序启动任务"""

    cmd: Union[str, list[str]]
    cwd: str | None = None
    hide_window: bool = True
    use_shell: bool = False
    # 新增：绑定启动后的窗口管理。例如填入 "豆包"，程序启动后会自动去寻找并关闭该窗口
    after_launch_close: str | None = None
    wait_window_timeout: float = 15.0


@dataclass
class WindowAction:
    """定义一个独立的窗口管理任务（针对非本脚本直接启动的窗口）"""

    title: str
    action: str = "close"  # "close" 或 "minimize"
    timeout: float = 15.0


# ==========================================
# 4. 核心执行引擎与调度器 (Core Engine)
# ==========================================


async def manage_window_by_title(
    title: str, action: str = "close", timeout: float = 10.0, interval: float = 0.5
) -> bool:
    """循环检测并操作目标窗口"""
    end_time = time() + timeout
    try:
        while time() <= end_time:
            hwnds = await asyncio.to_thread(_find_windows_by_title, title)
            if hwnds:
                await asyncio.to_thread(_operate_windows, hwnds, action)
                logger.info(f"窗口操作成功 [{title}] -> {action} (数量: {len(hwnds)})")
                return True
            await asyncio.sleep(interval)
        logger.warning(f"窗口等待超时 [{title}] ({timeout}s)")
    except Exception:
        logger.exception(f"窗口操作异常 [{title}]")
    return False


async def execute_app_launch(config: AppLaunch):
    """处理 AppLaunch 任务，包含程序启动和关联的窗口处理"""
    cmd_name = config.cmd[0] if isinstance(config.cmd, list) else config.cmd

    def _start_process():
        try:
            if config.use_shell:
                if isinstance(config.cmd, list):
                    target = config.cmd[0]
                    params = subprocess.list2cmdline(config.cmd[1:]) or None
                else:
                    target = config.cmd
                    params = None
                ret = shell32.ShellExecuteW(
                    None, "open", target, params, config.cwd, SW_SHOWNORMAL
                )
                if ret <= 32:
                    logger.error(f"Shell 启动失败 [{cmd_name}]: 错误码 {ret}")
                else:
                    logger.info(f"Shell 启动成功 [{cmd_name}]")
                return

            flags = 0
            startupinfo = None
            if config.hide_window:
                # 单独使用 CREATE_NO_WINDOW，让子进程（如 nvidia-smi）继承隐藏控制台
                flags = subprocess.CREATE_NO_WINDOW
                startupinfo = subprocess.STARTUPINFO()
                startupinfo.dwFlags |= subprocess.STARTF_USESHOWWINDOW
                startupinfo.wShowWindow = subprocess.SW_HIDE

            subprocess.Popen(
                config.cmd,
                shell=False,
                close_fds=True,
                cwd=config.cwd,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                creationflags=flags,
                startupinfo=startupinfo,
            )
            logger.info(f"启动成功 [{cmd_name}]")
        except Exception as e:
            logger.error(f"启动失败 [{cmd_name}]: {e}")

    # 1. 触发底层启动
    await asyncio.to_thread(_start_process)

    # 2. 如果配置了启动后关闭窗口，立刻开始非阻塞监听
    if config.after_launch_close:
        await manage_window_by_title(
            config.after_launch_close, "close", config.wait_window_timeout
        )


async def main():
    """按既定顺序分阶段执行，保证稳定性"""
    start_ts = time()
    logger.info("=== 开机自启动脚本开始执行 ===")

    await asyncio.gather(*(execute_app_launch(task) for task in STARTUP_TASKS))
    await asyncio.gather(
        *(
            manage_window_by_title(task.title, task.action, task.timeout)
            for task in ACTION_TASKS
        )
    )
    await asyncio.gather(*(execute_app_launch(task) for task in POST_STARTUP_TASKS))

    logger.info(f"=== 全部任务执行完毕，总耗时 {time() - start_ts:.2f}s ===")


# ==========================================
# 5. 配置区 (日常编辑直接改这里)
# ==========================================

STARTUP_TASKS: list[AppLaunch] = [
    # Filee
    # ---------------- 娇贵 GUI 软件 (Shell启动) ----------------
    AppLaunch(
        cmd=r"C:\Program Files\Quicker\Quicker.exe",
        cwd=r"C:\Program Files\Quicker",
        use_shell=True,
    ),
    AppLaunch(
        cmd=r"C:\Users\zion\Apps\Controller Companion\ControllerCompanion.exe",
        cwd=r"C:\Users\zion\Apps\Controller Companion",
        use_shell=True,
    ),
    AppLaunch(
        cmd=r"C:\Users\zion\Apps\InputTip\InputTip.bat",
        cwd=r"C:\Users\zion\Apps\InputTip",
        use_shell=True,
    ),
    # ---------------- 带随附动作的软件 (启动后自动关闭窗口) ----------------
    AppLaunch(
        cmd=r"C:\Users\zion\AppData\Local\Doubao\Application\Doubao.exe",
        after_launch_close="豆包",
        wait_window_timeout=15.0,
    ),
    AppLaunch(
        cmd=[r"C:\Program Files (x86)\滴答清单\TickTick.exe", "-hide"],
        after_launch_close="滴答清单",
        wait_window_timeout=15.0,
    ),
    AppLaunch(
        cmd=[r"C:\Program Files\Rayburst\rayburst.exe", "--autostart"],
    ),
    # ---------------- 普通后台/命令行软件 ----------------
    AppLaunch(
        cmd=r"C:\ProgramData\chocolatey\lib\eartrumpet\tools\EarTrumpet\EarTrumpet.exe"
    ),
    AppLaunch(r"C:\Users\zion\scoop\apps\window-switcher\current\window-switcher.exe"),
    AppLaunch(r"C:\Users\zion\AppData\Local\TieZ\tiez-app.exe"),
    AppLaunch(r"C:\Program Files\flomo\flomo.exe"),
    AppLaunch(["wt.exe", "-w", "_quake", "-p", "Arch_quake"]),
    AppLaunch([r"C:\Program Files\komorebi\bin\komorebic-no-console.exe", "start"]),
    AppLaunch(
        [
            r"C:\Users\zion\apps\NeoCapsLockX\AutoHotkey\AutoHotkeyU64.exe",
            r"C:\Users\zion\apps\NeoCapsLockX\CapsLockX.ahk",
        ]
    ),
    AppLaunch(r"C:\Program Files\YASB\yasb.exe"),
    AppLaunch(
        r"C:\Users\zion\scoop\apps\memreduct\current\memreduct.exe",
        after_launch_close="Mem Reduct",
    ),
    AppLaunch(r"C:\Users\zion\AppData\Roaming\AltSnap\AltSnap.exe"),
    AppLaunch(r"C:\Users\zion\Apps\SnowAir\SnowAir-Lite.exe"),
    AppLaunch([r"C:\Program Files (x86)\Stardock\Fences\Fences.exe", "/startup"]),
    # WARN: 路径包含驱动哈希，声卡驱动更新后可能失效（届时看 autostart.log）
    AppLaunch(
        r"C:\Windows\System32\DriverStore\FileRepository\realtekservice.inf_amd64_26f0df01c9da165d\RtkAudUService64.exe"
    ),
    # WARN: 路径包含 WinGet 包名，软件大版本更新后可能失效
    AppLaunch(
        r"C:\Users\zion\AppData\Local\Microsoft\WinGet\Packages\Martchus.syncthingtray_Microsoft.Winget.Source_8wekyb3d8bbwe\syncthingtray.exe"
    ),
    AppLaunch(r"C:\Users\zion\Apps\FlowWheel\FlowWheel.exe"),
    AppLaunch(
        [
            r"C:\Program Files\Google\Chrome\Application\chrome.exe",
            "--no-startup-window",
            "/prefetch:5",
        ]
    ),
    AppLaunch([r"C:\Program Files\Tailscale\tailscale-ipn.exe"]),
    # Clash Verge autostart by itself
    AppLaunch(r"C:\Users\zion\AppData\Local\Programs\ZTools\ZTools.exe"),
    AppLaunch([r"C:\Users\zion\AppData\Local\Programs\magpie\magpie.exe", "tray"]),
    AppLaunch(
        r"C:\Users\zion\Apps\Everything\Everything.exe",
        cwd=r"C:\Users\zion\Apps\Everything",
    ),
    AppLaunch(
        [
            r"llama-swap",
            "--config",
            r"C:\Users\zion\Apps\llm\config.yaml",
            "--listen",
            r"127.0.0.1:8080",
        ]
    ),
    AppLaunch(
        [
            r"C:\Program Files (x86)\PasteIntoFile\PasteIntoFile.exe",
            "tray",
        ]
    ),
    AppLaunch([r"C:\Program Files\Filee\Filee.exe", "--background"]),
]

# ---------------- 独立窗口管理任务 (在 STARTUP_TASKS 之后执行) ----------------
ACTION_TASKS: list[WindowAction] = [
    WindowAction(title="archlinux", action="close", timeout=15.0),
    WindowAction(title="CapsLockX", action="close", timeout=15.0),
]

# ---------------- 后置启动任务 (在窗口清理完成后执行，防冲突) ----------------
POST_STARTUP_TASKS: list[AppLaunch] = [
    AppLaunch(
        cmd=[
            r"C:\Users\zion\AppData\Local\Programs\AutoHotkey\v2\AutoHotkey64.exe",
            r"C:\Users\zion\autostart\wechat_auto_login.ahk",
        ],
        hide_window=True,
    ),
]


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except Exception:
        logger.exception("主调度器发生未捕获异常")

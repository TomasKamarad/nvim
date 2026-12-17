import datetime
import getpass
import os
from kitty.boss import get_boss
from kitty.fast_data_types import Screen, get_options
from kitty.tab_bar import DrawData, ExtraData, TabBarData, as_rgb

opts = get_options()

# Exact match with kitty.conf background (#141622)
BG = as_rgb(0x141622)
ACTIVE_FG = as_rgb(0xFFFFFF)
INACTIVE_FG = as_rgb(0x7982A9)
SEPARATOR_FG = as_rgb(0x414868)

# Smooth capsule pill palette
PILL_1_BG = as_rgb(0xFF5572)   # Coral Red (active app)
PILL_2_BG = as_rgb(0x3EF08E)   # Emerald Green (user)
PILL_3_BG = as_rgb(0x00E5FF)   # Electric Cyan (date & time)
PILL_DARK_FG = as_rgb(0x0B0D14)
PILL_TEXT_BG = as_rgb(0x24283B)
PILL_TEXT_FG = as_rgb(0xE6EDFF)

USER = getpass.getuser()


def _win_exe(win) -> str:
    try:
        if win and win.child:
            fg = win.child.foreground_processes
            if fg and fg[0].get("cmdline"):
                return os.path.basename(fg[0]["cmdline"][0])
            if win.child.argv:
                return os.path.basename(win.child.argv[0])
    except Exception:
        pass
    return "bash"


def _get_active_exe() -> str:
    try:
        boss = get_boss()
        if boss and boss.active_window:
            return _win_exe(boss.active_window)
    except Exception:
        pass
    return "bash"


def _get_center_items(fallback_tab: TabBarData) -> list[tuple[str, bool]]:
    """Safely collect [(label, is_focused), ...] for all panels across tabs."""
    items: list[tuple[str, bool]] = []
    try:
        boss = get_boss()
        if not (boss and boss.active_tab_manager):
            return [(f"1 {fallback_tab.title}", fallback_tab.is_active)]

        active_win = boss.active_window
        tabs = list(boss.active_tab_manager.tabs)
        multi_tab = len(tabs) > 1

        for t_idx, t in enumerate(tabs, start=1):
            wins = list(t.windows)
            for w_idx, w in enumerate(wins, start=1):
                exe = _win_exe(w)
                is_focused = (w == active_win)
                if multi_tab and len(wins) > 1:
                    label = f"{t_idx}.{w_idx} {exe}"
                elif multi_tab:
                    label = f"{t_idx} {exe}"
                else:
                    label = f"{w_idx} {exe}"
                items.append((label, is_focused))
    except Exception:
        pass

    return items or [(f"1 {fallback_tab.title}", fallback_tab.is_active)]


def _get_right_cells() -> list[tuple[int, int, str]]:
    exe = _get_active_exe()
    now = datetime.datetime.now().strftime("%a %d %b • %H:%M")

    # fg = pill color, bg = tab bar BG for smooth rounded caps
    return [
        # Pill 1: Active command
        (PILL_1_BG, BG, "\ue0b6"),
        (PILL_DARK_FG, PILL_1_BG, "❯ "),
        (PILL_TEXT_FG, PILL_TEXT_BG, f" {exe} "),
        (PILL_TEXT_BG, BG, "\ue0b4"),
        (BG, BG, " "),
        # Pill 2: User
        (PILL_2_BG, BG, "\ue0b6"),
        (PILL_DARK_FG, PILL_2_BG, "@ "),
        (PILL_TEXT_FG, PILL_TEXT_BG, f" {USER} "),
        (PILL_TEXT_BG, BG, "\ue0b4"),
        (BG, BG, " "),
        # Pill 3: Live Date & Time
        (PILL_3_BG, BG, "\ue0b6"),
        (PILL_DARK_FG, PILL_3_BG, "◷ "),
        (PILL_TEXT_FG, PILL_TEXT_BG, f" {now} "),
        (PILL_TEXT_BG, BG, "\ue0b4"),
    ]


def draw_tab(
    draw_data: DrawData,
    screen: Screen,
    tab: TabBarData,
    before: int,
    max_title_length: int,
    index: int,
    is_last: bool,
    extra_data: ExtraData,
) -> int:
    # Wait until the final tab so the entire bar renders in one clean pass
    if not is_last:
        return screen.cursor.x

    # 1. Draw the centered panel/tab list
    items = _get_center_items(tab)
    total_width = sum(len(lbl) for lbl, _ in items) + max(0, (len(items) - 1) * 3)
    pad = max(0, (screen.columns - total_width) // 2 - screen.cursor.x)

    screen.cursor.bg = BG
    screen.cursor.fg = BG
    if pad > 0:
        screen.draw(" " * pad)

    for i, (label, is_focused) in enumerate(items):
        if i > 0:
            screen.cursor.bg = BG
            screen.cursor.fg = SEPARATOR_FG
            screen.draw(" • ")

        screen.cursor.bg = BG
        screen.cursor.fg = ACTIVE_FG if is_focused else INACTIVE_FG
        screen.cursor.bold = is_focused
        screen.draw(label)
        screen.cursor.bold = False

    # 2. Draw right-aligned smooth pills in the same pass
    right_cells = _get_right_cells()
    right_width = sum(len(text) for _, _, text in right_cells)
    gap = screen.columns - screen.cursor.x - right_width - 1

    if gap >= 1:
        screen.cursor.bg = BG
        screen.cursor.fg = BG
        screen.draw(" " * gap)

        for fg, bg, text in right_cells:
            screen.cursor.fg = fg
            screen.cursor.bg = bg
            screen.draw(text)

    return screen.cursor.x

#!/usr/bin/env python3
"""Screenshot a page at desktop (1280) and phone (390) widths so you can look at it before shipping.

Usage:  python3 render_check.py page.html [--dark] [--size WxH ...] [--out DIR] [--tall PX]

Writes <name>.desktop.png and <name>.phone.png (plus .dark variants with --dark), and
<name>.<W>x<H>.png for each --size. Animations are rendered with reduced motion, so a fade-in
doesn't leave the shot half-transparent.

Backends, in order:
  1. Playwright + Chromium, if installed: full-page shots, and it also reports horizontal
     overflow at each width and any console errors.
       pip install playwright && python3 -m playwright install chromium
  2. Headless Chrome/Chromium already on the machine (nothing to install): fixed-height shots
     (default 3000 px tall), no overflow or console report. Look for overflow by eye.
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import quote

CHROME_CANDIDATES = [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    "google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "chrome", "msedge",
]

MIN_WINDOW = 520  # headless Chrome's practical minimum window width

# Blink's preferred colour scheme setting: 0 = dark, 1 = light. This emulates
# prefers-color-scheme for the page and every stylesheet it loads.
BLINK_SCHEME = {"dark": 0, "light": 1}


def find_chrome():
    for c in CHROME_CANDIDATES:
        if os.path.isabs(c):
            if os.path.exists(c):
                return c
        elif shutil.which(c):
            return shutil.which(c)
    return None


def out_path(out_dir, stem, label, scheme):
    return os.path.join(out_dir, f"{stem}.{label}" + (".dark" if scheme == "dark" else "") + ".png")


def start_playwright():
    """Return (playwright, browser), or None if Playwright or its browser isn't available.
    Only these setup failures fall back to Chrome; errors while rendering are raised."""
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        return None
    pw = sync_playwright().start()
    try:
        return pw, pw.chromium.launch()
    except Exception:  # browser binary not installed
        pw.stop()
        return None


def with_playwright(pw, browser, page_path, out_dir, stem, schemes, widths):
    url = Path(page_path).as_uri()
    try:
        for scheme in schemes:
            ctx = browser.new_context(color_scheme=scheme, reduced_motion="reduce")
            pg = ctx.new_page()
            errors = []
            pg.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
            pg.on("pageerror", lambda e: errors.append(str(e)))
            for label, (w, h) in widths.items():
                pg.set_viewport_size({"width": w, "height": h})
                pg.goto(url, wait_until="networkidle")
                pg.wait_for_timeout(500)
                sw, sh, cw, ch = pg.evaluate(
                    "[document.documentElement.scrollWidth, document.documentElement.scrollHeight,"
                    " document.documentElement.clientWidth, document.documentElement.clientHeight]")
                custom = label not in ("desktop", "phone")
                out = out_path(out_dir, stem, label, scheme)
                pg.screenshot(path=out, full_page=not custom)
                flags = []
                if sw > cw:
                    flags.append(f"HORIZONTAL OVERFLOW by {sw - cw}px")
                if custom and sh > ch:
                    flags.append(f"SCROLLS by {sh - ch}px")
                print(f"{out}  viewport {w}x{h}, page {sw}x{sh}" + (("  <-- " + ", ".join(flags)) if flags else ""))
            for e in dict.fromkeys(errors):
                print(f"  console error ({scheme}): {e[:200]}")
            ctx.close()
    finally:
        browser.close()
        pw.stop()


def with_chrome(chrome, page_path, out_dir, stem, schemes, widths, tall):
    """Returns True if every screenshot was written."""
    ok_all = True
    page_dir = os.path.dirname(page_path)
    for scheme in schemes:
        for label, (w, h) in widths.items():
            custom = label not in ("desktop", "phone")
            height = h if custom else tall
            out = out_path(out_dir, stem, label, scheme)
            if os.path.exists(out):
                os.remove(out)  # never report an old image as this run's result
            # Headless Chrome will not make a window narrower than about 500 px, so a phone-width
            # page would silently be laid out wider and cropped. Below that, render the page inside
            # an iframe of the exact width (media queries then see the right width); the shot is
            # MIN_WINDOW wide with the page on the left and grey to its right.
            target, window_w, host = Path(page_path).as_uri(), w, None
            if w < MIN_WINDOW:
                fd, host = tempfile.mkstemp(prefix=".render_check_", suffix=".html", dir=page_dir)
                with os.fdopen(fd, "w", encoding="utf-8") as fh:
                    fh.write(f'<!doctype html><body style="margin:0;background:#888">'
                             f'<iframe src="{quote(os.path.basename(page_path))}" style="border:0;display:block;'
                             f'width:{w}px;height:{height}px;background:#fff"></iframe></body>')
                target, window_w = Path(host).as_uri(), MIN_WINDOW
            # A throwaway profile per launch: never touch the user's real Chrome profile, and let
            # several checks run at once without colliding (a shared profile can crash Chrome).
            profile = tempfile.mkdtemp(prefix="render_check_profile_")
            cmd = [chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                   f"--user-data-dir={profile}", "--no-first-run", "--no-default-browser-check",
                   "--force-prefers-reduced-motion", "--virtual-time-budget=3000",
                   f"--blink-settings=preferredColorScheme={BLINK_SCHEME[scheme]}",
                   f"--window-size={window_w},{height}", f"--screenshot={out}", target]
            try:
                proc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=120)
                ok = proc.returncode == 0 and os.path.exists(out)
                detail = "" if ok else f"  <-- FAILED (exit {proc.returncode}) {proc.stderr.decode(errors='replace').strip()[-200:]}"
            except subprocess.TimeoutExpired:
                ok, detail = False, "  <-- FAILED (timed out after 120 s)"
            finally:
                shutil.rmtree(profile, ignore_errors=True)
                if host:
                    os.remove(host)
            ok_all &= ok
            note = f" (page in a {w}px frame; grey to the right is not the page)" if host and ok else ""
            print(f"{out}  window {w}x{height}{note}{detail}")
    return ok_all


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("page")
    ap.add_argument("--dark", action="store_true", help="also render with prefers-color-scheme: dark")
    ap.add_argument("--out", default=None, help="output directory (default: next to the page)")
    ap.add_argument("--size", action="append", default=[], metavar="WxH",
                    help="extra viewport(s) the brief requires, e.g. 960x760")
    ap.add_argument("--tall", type=int, default=3000, help="capture height for the headless-Chrome fallback")
    a = ap.parse_args()

    page_path = os.path.abspath(a.page)
    if not os.path.isfile(page_path):
        print(f"No such file: {page_path}", file=sys.stderr)
        return 2
    out_dir = a.out or os.path.dirname(page_path)
    os.makedirs(out_dir, exist_ok=True)
    stem = os.path.splitext(os.path.basename(page_path))[0]
    schemes = ["light", "dark"] if a.dark else ["light"]
    widths = {"desktop": (1280, 900), "phone": (390, 844)}
    for s in a.size:
        w, h = (int(x) for x in s.lower().split("x"))
        widths[f"{w}x{h}"] = (w, h)

    started = start_playwright()
    if started:
        with_playwright(*started, page_path, out_dir, stem, schemes, widths)
    else:
        chrome = find_chrome()
        if not chrome:
            print("Neither Playwright nor Chrome/Chromium is available. Install one of:\n"
                  "  pip install playwright && python3 -m playwright install chromium\n"
                  "  or Google Chrome / Chromium", file=sys.stderr)
            return 2
        print(f"Playwright unavailable; using headless Chrome ({chrome}). No overflow or console report.")
        if not with_chrome(chrome, page_path, out_dir, stem, schemes, widths, a.tall):
            return 1
    print("Now view the screenshots and check clipping, washed-out content, hierarchy and readability.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

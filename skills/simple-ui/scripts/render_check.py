#!/usr/bin/env python3
"""Screenshot a page at desktop (1280) and phone (390) widths so you can look at it before shipping.

Usage:  python3 render_check.py page.html [--dark] [--size WxH ...] [--out DIR]

Writes <name>.desktop.png and <name>.phone.png (plus .dark variants with --dark).
Animations are rendered with reduced motion, so fade-ins don't leave the shot washed out
(the lint flags those separately).

Backends, in order:
  1. Playwright + Chromium, if installed: full-page shots, and it also reports horizontal
     overflow at each width and any console errors.
       pip install playwright && python3 -m playwright install chromium
  2. Headless Chrome/Chromium already on the machine (nothing to install): fixed-height shots
     (default 3000 px tall), no overflow or console report. Look for overflow by eye.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile

CHROME_CANDIDATES = [
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    "google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "chrome", "msedge",
]


MIN_WINDOW = 520  # headless Chrome's practical minimum window width


def find_chrome():
    for c in CHROME_CANDIDATES:
        if os.path.isabs(c):
            if os.path.exists(c):
                return c
        elif shutil.which(c):
            return shutil.which(c)
    return None


def with_playwright(page_path, out_dir, stem, schemes, widths):
    from playwright.sync_api import sync_playwright

    with sync_playwright() as p:
        browser = p.chromium.launch()
        for scheme in schemes:
            ctx = browser.new_context(color_scheme=scheme, reduced_motion="reduce")
            pg = ctx.new_page()
            errors = []
            pg.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
            pg.on("pageerror", lambda e: errors.append(str(e)))
            for label, (w, h) in widths.items():
                pg.set_viewport_size({"width": w, "height": h})
                pg.goto("file://" + page_path, wait_until="networkidle")
                pg.wait_for_timeout(500)
                sw, sh, cw, ch = pg.evaluate(
                    "[document.documentElement.scrollWidth, document.documentElement.scrollHeight,"
                    " document.documentElement.clientWidth, document.documentElement.clientHeight]")
                custom = label not in ("desktop", "phone")
                out = os.path.join(out_dir, f"{stem}.{label}" + (".dark" if scheme == "dark" else "") + ".png")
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
        browser.close()


def forced_scheme_copy(page_path, scheme):
    """Headless Chrome ignores colour-scheme flags and follows the OS setting, so write a sibling
    copy whose CSS media queries always pick the requested branch. JS matchMedia() is not covered."""
    with open(page_path, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    on, off = "(min-width: 0px)", "(max-width: 0px)"
    text = re.sub(r"\(\s*prefers-color-scheme\s*:\s*dark\s*\)", on if scheme == "dark" else off, text)
    text = re.sub(r"\(\s*prefers-color-scheme\s*:\s*light\s*\)", off if scheme == "dark" else on, text)
    d, base = os.path.split(page_path)
    tmp = os.path.join(d, f".render_check_{scheme}_{base}")  # same folder so relative assets still load
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write(text)
    return tmp


def with_chrome(chrome, page_path, out_dir, stem, schemes, widths, tall):
    for scheme in schemes:
        src = forced_scheme_copy(page_path, scheme)
        try:
            shoot_chrome(chrome, src, out_dir, stem, scheme, widths, tall)
        finally:
            os.remove(src)


def shoot_chrome(chrome, page_path, out_dir, stem, scheme, widths, tall):
    for label, (w, h) in widths.items():
        custom = label not in ("desktop", "phone")
        height = h if custom else tall
        out = os.path.join(out_dir, f"{stem}.{label}" + (".dark" if scheme == "dark" else "") + ".png")
        # A throwaway profile per launch: never touch the user's real Chrome profile, and let
        # several checks run at once without colliding (a shared profile can crash Chrome).
        profile = tempfile.mkdtemp(prefix="render_check_profile_")
        # Headless Chrome will not make a window narrower than about 500 px, so a phone-width
        # page would silently be laid out wider and cropped. Below that, render the page inside
        # an iframe of the exact width (media queries then see the right width); the shot is
        # MIN_WINDOW wide with the page on the left and grey to its right.
        target, window_w, host = "file://" + page_path, w, None
        if w < MIN_WINDOW:
            host = os.path.join(os.path.dirname(page_path), f".render_check_host_{w}_{os.path.basename(page_path)}")
            with open(host, "w", encoding="utf-8") as fh:
                fh.write(f'<!doctype html><body style="margin:0;background:#888">'
                         f'<iframe src="{os.path.basename(page_path)}" style="border:0;display:block;'
                         f'width:{w}px;height:{height}px;background:#fff"></iframe></body>')
            target, window_w = "file://" + host, MIN_WINDOW
        cmd = [chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars",
               f"--user-data-dir={profile}", "--no-first-run", "--no-default-browser-check",
               "--force-prefers-reduced-motion", "--virtual-time-budget=3000",
               f"--window-size={window_w},{height}", f"--screenshot={out}", target]
        try:
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
        finally:
            shutil.rmtree(profile, ignore_errors=True)
            if host:
                os.remove(host)
        ok = os.path.exists(out)
        note = f" (page in a {w}px frame; grey to the right is not the page)" if host else ""
        print(f"{out}  window {w}x{height}{note}" + ("" if ok else "  <-- FAILED"))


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
    out_dir = a.out or os.path.dirname(page_path)
    os.makedirs(out_dir, exist_ok=True)
    stem = os.path.splitext(os.path.basename(page_path))[0]
    schemes = ["light", "dark"] if a.dark else ["light"]
    widths = {"desktop": (1280, 900), "phone": (390, 844)}
    for s in a.size:
        w, h = (int(x) for x in s.lower().split("x"))
        widths[f"{w}x{h}"] = (w, h)

    try:
        with_playwright(page_path, out_dir, stem, schemes, widths)
    except Exception as exc:  # not installed, or the browser binary is missing
        chrome = find_chrome()
        if not chrome:
            print(f"No Playwright ({exc.__class__.__name__}) and no Chrome/Chromium found. Install one of:\n"
                  "  pip install playwright && python3 -m playwright install chromium\n"
                  "  or Google Chrome / Chromium", file=sys.stderr)
            return 2
        print(f"Playwright unavailable; using headless Chrome ({chrome}). No overflow or console report.")
        with_chrome(chrome, page_path, out_dir, stem, schemes, widths, a.tall)
    print("Now view the screenshots and check clipping, washed-out content, hierarchy and readability.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

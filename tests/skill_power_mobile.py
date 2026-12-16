"""Isolated Chromium HUD smoke test. No saves, sign-in, WebGL or network."""
import argparse
import re
from pathlib import Path

from playwright.sync_api import sync_playwright


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--chrome", help="Optional Chromium binary; default is Playwright's")
    parser.add_argument("--hud", type=Path, help="Override combat JS path in dist/index.html")
    args = parser.parse_args()
    hud = args.hud
    if not hud:
        dist = Path(__file__).resolve().parents[1] / "dist"
        src = re.search(r'src="(combat-v[^"?/]+\.js)', (dist / "index.html").read_text())
        assert src, "pass --hud path/to/combat.js"
        hud = dist / src.group(1)
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=args.chrome, headless=True)
        try:
            page = browser.new_page(viewport={"width": 860, "height": 393}, is_mobile=True, has_touch=True)
            page.route("**/*", lambda route: route.abort())
            errors = []
            page.on("pageerror", lambda error: errors.append(str(error)))
            page.set_content("""
                <div id="game" data-screen="play"><canvas id="canvas"></canvas></div>
                <dialog id="modal"></dialog><div id="loading" hidden></div>
                <div id="interact" hidden></div><script>window.soundOn=false;</script>""")
            page.add_script_tag(path=str(hud))
            page.evaluate("""() => {
                window.casts=[];
                CombatHUD.bind((...args) => casts.push(args));
                window.step = (p, mode='idle') => CombatHUD.state(
                  p,0,0,0,mode,true,2,3,true,'',0,true,0,-1,true,0);
                window.boss = (cd=0) => CombatHUD.bossState(false,100,100,1,2,0,'',true,cd,'琪露诺',true,cd);
                window.locks = () => Object.fromEntries(
                  [...document.querySelectorAll('[data-cast],.combat-heal-btn')]
                    .map(e => [e.dataset.cast ?? 'heal', e.disabled]));
            }""")

            def expect(step, locked):
                locks = page.evaluate("() => { " + step + "; return locks() }")
                assert {k for k, v in locks.items() if v} == set(locked), (step, locks)
                print("PASS", step, ",".join(locked))

            skills = ["laser", "ice", "wind", "moon", "rainbow", "heal", "spark"]
            expect("step(0);boss()", skills)
            expect("step(9)", skills)
            spark = page.locator("[data-cast=spark]")
            # A disabled touch target cannot be tapped via Locator.tap.
            bounds = spark.bounding_box()
            page.touchscreen.tap(bounds["x"] + bounds["width"]/2, bounds["y"] + bounds["height"]/2)
            page.keyboard.press("q")
            assert page.evaluate("casts") == []
            expect("step(9.99)", skills)
            expect("step(10)", ["heal", "spark"])
            page.locator("[data-cast=rainbow]").tap()
            assert page.evaluate("casts") == [["combat", "rainbow"]]
            expect("step(49)", ["heal", "spark"])
            assert "50 P" in page.locator(".combat-heal-btn").get_attribute("title")
            expect("step(50)", ["spark"])
            page.locator(".combat-heal-btn").tap()
            assert page.evaluate("casts")[-1] == ["combat", "heal"]
            expect("step(99)", ["spark"])
            page.touchscreen.tap(bounds["x"] + bounds["width"]/2, bounds["y"] + bounds["height"]/2)
            page.keyboard.press("q")
            assert len(page.evaluate("casts")) == 2
            expect("step(100)", [])
            assert "消耗 100 P" in spark.get_attribute("title")
            assert page.locator(".p-cost-note").text_content() == "火花 -100"
            spark.tap()
            assert page.evaluate("casts")[-1] == ["combat", "spark"]
            page.keyboard.press("q")
            assert page.evaluate("casts")[-2:] == [["combat", "spark"]] * 2
            expect("boss(1.5);step(99.99)", ["ice", "moon", "spark"])
            expect("step(100);boss()", [])
            expect("step(0,'laser')", ["ice", "moon", "wind", "rainbow", "heal", "spark"])
            expect("step(200)", [])
            page.locator("[data-cast=rainbow]").tap()
            assert page.evaluate("casts")[-1] == ["combat", "rainbow"]
            assert len(page.evaluate("casts")) == 5
            assert not errors, errors
            print("PASS Chromium mobile HUD action, no JS exceptions")
        finally:
            browser.close()


if __name__ == "__main__":
    main()

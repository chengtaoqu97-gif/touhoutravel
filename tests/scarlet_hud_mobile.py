"""Offline Web HUD integration: real shipping shell, simulated Godot callback stream."""
import argparse
from pathlib import Path
from urllib.parse import urlparse

from playwright.sync_api import sync_playwright


def run(chrome, dist):
    def local(route):
        url = urlparse(route.request.url)
        path = (dist / url.path.lstrip("/")).resolve()
        if url.hostname != "hud.test" or not path.is_relative_to(dist) or not path.is_file():
            return route.abort()
        if path.name == "app-v30.0.js":
            # Only skip the engine download; use the real title, input and HUD scripts.
            startup = "document.addEventListener('DOMContentLoaded',launch,{once:true});"
            src = path.read_text()
            assert startup in src
            return route.fulfill(body=src.replace(startup, ""), content_type="text/javascript")
        return route.fulfill(path=path)

    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=chrome, headless=True)
        page = browser.new_page(viewport={"width": 800, "height": 360}, is_mobile=True,
                                has_touch=True, device_scale_factor=3)
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.route("**/*", local)
        page.goto("https://hud.test/index.html")
        page.set_default_timeout(6500)
        page.evaluate("""() => {
            window.sent = [];
            soundOn = false;
            Genso.bind((...args) => sent.push(args));
            Genso.startWorld(1);
            slotIsNew = false;
            Genso.ready();
            Genso.location('lake');
            Genso.flightMode(false);
            Genso.telemetry(315,9,0,0);
            Genso.position(111,222,.3);
            Genso.radar('[[117,215,2]]');
            window.update = (mode, p=200, cd=0, prep=0, room='library', learned=3) => {
                const outside = mode === 'outside', fight = mode === 'fight';
                if (!outside) Genso.indoorHud(mode, JSON.stringify({
                    room, skillCd:cd, prep, x:3, y:1, z:7, yaw:1.1, speed:3, phase:3,
                    radar:[[4,3,5],[-1,8,6],[5,-2,fight?2:7]],
                    book:{learned, selected:learned?0:-1, label:'星光', cost:10, cd:0},
                    skills:{laser:true,spark:true,wind:true,ice:true,moon:true,rainbow:true,potion:true}
                }));
                const wait=Math.max(cd,prep);
                Genso.combatState(p,0,wait,wait,'idle',outside||fight||mode==='reading',2,3,
                    true,fight?'帕秋莉·诺蕾姬':'',0,true,wait,-1,true,wait);
                Genso.bossState(fight,50,100,4,2,20,'木符「翠绿风暴」',true,wait,'帕秋莉·诺蕾姬',true,wait);
            };
            update('outside');
        }""")
        page.evaluate("document.fonts.ready")
        assert not errors, errors
        assert page.evaluate("$('#game').classList.contains('touch-mode')")
        page.evaluate("document.getAnimations().filter(a=>Number.isFinite(a.effect.getComputedTiming().endTime)).forEach(a=>a.finish())")

        def layout():
            page.evaluate("document.getAnimations().filter(a=>Number.isFinite(a.effect.getComputedTiming().endTime)).forEach(a=>a.finish())")
            return page.evaluate("""() => [...document.querySelectorAll(
              '#stick,#runTouch,#questPanel,#packQuick,.combat-gauge,[data-cast],#miniMapDock'
            )].map(el => {
              const {x,y,width,height}=el.getBoundingClientRect();
              return [el.id || el.dataset.cast || el.classList[0], ...[x,y,width,height].map(Math.round)];
            })""")

        def commands():
            return page.evaluate("sent.filter(e=>e[0]==='combat').map(e=>e[1])")

        def tap(selector):
            page.locator(selector).tap()

        def visible(selector):
            return page.locator(selector).is_visible()

        def disabled(selector):
            return page.locator(selector).is_disabled()

        expected = layout()
        page.evaluate("""() => {
           window.original = ['combatHUD','runTouch','stick','interact','miniMapDock'].map(id=>document.getElementById(id));
           Genso.flightMode(true);
           Genso.interior_mode(true);
           update('peace',148,0,0,'mansion',0);
           Genso.hint('不动的大图书馆');
        }""")
        assert layout() == expected, (layout(), expected)
        assert visible('#walkTouch') and disabled('#runTouch')
        for selector in ('#flyTouch','#sideSeat','#mountControl','#jumpTouch','.cirno-hud'):
            assert not visible(selector), selector
        assert page.locator(".combat-p-read b").inner_text() == "148"
        assert page.locator(".combat-hp-num").inner_text() == "2/3"
        assert disabled("[data-cast=press]") and disabled(".combat-heal-btn")
        assert page.locator('#mmRegion').inner_text() == "红魔馆"
        assert page.locator('#mmZoom').inner_text() == "34m"
        assert page.locator('#mmCoord').text_content() == "X 3 · Z 7"
        assert page.locator('#flightSpeedValue').text_content() == '11 km/h'
        assert page.locator('#dayLabel').text_content() == '午夜'
        tap('#interact')
        assert page.evaluate("sent.filter(e=>e[0]==='interact').length") == 1
        page.evaluate("update('peace',150,0,0,'feast'); Genso.hint('返回红魔馆')")
        assert page.locator('#mmRegion').inner_text() == '宴会礼厅'
        assert disabled("[data-cast=press]") and disabled("#runTouch")
        print("PASS same DOM layout, mounted entry, telemetry, room radar, hall/feast and interaction")

        # Fog, comic and dialogue all use Godot's own modal canvas.
        page.evaluate("Genso.hint('');Genso.photoMode(true);update('modal')")
        assert not any(visible(s) for s in ['#touchDrive','#combatHUD','#worldHUD','#miniMapDock'])
        assert page.evaluate("document.elementFromPoint(404,312).id") == "canvas"
        page.evaluate("Genso.photoMode(false);update('reading',120,0,0,'library',0)")
        assert not visible(".cirno-hud") and not disabled("[data-cast=press]")
        assert disabled(".combat-auto-btn") and disabled(".combat-heal-btn")
        assert not visible("[data-indoor-cast=book]")
        tap("#runTouch")
        assert page.evaluate("sent.at(-1)") == ["run", True]
        tap("[data-cast=press]")
        assert commands() == ["press", "release"], commands()
        page.evaluate("Genso.photoMode(true);update('modal');Genso.photoMode(false);update('fight',200,0,1.5)")
        assert page.locator('#runTouch').get_attribute("aria-pressed") == "false"
        assert disabled("[data-cast=press]") and disabled("[data-indoor-cast=book]")
        assert visible(".cirno-hud.gate")
        assert page.locator(".cirno-hud strong").inner_text() == "帕秋莉·诺蕾姬"
        assert page.locator(".cirno-hp i").evaluate("b=>b.style.width") == "50%"
        assert layout() == expected, layout()
        page.evaluate("update('fight',99,0,0)")
        assert disabled("[data-cast=spark]") and not disabled(".combat-heal-btn")
        page.evaluate("update('fight',49)")
        assert disabled(".combat-heal-btn") and not disabled("[data-cast=laser]")
        page.evaluate("update('fight',9)")
        assert disabled("[data-indoor-cast=book]") and disabled("[data-cast=rainbow]")
        page.evaluate("update('fight',10)")
        assert not disabled("[data-indoor-cast=book]") and not disabled("[data-cast=rainbow]")
        page.evaluate("update('fight',200,1)")
        assert disabled("[data-cast=rainbow]") and not disabled("[data-indoor-cast=book]")
        assert not disabled("[data-cast=press]")
        print("PASS canvas-only modal, reading attack, sprint reset, 6-phase boss, prep, shared cooldown, 10/50/100 P")

        page.evaluate("sent.length=0;update('fight',100)")
        abilities = ['laser','spark','ice','moon','wind','rainbow']
        for name in abilities:
            tap(f"[data-cast={name}]")
        tap(".combat-heal-btn")
        tap(".combat-auto-btn")
        for name in ['cycle','book','potion']:
            tap(f"[data-indoor-cast={name}]")
        assert commands() == abilities + ['heal','autofire','cycle','book','potion'], commands()
        # Multi-touch: simultaneously move, look and hold the standard fire seal.
        session = page.context.new_cdp_session(page)
        def touch(kind,*points):
            session.send("Input.dispatchTouchEvent",{"type":kind,"touchPoints":[
                {"x":x,"y":y,"id":idx+1} for idx,(x,y) in enumerate(points)
            ]})
        touch("touchStart",(78,276),(465,150),(770,330))
        touch("touchMove",(78,228),(510,135),(770,330))
        page.wait_for_function("sent.some(a=>a[0]==='touch' && a[2]<-.8 && a[4]>.1)")
        assert commands()[-1] == "press"
        page.evaluate("Genso.photoMode(true);update('modal')")
        touch("touchEnd")
        assert commands()[-2:] == ["press","release"], commands()
        assert page.evaluate("sent.filter(e=>e[0]==='touch').at(-1).slice(1)") == [0]*5
        assert not visible(".combat-folio") and not visible("#touchDrive")
        print("PASS real 3-finger joystick, turn, fire and release; 11 skill/utility taps dispatched once")

        page.evaluate("""() => {
          Genso.photoMode(false);
          update('peace');
          Genso.hint('与帕秋莉对话');
        }""")
        assert not visible(".combat-folio") and not visible(".cirno-hud")
        tap('#interact')
        page.evaluate("Genso.hint('');Genso.indoorHud('outside','{}');Genso.interior_mode(false);Genso.flightMode(false);update('outside')")
        assert visible("#mountControl") and visible("#jumpTouch")
        assert not disabled("[data-cast=press]") and not disabled(".combat-auto-btn")
        assert not visible(".combat-folio")
        assert page.evaluate("original.every(el=>el===document.getElementById(el.id))")
        assert page.locator("#mmRegion").inner_text() == "雾之湖"
        assert page.locator("#mmZoom").inner_text() == "220m"
        assert page.locator("#mmCoord").text_content() == "X 111 · Z 222"
        assert page.locator("#flightHeight").text_content() == "315 m"
        assert layout() == expected, (layout(), expected)
        print("PASS neutral interaction, parked world position, exterior controls and same DOM nodes restored")
        for w,h,theme in [(640,360,'stg'),(360,800,'stg'),(800,360,'note'),(800,360,'wa'),(800,360,'classic')]:
            page.set_viewport_size({"width":w,"height":h})
            page.evaluate("t=>{UITheme.apply(t);update('fight')}",theme)
            page.evaluate("document.fonts.ready")
            page.evaluate("document.getAnimations().filter(a=>Number.isFinite(a.effect.getComputedTiming().endTime)).forEach(a=>a.finish())")
            bad = page.evaluate("""() => [...document.querySelectorAll(
               '#runTouch,#questPanel,#packQuick,[data-cast],[data-indoor-cast],.combat-heal-btn,.combat-auto-btn'
            )].filter(el=>{
               const {x,y,width,height}=el.getBoundingClientRect();
               return el.offsetWidth && !el.contains(document.elementFromPoint(x+width/2,y+height/2));
            }).map(el=>el.id||el.dataset.cast||el.dataset.indoorCast||el.className)""")
            assert not bad, (w,h,theme,bad)
        page.evaluate("""() => {
            UITheme.apply('stg');
            device = 'desktop';
            document.getElementById('game').classList.remove('touch-mode');
            document.getElementById('touchDrive').hidden = true;
            document.getElementById('canvas').focus();
            window.forwarded = [];
            document.getElementById('canvas').addEventListener('keydown', e=>forwarded.push(e.key));
            sent.length = 0;
        }""")
        for key in "eqthnfxgzku":
            page.keyboard.press(key)
        assert page.evaluate("forwarded.join('')") == "eqthnfxgzku"
        assert commands() == []
        page.mouse.click(420,186)
        page.mouse.click(420,186,button="right")
        assert commands() == []
        print("PASS PC keys and raw mouse delivered to canvas only, no duplicate DOM combat commands")
        page.evaluate("update('modal'); Genso.titleReady()")
        assert not page.evaluate("$('#game').classList.contains('scarlet-modal') || $('#game').classList.contains('scarlet-interior')")
        assert not errors, errors
        print("PASS touch hit testing across 4 themes and 3 aspect ratios; no JS exceptions")
        browser.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--chrome", help="Path to Chromium; defaults to Playwright's")
    parser.add_argument("--dist", type=Path, default=Path(__file__).resolve().parents[1] / "dist")
    args = parser.parse_args()
    run(args.chrome, args.dist.resolve())

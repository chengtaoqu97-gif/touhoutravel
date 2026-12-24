"""Exercise the shipping HUD offline, with a stub for the Godot bridge only."""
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
        if path.name.startswith("app-v") and path.suffix == ".js":
            start = "document.addEventListener('DOMContentLoaded',launch,{once:true});"
            src = path.read_text()
            assert start in src
            return route.fulfill(body=src.replace(start, ""), content_type="text/javascript")
        return route.fulfill(path=path)

    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=chrome)
        page = browser.new_page(viewport={"width": 800, "height": 360}, is_mobile=True,
                                has_touch=True, service_workers="block")
        page.route("**/*", local)
        page.set_default_timeout(4500)
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.goto("https://hud.test/index.html")
        page.evaluate("beginLoading('正在布置幻想乡…')")
        for w,h in [(667,320),(900,540),(360,800)]:
            page.set_viewport_size({"width":w,"height":h})
            page.wait_for_function("document.querySelector('#progress').getBoundingClientRect().bottom < document.querySelector('#releaseCredits').getBoundingClientRect().top")
        page.set_viewport_size({"width":800,"height":360})
        page.evaluate("""() => {
          window.sent = [];
          soundOn = false;
          Genso.bind((...args) => sent.push(args));
          Genso.startWorld(1);
          slotIsNew = false;
          Genso.ready();
          Genso.location("lake");
          Genso.flightMode(false);
          Genso.telemetry(315,9,0,0);
          Genso.position(111,222,.3);
          Genso.radar('[[700,700,2],[106,260,3]]');
          window.update = (room=false) => {
            if(room) Genso.indoorHud("fight",JSON.stringify({
              room:"library",prep:0,x:3,y:1,z:7,yaw:1.1,speed:3,phase:3,
              radar:[[4,3,5],[-1,8,6],[5,-2,7]],
              book:{learned:3, selected:0, label:"星光", cost:10, cd:0},
              skills:{laser:true,spark:true,wind:true,ice:true,moon:true,rainbow:true,potion:true}
            }));
            Genso.combatState(150,0,0,0,"idle",true,2,3,true,"",0,true,0,-1,true,0);
            Genso.bossState(room,50,100,4,2,20,"木符「翠绿风暴」",true,0,"帕秋莉·诺蕾姬",true,0);
          };
          update();
        }""")
        page.evaluate("document.fonts.ready")
        assert not errors, errors

        def settle():
            page.evaluate("""document.getAnimations().filter(a=>Number.isFinite(
                a.effect.getComputedTiming().endTime)).forEach(a=>a.finish())""")

        def check(name):
            settle()
            bad = page.evaluate("""() => [...document.querySelectorAll(
              '#game button:not([data-proxy]),#mmStage'
            )].filter(el=>el.offsetWidth && getComputedStyle(el).visibility!=='hidden' &&
              !el.closest('#hudDrawer')).flatMap(el=>{
                const {x,y,width:w,height:h}=el.getBoundingClientRect();
                const top=document.elementFromPoint(x+w/2,y+h/2);
                return el.contains(top) && x>=-1 && y>=-1 && x+w<=innerWidth+1 && y+h<=innerHeight+1
                  ? [] : [[el.id||el.dataset.cast||el.className,top?.id||top?.className,x,y,w,h]];
            })""")
            assert not bad, (name, bad)

        def tap(selector):
            page.locator(selector).tap()

        page.evaluate("Genso.lockState(true,3,1)")
        check("outside")
        tap(".lock-cycle")
        tap(".lock-toggle")
        page.keyboard.press("i")
        page.keyboard.press("Tab")
        assert page.evaluate("sent.filter(e=>e[0]==='combat').slice(-4).map(e=>e[1])")==[
            "switch_lock","autolock","autolock","switch_lock"]
        page.evaluate("Genso.lockState(false,0,0)")
        assert not page.locator(".lock-cycle").is_visible()
        assert page.locator(".lock-toggle").get_attribute("aria-pressed")=="false"
        page.evaluate("Genso.lockState(true,3,2);window.touhouNativeBack()")
        assert page.locator("#confirmExit").is_visible()
        tap("#confirmExit button:first-of-type")
        assert page.locator("#game").get_attribute("data-screen")=="play"
        print("PASS lock switch, independent toggle, keys and cancel exit")
        assert page.locator("#mmRegion").inner_text() == "雾之湖"
        assert page.locator(".combat-hp-num").inner_text() == "2/3"
        assert page.locator(".combat-p-read b").inner_text() == "150"
        tap("#mmZoom")
        assert page.locator("#mmZoom").inner_text() == "420m"
        tap("#mmToggle")
        check("collapsed")
        assert page.locator("#mmToggle").get_attribute("aria-expanded") == "false"
        tap("#mmToggle")
        settle()
        tap("#hudMenu")
        assert page.locator("#hudDrawer").is_visible()
        page.evaluate("UITheme.close();sent.length=0")
        spells = ["laser", "spark", "ice", "moon", "wind", "rainbow"]
        for name in spells:
            tap(f'[data-cast="{name}"]')
        tap(".combat-heal-btn")
        tap(".combat-auto-btn")
        assert page.evaluate("sent.filter(e=>e[0]==='combat').map(e=>e[1])") == spells + ["heal","autofire"]
        print("PASS map, drawer, all six spells, healing, auto-fire")

        session = page.context.new_cdp_session(page)
        shot = page.locator('[data-cast="press"]').bounding_box()
        fire = (shot['x'] + shot['width']/2, shot['y'] + shot['height']/2)

        def touch(kind, *points):
            session.send("Input.dispatchTouchEvent", {"type":kind, "touchPoints":[
                {"x":x,"y":y,"id":idx+1} for idx,(x,y) in enumerate(points)
            ]})

        touch("touchStart", (78,276), (465,150), fire)
        touch("touchMove", (78,228), (510,135), fire)
        page.wait_for_function("sent.some(a=>a[0]==='touch' && a[2]<-.8 && a[4]>.1)")
        touch("touchEnd")
        assert page.evaluate("sent.filter(a=>a[0]==='combat').slice(-2).map(a=>a[1])") == ["press","release"]
        assert not page.evaluate("sent.some(a=>a[0]==='camera_zoom')")
        print("PASS three-finger walk, turn, long press, release")

        for w,h,skin in [(800,360,'stg'), (667,320,'note'), (960,540,'classic'),
                         (1280,582,'wa'), (360,800,'stg'), (640,360,'stg')]:
            page.set_viewport_size({"width":w,"height":h})
            page.evaluate("s=>{UITheme.apply(s);Genso.flightMode(true)}",skin)
            check((w,h,skin,'broom'))
            page.evaluate("Genso.flightMode(false);Genso.swimMode(true)")
            check((w,h,skin,'swim'))
            page.evaluate("Genso.swimMode(false);Genso.lockState(true,1,1);update(true)")
            check((w,h,skin,'library'))
            page.evaluate("Genso.indoorHud('outside','{}');Genso.flightMode(false);update();Genso.lockState(true,3,1)")
        page.evaluate("Genso.photoMode(true)")
        for sel in ['#combatHUD','#touchDrive','#worldHUD','#miniMapDock']:
            assert not page.locator(sel).is_visible(), sel
        page.evaluate("Genso.photoMode(false)")
        page.evaluate("""device="desktop"; document.getElementById("game").classList.remove("touch-mode");
          document.getElementById("touchDrive").hidden=true;Genso.flightMode(true)""")
        for w,h in [(1280,720),(900,540)]:
            page.set_viewport_size({"width":w,"height":h})
            check((w,h,"desktop"))
        assert not errors, errors
        print("PASS desktop tools and keyboard hints")
        print("PASS 4 themes, 6 viewports, riding, swimming, library, photo")
        browser.close()


if __name__ == "__main__":
    args = argparse.ArgumentParser()
    args.add_argument("--chrome")
    args.add_argument("--dist", type=Path, default=Path(__file__).resolve().parents[1] / "dist")
    options = args.parse_args()
    run(options.chrome, options.dist.resolve())

#!/usr/bin/env python3
"""Merge Scarlet room UX into the new launcher, not an old release.
Usage: python3 apply_scarlet_web.py dist/app-v29.0.js dist/index.html
The app and html should already be versioned. Minified selectors may vary.
"""
import re,sys
from pathlib import Path

ROOMS=""" scarletRoom(room){
  const game=document.getElementById('game'), library=room==='library';
  game.classList.toggle('scarlet-library',library);
  game.classList.toggle('scarlet-interior',room!=='outside');
  document.getElementById('gameLocation').textContent=({
    library:'红魔馆 · 不动的大图书馆',feast:'红魔馆 · 宴会礼厅',mansion:'红魔馆 · 馆内'
  })[room]||scenes[chosen].name;
  // Clears old toggle state and enables the walk controls even for a
  // mounted outdoor save. The native pilot stays parked throughout.
  if(room!=='outside')FlightPanel.flightMode(false);
  updateAmbient();
 },
 interior_mode(active){window.Genso.scarletRoom(active?'mansion':'outside')},
"""
CSS="""<style id="scarlet-room">
.scarlet-interior #mmStage,.scarlet-interior .mm-foot,.scarlet-interior #mmToggle,
.scarlet-interior #tourControl,.scarlet-interior #mountControl,.scarlet-interior #sideSeat,
.scarlet-interior:not(.scarlet-library) #walkTouch,.scarlet-interior #jumpTouch,
.scarlet-interior #flyTouch,.scarlet-interior #photoCapture,.scarlet-interior #dayLabel,
.scarlet-interior #flightSpeed,.scarlet-interior #controlHint{display:none!important}
/* Keep the circumferential touch pads, but leave the bottom-centre
   window for the Godot action bar. Input zones are 0..46 and 46..100. */
#game.scarlet-library #movePad{clip-path:polygon(0 0,100% 0,100% 73%,54% 73%,54% 100%,0 100%)}
#game.scarlet-library #lookPad{clip-path:polygon(0 0,100% 0,100% 100%,54% 100%,54% 73%,0 73%)}
#game.scarlet-library #worldBottom{bottom:28%}
/* An equipped book occupies 228/930 of the horizontal logical display.
   Avoid stealing joystick space until at least one volume is learned. */
#game.scarlet-studied:not(.scarlet-interior) #movePad{clip-path:polygon(0 0,100% 0,100% 75%,80% 75%,80% 86%,100% 86%,100% 100%,0 100%)}
#game.scarlet-studied:not(.scarlet-interior) #lookPad{clip-path:polygon(0 0,100% 0,100% 100%,0 100%,0 86%,34% 86%,34% 75%,0 75%)}
</style>"""
def patch(app,index):
    js,html=app.read_text(),index.read_text()
    if 'scarletRoom(room)' not in js:
        # v27-polish carries the previous bridge, v28 may not.
        js=re.sub(r' interior_mode\(active\)\{.*?\n \},\n','',js,count=1,flags=re.S)
        assert js.count('window.Genso={')==1
        assert js.count('!document.hidden?AMBIENT_GAIN:0')==1
        assert js.count('function titleReady(){')==1
        js=js.replace('window.Genso={','window.Genso={\n'+ROOMS,1)
        js=js.replace('!document.hidden?AMBIENT_GAIN:0',
            "!document.hidden&&!document.getElementById('game').classList.contains('scarlet-library')?AMBIENT_GAIN:0",1)
        chirps="playing()&&soundOn&&!document.hidden&&Math.random()>.58"
        assert js.count(chirps)==1
        js=js.replace(chirps,"playing()&&soundOn&&!document.hidden&&!$('#game').classList.contains('scarlet-library')&&Math.random()>.58",1)
        old="progress:json=>window.Genso.last_save_ok=FlightPanel.progress(json),"
        assert js.count(old)==1
        js=js.replace(old,"""progress:json=>{
  const ok=FlightPanel.progress(json);
  $('#game').classList.toggle('scarlet-studied',!!FlightPanel.state()?.patchouli_study?.learned);
  return window.Genso.last_save_ok=ok;
 },""",1)
        js=js.replace('function titleReady(){',"function titleReady(){\n $('#game').classList.remove('scarlet-interior','scarlet-library','scarlet-studied');",1)
    if 'id="scarlet-room"' not in html:
        html=re.sub(r'<style>\.scarlet-interior #mmStage[^<]*</style>','',html,count=1)
        assert html.count('</head>')==1
        html=html.replace('</head>',CSS+'\n</head>',1)
    assert js.count('interior_mode(active)')==1
    app.write_text(js)
    index.write_text(html)

if __name__=='__main__':
    if len(sys.argv)!=3: raise SystemExit(__doc__)
    patch(Path(sys.argv[1]),Path(sys.argv[2]))

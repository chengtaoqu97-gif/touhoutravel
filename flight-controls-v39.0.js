'use strict';
const FlightInput = (() => {
  // Keep scene pixel density independent of the canvas's CSS footprint.
  function dimensions(width, height, shortEdge) {
    const scale = Math.max(shortEdge / Math.min(width, height),
      (shortEdge * 16 / 9) / Math.max(width, height));
    return [Math.round(width * scale), Math.round(height * scale)];
  }

  function bind({ movePad, lookPad, stick, liftButtons, active, send, onZoom }) {
    const knob = stick.firstElementChild;
    const radius = 44, deadZone = .055;
    let mover = null, anchorX = 0, anchorY = 0;
    const viewers = new Map();
    let pinchSpan = 0, radiansPerPx = 0;
    let x = 0, y = 0, dx = 0, dy = 0, scheduled = 0;
    const lifts = new Map();

    function flush() {
      scheduled = 0;
      let rise = 0;
      for (const sign of lifts.values()) rise += sign;
      send(x, y, Math.sign(rise), dx, dy);
      dx = dy = 0;
      knob.style.transform = 'translate3d(' + (x*27) + 'px,' + (y*27) + 'px,0)';
    }
    function queue() {
      if (!scheduled) scheduled = requestAnimationFrame(flush);
    }
    function on(target, start, move, end) {
      target.addEventListener('pointerdown', event => {
        if (!active() || !start(event)) return;
        event.preventDefault();
        target.setPointerCapture(event.pointerId);
      });
      target.addEventListener('pointermove', move);
      for (const name of ['pointerup','pointercancel','lostpointercapture'])
        target.addEventListener(name, end);
    }
    function home() {
      stick.style.left = stick.style.top = stick.style.bottom = '';
      stick.classList.remove('held');
    }
    on(movePad, event => {
      if (mover !== null) return false;
      mover = event.pointerId;
      if (viewers.size === 2) {
        viewers.delete([...viewers.keys()][1]);
        pinchSpan = 0;
      }
      const rect = movePad.getBoundingClientRect();
      anchorX = event.clientX; anchorY = event.clientY;
      stick.style.left = (anchorX - rect.left - radius) + 'px';
      stick.style.top = (anchorY - rect.top - radius) + 'px';
      stick.style.bottom = 'auto';
      stick.classList.add('held');
      return true;
    }, event => {
      if (event.pointerId !== mover) return;
      const px = (event.clientX-anchorX)/radius, py = (event.clientY-anchorY)/radius;
      const distance = Math.hypot(px,py);
      const amount = Math.max(0,(Math.min(1,distance)-deadZone)/(1-deadZone));
      x = distance ? px/distance*amount : 0;
      y = distance ? py/distance*amount : 0;
      queue();
    }, event => {
      if (event.pointerId !== mover) return;
      mover = null; x = y = 0; home(); queue();
    });
    function currentSpan() {
      const pts = [...viewers.values()];
      return pts.length === 2 ? Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y) : 0;
    }
    on(lookPad, event => {
      // Left thumb owns movement even when the camera finger landed first.
      if (viewers.size >= 2 || (mover !== null && viewers.size)) return false;
      viewers.set(event.pointerId, { x: event.clientX, y: event.clientY });
      const rect = lookPad.parentElement.getBoundingClientRect();
      radiansPerPx = 2.75/Math.max(1,Math.min(rect.width,rect.height));
      if (viewers.size === 2) pinchSpan = currentSpan();
      return true;
    }, event => {
      const prev = viewers.get(event.pointerId);
      if (!prev) return;
      const nx = event.clientX, ny = event.clientY;
      if (viewers.size === 1) {
        dx += (nx - prev.x) * radiansPerPx;
        dy += (ny - prev.y) * radiansPerPx;
        prev.x = nx; prev.y = ny;
        queue();
      } else if (viewers.size === 2) {
        prev.x = nx; prev.y = ny;
        const nextSpan = currentSpan();
        if (mover === null && pinchSpan > 12 && onZoom) {
          const rect = lookPad.parentElement.getBoundingClientRect();
          const deltaDist = -(nextSpan - pinchSpan) * (6.8 / Math.max(1, Math.min(rect.width, rect.height)));
          if (Math.abs(deltaDist) > 0.001) onZoom(deltaDist);
        }
        pinchSpan = nextSpan;
      }
    }, event => {
      if (viewers.delete(event.pointerId) && viewers.size < 2) pinchSpan = 0;
    });
    for (const button of liftButtons) on(button, event => {
      lifts.set(event.pointerId, Number(button.dataset.rise)); queue(); return true;
    }, () => {}, event => {
      if (lifts.delete(event.pointerId)) queue();
    });
    return function reset() {
      if (scheduled) cancelAnimationFrame(scheduled);
      scheduled = 0; mover = null; viewers.clear(); pinchSpan = 0; lifts.clear();
      x = y = dx = dy = 0; home(); flush();
    };
  }
  return { dimensions, bind };
})();
if (typeof module !== 'undefined' && module.exports) module.exports=FlightInput;

"""Bake the supplied walk and run VMDs into small, periodic Marisa pose resources.

Usage: python3 bake_ground_gaits.py extracted-walk.vmd run.vmd
The Web player uses only the baked samples. Requires numpy and scipy for baking.
"""
import argparse
from bisect import bisect_left
from pathlib import Path
import struct

import numpy as np
from scipy.spatial.transform import Rotation

DEST = Path(__file__).resolve().parent / "godot/rider/local_assets/gaits"
FLIP = np.array([1., 1., -1.])


def read_motion(path):
    blob = path.read_bytes()
    if not blob.startswith(b"Vocaloid Motion Data 0002"):
        raise ValueError(f"{path.name}: expected a VMD 0002 file")
    count, = struct.unpack_from("<I", blob, 50)
    if len(blob) < 54 + count * 111:
        raise ValueError(f"{path.name}: incomplete bone section")
    tracks = {}
    for i in range(count):
        start = 54 + 111*i
        name = blob[start:start+15].split(b"\0")[0].decode("cp932", errors="replace")
        frame, *values = struct.unpack_from("<I7f", blob, start+15)
        curves = np.frombuffer(blob, np.uint8, 16, start+47).reshape(4, 4).T / 127.
        tracks.setdefault(name, {})[frame] = (np.array(values[:3]), Rotation.from_quat(values[3:]), curves)
    return {name: (sorted(keys), keys) for name, keys in tracks.items()}


def weight(t, curve):
    x1, y1, x2, y2 = curve
    if x1 == y1 and x2 == y2:
        return t
    def cubic(u, a, b):
        return 3*(1-u)**2*u*a + 3*(1-u)*u*u*b + u**3
    lo, hi = 0., 1.
    for _ in range(16):
        mid = (lo+hi)*.5
        if cubic(mid, x1, x2) < t:
            lo = mid
        else:
            hi = mid
    return cubic((lo+hi)*.5, y1, y2)


def evaluate(tracks, name, frame):
    if name not in tracks:
        return np.zeros(3), Rotation.identity()
    times, keys = tracks[name]
    i = bisect_left(times, frame)
    if i == 0 or i == len(times) or times[i] == frame:
        return keys[times[min(i, len(times)-1)]][:2]
    left, right = times[i-1:i+1]
    a, qa, _ = keys[left]
    b, qb, curves = keys[right]
    w = [weight((frame-left)/(right-left), c) for c in curves]
    rot = qa * Rotation.from_rotvec((qa.inv()*qb).as_rotvec()*w[3])
    return a+(b-a)*w[:3], rot


def vector_angles(rotation):
    # Axial vectors change sign on X/Y when reflecting the VMD Z axis.
    return rotation.as_euler("xyz") * -FLIP


def frame_pose(tracks, frame, is_run):
    def pos(name): return evaluate(tracks, name, frame)[0]
    def rot(name): return evaluate(tracks, name, frame)[1]
    center = rot("センター") * rot("腰")
    chest = rot("上半身") * rot("上半身2")
    hips = center * rot("下半身")
    spine = hips.inv() * center * chest
    displacement = (pos("センター")+pos("グルーブ"))*FLIP
    row = [vector_angles(hips), vector_angles(spine), vector_angles(rot("首")*rot("頭")), displacement]
    for side, sign in (("左", 1.), ("右", -1.)):
        parent = side+"足IK親"
        ankle = side+"足ＩＫ"
        foot = (pos(parent)+rot(parent).apply(pos(ankle)))*FLIP
        # Remove stage travel and use the smaller physical scale of Marisa's rig.
        foot *= [.039, .071 if is_run else .074, .069 if is_run else .102]
        foot[2] -= .10 if not is_run else .045
        # MMD arms rest below horizontal in an A pose. Bake unit directions
        # instead of applying MMD quaternions to Blender's rolled deform axes.
        direction = np.array([sign*.83, -.55, -.035])
        direction /= np.linalg.norm(direction)
        arm = center*chest*rot(side+"肩P")*rot(side+"肩")*rot(side+"腕")
        forearm = arm*rot(side+"腕捩")*rot(side+"ひじ")
        row.extend([foot, vector_angles(rot(parent)*rot(ankle)),
                    arm.apply(direction)*FLIP, forearm.apply(direction)*FLIP])
    return row


def bake(path, name, start, period, distance, stance, right_contact):
    tracks = read_motion(path)
    required = {"センター", "左腕", "右腕", "左ひじ", "右ひじ"}
    if not required.issubset(tracks):
        raise ValueError(f"Missing gait tracks in {path.name}")
    frames = np.array([frame_pose(tracks, start+i/2, name=="run") for i in range(period*2)])
    # Root translation should not move the character a second time.
    frames[:,3,:] = (frames[:,3,:]-frames[:,3,:].mean(axis=0)) * [.068,.070,.050]
    numbers = ", ".join(f"{v:.5f}" for v in frames.ravel())
    resource = f'''[gd_resource type="Resource" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/player/ground_gait.gd" id="1"]

[resource]
script = ExtResource("1")
cycle_distance = {distance}
support_fraction = {stance}
right_contact = {right_contact:.7f}
samples = PackedVector3Array({numbers})
'''
    (DEST / f"{name}.tres").write_text(resource, encoding="utf8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("walk", type=Path)
    parser.add_argument("run", type=Path)
    args = parser.parse_args()
    DEST.mkdir(parents=True, exist_ok=True)
    # Choose consecutive matching left contacts from the steady portion of each motion.
    bake(args.walk, "walk", 30, 30, 1.32, .49, .5)
    bake(args.run, "run", 26, 18, 1.92, .245, 10/18)

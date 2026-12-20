extends RefCounted
## One cel-shaded surface per species, batched by the ecology. Faces point down -Z.
const M = preload("res://scripts/wild/wild_models.gd")
const R = M.Region

static func make(index: int) -> ArrayMesh:
	return M._cached("regional_%02d" % index, func() -> ArrayMesh:
		var b := M.Builder.new()
		var shape := Vector3(.37, .34, .33)
		if index in [0, 3, 9, 11, 13, 15]: shape = Vector3(.30, .42, .30)
		if index in [4, 6, 8, 16, 18]: shape = Vector3(.38, .30, .43)
		var coat := R.FRILL if index in [0, 8, 10, 13] else (R.SHOE if index in [12, 17] else R.DRESS)
		M.ellipsoid(b, Vector3.ZERO, shape, M.paint(coat), 7, 12)
		_trim(b, index)
		for x: float in [-.14, .14]:
			var eye := Vector3(x, .01, -shape.z * .93)
			M.ellipsoid(b, eye, Vector3(.048, .078, .035), M.paint(R.IRIS), 4, 7)
			M.ellipsoid(b, eye + Vector3(-.012, .032, -.027), Vector3.ONE * .019, M.paint(R.GLINT), 3, 5)
		var mesh := b.commit()
		mesh.surface_set_material(0, M.toon_material())
		return mesh)

static func _oval(b: M.Builder, at: Vector3, size: Vector3, paint: int, angle := 0.0) -> void:
	M.ellipsoid(b, at, size, M.paint(paint), 5, 9, Basis(Vector3.BACK, angle))

static func _tip(b: M.Builder, start: Vector3, end: Vector3, width: float, paint: int) -> void:
	M.tube(b, [start, end], [width, .008], [M.paint(paint)], 6)

static func _trim(b: M.Builder, index: int) -> void:
	match index:
		0: # spotted cap
			_oval(b, Vector3.UP * .33, Vector3(.59, .24, .56), R.DRESS)
			for i in 6:
				var a := i * TAU / 6
				_oval(b, Vector3(.36 * cos(a), .49, .34 * sin(a)), Vector3(.085, .043, .085), R.FRILL)
		1: # leafy tanuki
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(s * .28, .24, 0), Vector3.ONE * .16, R.SHOE)
				_oval(b, Vector3(s * .14, .41, -.03), Vector3(.24, .085, .12), R.LEAF, s * .47)
			_oval(b, Vector3(0, -.1, -.29), Vector3(.15, .09, .08), R.FRILL)
			M.tube(b, [Vector3.ZERO, Vector3(.22, 0, .46), Vector3(.4, .26, .65)], [.06, .19, .09], [M.paint(R.SHOE), M.paint(R.HAIR), M.paint(R.SHOE)])
		2: # moth with four wings and pollen eyespots
			for s: float in [-1.0, 1.0]:
				for h: float in [-1.0, 1.0]:
					_oval(b, Vector3(s * .45, h * .19, .12), Vector3(.4, .17, .07), R.PETAL if h > 0 else R.BACK_PETAL, .61 * s * h)
					_oval(b, Vector3(s * .56, h * .25, .06), Vector3(.075, .075, .03), R.RIBBON)
				_tip(b, Vector3.UP * .21, Vector3(s * .24, .57, 0), .047, R.SHOE)
		3: # pinecone scales
			for row in 3:
				for i in 7:
					var a := (i + row * .5) * TAU / 7
					if sin(a) < -.55 and row != 0: continue
					_oval(b, Vector3(.27 * cos(a), .22 * row - .26, .26 * sin(a)), Vector3(.15, .18, .13), R.HAIR if row == 1 else R.SHOE)
			_tip(b, Vector3.UP * .35, Vector3(.15, .6, 0), .115, R.LEAF)
		4: # fish
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(s * .37, -.03, .05), Vector3(.23, .07, .19), R.FRILL, s * .38)
				_oval(b, Vector3(0, s * .14, .47), Vector3(.085, .23, .14), R.RIBBON, s * .32)
			_tip(b, Vector3(0, .18, .13), Vector3(0, .5, .23), .14, R.HAIR)
		5: # frosted snail
			_oval(b, Vector3(0, .19, .24), Vector3(.4, .42, .36), R.HAIR)
			for s: float in [-1.0, 1.0]:
				_tip(b, Vector3(s * .09, .23, -.14), Vector3(s * .27, .58, -.21), .07, R.FRILL)
				var spiral := []
				var radii := []
				for i in 15:
					var r := .04 + i * .017
					spiral.append(Vector3(s * (.41 - .32 * r), .19 + r * cos(i * .6), .24 + r * sin(i * .6)))
					radii.append(.038)
				M.tube(b, spiral, radii, [M.paint(R.FRILL)], 5)
		6: # lily pad
			_oval(b, Vector3.DOWN * .24, Vector3(.59, .055, .55), R.LEAF)
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(.2 * s, .22, -.13), Vector3.ONE * .14, R.HAIR)
				_oval(b, Vector3(.34 * s, -.1, .08), Vector3(.14, .16, .23), R.DRESS)
			_oval(b, Vector3(.38, -.14, -.26), Vector3(.13, .12, .13), R.PETAL)
		7: # jellyfish
			_oval(b, Vector3.UP * .19, Vector3(.48, .28, .46), R.HAIR)
			for i in 6:
				var p := Vector3(.25, -.15, 0).rotated(Vector3.UP, i * TAU / 6)
				M.tube(b, [p, p * 1.45 + Vector3.DOWN * .18, p + Vector3.DOWN * (.48 + .1 * (i % 2))], [.07, .046, .014], [M.paint(R.FRILL, .7)], 5)
		8, 16, 18: # crane, kite and maple finch
			var feather := R.FRILL if index == 8 else (R.HAIR if index == 16 else R.RIBBON)
			for s: float in [-1.0, 1.0]:
				for j in 3:
					_tip(b, Vector3(s * .25, 0, .15 * j), Vector3(s * (.97 - j * .12), .44 - j * .22, .21 + .16 * j), .145, feather)
			_tip(b, Vector3(0, -.05, -.34), Vector3(0, -.08, -.68 if index == 8 else -.55), .10, R.PETAL)
			if index == 8:
				_oval(b, Vector3.UP * .29, Vector3(.16, .09, .15), R.RIBBON)
				_tip(b, Vector3.BACK * .27, Vector3(0, .5, .83), .13, R.FRILL)
			elif index == 16:
				for s: float in [-1.0, 1.0]:
					_tip(b, Vector3.BACK * .22, Vector3(s * .3, -.21, 1.04), .12, R.DRESS)
			else:
				for j in range(-2, 3):
					_tip(b, Vector3.UP * .23, Vector3(j * .19, .65 - absf(j) * .11, .02), .1, R.RIBBON)
		9, 11, 19: # bell, paper lantern and taiko
			var band := R.SHOE if index != 9 else R.PETAL
			for s: float in [-1.0, 1.0]:
				var r := .43 if index == 9 and s < 0 else .29
				_oval(b, Vector3.UP * .31 * s, Vector3(r, .065, r), band)
			if index == 19:
				for s: float in [-1.0, 1.0]:
					_oval(b, Vector3(s * .35, 0, 0), Vector3(.085, .31, .3), R.FRILL)
					_tip(b, Vector3(s * .45, .34, -.1), Vector3(s * .76, -.21, -.1), .09, R.SHOE)
			else:
				_oval(b, Vector3.UP * .43, Vector3(.09, .12, .07), R.RIBBON)
				_oval(b, Vector3.DOWN * .46, Vector3(.09, .19 if index == 11 else .09, .09), R.PETAL)
				if index == 11:
					for h: float in [-.17, .17]:
						_oval(b, Vector3.UP * h, Vector3(.31, .023, .31), R.RIBBON)
		10: # fox ears and paper streamers
			for s: float in [-1.0, 1.0]:
				_tip(b, Vector3(s * .2, .21, 0), Vector3(s * .39, .64, .05), .15, R.DRESS)
				M.tube(b, [Vector3(s * .29, .03, 0), Vector3(s * .48, -.21, 0), Vector3(s * .48, -.49, .07)], [.06, .09, .073], [M.paint(R.RIBBON), M.paint(R.FRILL), M.paint(R.RIBBON)], 4)
			_oval(b, Vector3(.32, .18, .4), Vector3(.2, .4, .18), R.HAIR, -.63)
		12: # scalloped bat wings
			for s: float in [-1.0, 1.0]:
				_tip(b, Vector3(.21 * s, .22, 0), Vector3(.32 * s, .55, 0), .11, R.SHOE)
				for j in 3:
					_tip(b, Vector3(s * (.32 + j * .17), .13 + j * .07, .10), Vector3(s * (.41 + j * .24), -.36 + j * .14, .17), .19, R.RIBBON)
		13: # candle flame and wax drips
			M.tube(b, [Vector3.UP * .33, Vector3.UP * .51, Vector3(.12, .8, 0)], [.055, .14, .005], [M.paint(R.RIBBON), M.paint(R.PETAL), M.paint(R.GLINT)])
			_oval(b, Vector3.DOWN * .35, Vector3(.42, .08, .42), R.PETAL)
			for j in range(-1, 2):
				_oval(b, Vector3(j * .15, .23, -.21), Vector3(.08, .13 - j * .03, .072), R.HAIR)
		14: # layered rose
			for i in 9:
				var a := TAU * i / 9
				var p := Vector3(cos(a), sin(a), 0)
				_oval(b, p * .36, Vector3(.21, .17, .15), R.RIBBON, a)
				_tip(b, p * .32, p * .69 + Vector3.BACK * .12, .105, R.LEAF)
		15: # wind-up guard
			_oval(b, Vector3.UP * .27, Vector3(.37, .19, .34), R.SHOE)
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(.35 * s, -.09, .04), Vector3(.11, .21, .14), R.HAIR)
				_oval(b, Vector3(.09 * s, .57, 0), Vector3(.12, .1, .05), R.PETAL)
			_tip(b, Vector3.UP * .38, Vector3.UP * .59, .07, R.PETAL)
		17: # rock horns
			for s: float in [-1.0, 1.0]:
				M.tube(b, [Vector3(.2 * s, .14, 0), Vector3(.48 * s, .3, .05), Vector3(.45 * s, .67, .1)], [.18, .12, .01], [M.paint(R.HAIR), M.paint(R.FRILL)], 5)
				_oval(b, Vector3(.29 * s, -.21, 0), Vector3(.18, .16, .21), R.DRESS)
			_tip(b, Vector3(0, .2, -.19), Vector3(0, .4, -.4), .11, R.PETAL)
		20: # wind-borne seeds
			for i in 8:
				var p := Vector3(.48, .52, 0).rotated(Vector3.UP, i * TAU / 8)
				_tip(b, p, Vector3.UP * .28, .028, R.LEAF)
				_oval(b, p, Vector3(.15, .11, .14), R.FRILL)
		21: # four narrow dragonfly wings
			M.tube(b, [Vector3.ZERO, Vector3.BACK * .55, Vector3.BACK * 1.12], [.18, .1, .028], [M.paint(R.LEAF), M.paint(R.HAIR), M.paint(R.DRESS)])
			for s: float in [-1.0, 1.0]:
				for h: float in [-1.0, 1.0]:
					_oval(b, Vector3(s * .57, h * .14, .21), Vector3(.55, .082, .085), R.FRILL, s * h * .3)
		22: # harvest mouse
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(s * .31, .22, .015), Vector3(.205, .214, .1), R.HAIR)
				_oval(b, Vector3(s * .31, .22, -.055), Vector3(.153, .15, .055), R.SKIN)
			for i in 4:
				_oval(b, Vector3(.22 + i * .075, -.24 + i * .085, -.31), Vector3(.072, .095, .05), R.PETAL, -.68)
			M.tube(b, [Vector3.BACK * .21, Vector3(-.33, -.31, .46), Vector3(-.61, -.21, .5), Vector3(-.66, .08, .48)], [.039, .037, .033, .02], [M.paint(R.SKIN)], 5)
		23: # split armour and six legs
			for s: float in [-1.0, 1.0]:
				_oval(b, Vector3(s * .18, .12, .15), Vector3(.23, .27, .37), R.LEAF)
				for j in range(-1, 2):
					var z := j * .2
					M.tube(b, [Vector3(0, 0, z), Vector3(s * .47, -.04, z), Vector3(s * .59, -.27, z)], [.07, .054, .018], [M.paint(R.SHOE)], 5)
			_tip(b, Vector3(0, .21, -.17), Vector3(0, .58, -.29), .095, R.SHOE)

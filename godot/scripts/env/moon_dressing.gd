extends RefCounted
## High-craft single-batched 3D architectural & garden dressing for Eientei (06) and Myouren Temple (08).
## Uses the exact same vertex-color material-kind encoding (COLOR.a = kind / 32.0) as moon_precinct.gdshader
## so each precinct adds only ONE draw call and stays 100% clear of all walkways and collision volumes.

class MeshBuilder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols  := PackedColorArray()
	var uvs   := PackedVector2Array()
	var idx   := PackedInt32Array()

	func vtx(p: Vector3, n: Vector3, c: Color, k: int, uv := Vector2.ZERO) -> int:
		var i := verts.size()
		verts.append(p)
		norms.append(n.normalized() if n.length_squared() > 1e-8 else Vector3.UP)
		cols.append(Color(c.r, c.g, c.b, float(k) / 32.0))
		uvs.append(uv)
		return i

	func tri(a: int, b: int, c: int) -> void:
		# Godot front faces use clockwise winding (outward normal = (c - a).cross(b - a)).
		idx.append(a); idx.append(c); idx.append(b)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, k: int, uv := Vector2.ZERO) -> void:
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			return
		n = n.normalized()
		var i := vtx(a, n, col, k, uv)
		vtx(b, n, col, k, uv)
		vtx(c, n, col, k, uv)
		vtx(d, n, col, k, uv)
		tri(i, i + 1, i + 2)
		tri(i, i + 2, i + 3)

	func box(center: Vector3, size: Vector3, col: Color, k: int, yaw := 0.0) -> void:
		var h := size * 0.5
		var rot := Basis(Vector3.UP, yaw)
		var c8 := [
			Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z),
			Vector3(h.x, -h.y, h.z),   Vector3(-h.x, -h.y, h.z),
			Vector3(-h.x, h.y, -h.z),  Vector3(h.x, h.y, -h.z),
			Vector3(h.x, h.y, h.z),    Vector3(-h.x, h.y, h.z),
		]
		for i in 8:
			c8[i] = center + rot * c8[i]
		# Top, Bottom, Front(+Z), Back(-Z), Right(+X), Left(-X)
		quad(c8[4], c8[7], c8[6], c8[5], col * 1.04, k)
		quad(c8[0], c8[1], c8[2], c8[3], col * 0.82, k)
		quad(c8[3], c8[2], c8[6], c8[7], col, k)
		quad(c8[1], c8[0], c8[4], c8[5], col * 0.94, k)
		quad(c8[2], c8[1], c8[5], c8[6], col * 0.96, k)
		quad(c8[0], c8[3], c8[7], c8[4], col * 0.92, k)

	func cylinder(a: Vector3, b: Vector3, r1: float, r2: float, col1: Color, col2: Color,
			sides: int, k: int, cap_top := true, cap_bot := false) -> void:
		var axis := b - a
		if axis.length_squared() < 1e-8:
			return
		var d := axis.normalized()
		var ref := Vector3.FORWARD if absf(d.z) < 0.85 else Vector3.RIGHT
		var t := d.cross(ref).normalized()
		var s := d.cross(t).normalized()
		var base := verts.size()
		for h in sides:
			var f := float(h) * TAU / float(sides)
			var n := t * cos(f) + s * sin(f)
			vtx(a + n * r1, n, col1, k)
			vtx(b + n * r2, n, col2, k)
			var j := base + h * 2
			var l := base + ((h + 1) % sides) * 2
			tri(j, j + 1, l)
			tri(l, j + 1, l + 1)
		if cap_top and r2 > 0.001:
			var tc := vtx(b, d, col2 * 1.05, k)
			var rbase := verts.size()
			for h in sides:
				var f := float(h) * TAU / float(sides)
				var n := t * cos(f) + s * sin(f)
				vtx(b + n * r2, d, col2 * 1.02, k)
			for h in sides:
				tri(tc, rbase + ((h + 1) % sides), rbase + h)
		if cap_bot and r1 > 0.001:
			var bc := vtx(a, -d, col1 * 0.84, k)
			var bbase := verts.size()
			for h in sides:
				var f := float(h) * TAU / float(sides)
				var n := t * cos(f) + s * sin(f)
				vtx(a + n * r1, -d, col1 * 0.84, k)
			for h in sides:
				tri(bc, bbase + h, bbase + ((h + 1) % sides))

	func sphere(center: Vector3, r: float, col: Color, k: int, rings := 5, segs := 8) -> void:
		for ri in rings:
			var t0 := float(ri) / float(rings) * PI
			var t1 := float(ri + 1) / float(rings) * PI
			var y0 := cos(t0); var s0 := sin(t0)
			var y1 := cos(t1); var s1 := sin(t1)
			for si in segs:
				var p0 := float(si) / float(segs) * TAU
				var p1 := float(si + 1) / float(segs) * TAU
				var n00 := Vector3(s0 * cos(p0), y0, s0 * sin(p0))
				var n01 := Vector3(s0 * cos(p1), y0, s0 * sin(p1))
				var n10 := Vector3(s1 * cos(p0), y1, s1 * sin(p0))
				var n11 := Vector3(s1 * cos(p1), y1, s1 * sin(p1))
				var i00 := vtx(center + n00 * r, n00, col, k)
				var i01 := vtx(center + n01 * r, n01, col, k)
				var i10 := vtx(center + n10 * r, n10, col, k)
				var i11 := vtx(center + n11 * r, n11, col, k)
				if ri > 0:
					tri(i00, i01, i10)
				if ri < rings - 1:
					tri(i01, i11, i10)

	func hip_roof(center: Vector3, w_bot: float, d_bot: float, w_top: float, d_top: float,
			h: float, col: Color, k: int, eave_curl := 0.14) -> void:
		# Graceful slightly concave Japanese curved hipped tiled roof (irimo-ya / hogyo)
		var b4 := [
			center + Vector3(-w_bot * 0.5, 0.0, -d_bot * 0.5),
			center + Vector3(w_bot * 0.5, 0.0, -d_bot * 0.5),
			center + Vector3(w_bot * 0.5, 0.0, d_bot * 0.5),
			center + Vector3(-w_bot * 0.5, 0.0, d_bot * 0.5),
		]
		var m4 := []
		var t4 := [
			center + Vector3(-w_top * 0.5, h, -d_top * 0.5),
			center + Vector3(w_top * 0.5, h, -d_top * 0.5),
			center + Vector3(w_top * 0.5, h, d_top * 0.5),
			center + Vector3(-w_top * 0.5, h, d_top * 0.5),
		]
		for i in 4:
			m4.append(b4[i].lerp(t4[i], 0.48) - Vector3.UP * eave_curl)
		for i in 4:
			var ni := (i + 1) % 4
			quad(b4[i], m4[i], m4[ni], b4[ni], col * 0.94, k)
			quad(m4[i], t4[i], t4[ni], m4[ni], col * 1.04, k)
		# Ridge cap
		if w_top > 0.05 or d_top > 0.05:
			box(center + Vector3(0.0, h + 0.07, 0.0), Vector3(maxf(w_top + 0.16, 0.22), 0.15, maxf(d_top + 0.16, 0.22)), col * 0.86, k)
		else:
			sphere(center + Vector3(0.0, h + 0.10, 0.0), 0.13, Color(0.68, 0.58, 0.30), 5, 4, 8)

	func commit() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR]  = cols
		arr[Mesh.ARRAY_TEX_UV] = uvs
		arr[Mesh.ARRAY_INDEX]  = idx
		var mesh := ArrayMesh.new()
		if not verts.is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return mesh


static func build(temple: bool) -> ArrayMesh:
	var b := MeshBuilder.new()
	if temple:
		_build_myouren(b)
	else:
		_build_eientei(b)
	return b.commit()


# =============================================================================
# EIENTEI (永远亭): Moon-viewing offering stand, Yukimi-doro snow-viewing
# lantern, Tsukubai & Shishi-odoshi bamboo water basin, blooming lotus clusters,
# and Eirin's apothecary porcelain jars.
# =============================================================================
static func _build_eientei(b: MeshBuilder) -> void:
	# 1. Moon-Viewing Offering Table (月見台・三方と月見団子) on the Pavilion Deck (-1.0, 0.60, 3.2)
	var deck := Vector3(-1.0, 0.60, 3.2)
	var wood_hinoki := Color(0.68, 0.55, 0.38)
	var lacquer_red := Color(0.58, 0.11, 0.09)
	var lacquer_blk := Color(0.14, 0.12, 0.11)
	var porcelain := Color(0.92, 0.90, 0.85)
	var gold := Color(0.76, 0.60, 0.25)

	# Low lacquered viewing table
	b.box(deck + Vector3(0.0, 0.24, 0.0), Vector3(0.96, 0.05, 0.64), lacquer_blk, 4)
	b.box(deck + Vector3(0.0, 0.268, 0.0), Vector3(0.92, 0.015, 0.60), lacquer_red, 4)
	for sx in [-0.40, 0.40]:
		for sz in [-0.24, 0.24]:
			b.box(deck + Vector3(sx, 0.12, sz), Vector3(0.055, 0.24, 0.055), lacquer_blk, 4)

	# Hinoki Sanbo (three-sided offering stand) + 15-ball Tsukimi Dango pyramid
	var sanbo := deck + Vector3(-0.18, 0.275, 0.0)
	b.box(sanbo + Vector3(0.0, 0.08, 0.0), Vector3(0.18, 0.16, 0.18), wood_hinoki, 1)
	b.box(sanbo + Vector3(0.0, 0.175, 0.0), Vector3(0.32, 0.032, 0.32), wood_hinoki, 1)
	# Layer 1 (3x3 = 9 dango)
	var r_d := 0.040
	for ix in range(-1, 2):
		for iz in range(-1, 2):
			b.sphere(sanbo + Vector3(float(ix) * 0.076, 0.225, float(iz) * 0.076), r_d, porcelain, 2, 4, 7)
	# Layer 2 (2x2 = 4 dango)
	for ix in [-0.038, 0.038]:
		for iz in [-0.038, 0.038]:
			b.sphere(sanbo + Vector3(ix, 0.285, iz), r_d, porcelain, 2, 4, 7)
	# Top crown dango
	b.sphere(sanbo + Vector3(0.0, 0.342, 0.0), r_d, porcelain, 2, 4, 7)

	# Sake tokkuri flask & gilded sake cup on right side of offering table
	var flask := deck + Vector3(0.24, 0.275, 0.06)
	b.cylinder(flask, flask + Vector3(0.0, 0.13, 0.0), 0.048, 0.058, porcelain, porcelain, 8, 2, false, false)
	b.cylinder(flask + Vector3(0.0, 0.13, 0.0), flask + Vector3(0.0, 0.21, 0.0), 0.058, 0.022, porcelain, porcelain, 8, 2, false, false)
	b.cylinder(flask + Vector3(0.0, 0.21, 0.0), flask + Vector3(0.0, 0.26, 0.0), 0.022, 0.030, gold, gold, 8, 5, true, false)
	# Two red-gold sakazuki cups
	for cx in [0.10, 0.34]:
		var cup := deck + Vector3(cx, 0.275, -0.11)
		b.cylinder(cup, cup + Vector3(0.0, 0.036, 0.0), 0.022, 0.046, lacquer_red, gold, 8, 4, true, false)

	# Celadon porcelain vase with arching golden Susuki pampas grass plumes
	var vase := deck + Vector3(0.28, 0.275, -0.16)
	b.cylinder(vase, vase + Vector3(0.0, 0.22, 0.0), 0.052, 0.044, Color(0.42, 0.56, 0.52), Color(0.50, 0.64, 0.58), 8, 2, true, false)
	for si in 5:
		var ang := float(si) * 1.25 + 0.3
		var d := Vector3(cos(ang), 0.0, sin(ang))
		var p0 := vase + Vector3(0.0, 0.22, 0.0)
		var p1 := p0 + Vector3.UP * 0.36 + d * 0.14
		var p2 := p1 + Vector3.UP * 0.14 + d * 0.24
		b.cylinder(p0, p1, 0.008, 0.006, Color(0.48, 0.54, 0.32), Color(0.68, 0.64, 0.40), 4, 13, false, false)
		b.cylinder(p1, p2, 0.022, 0.004, Color(0.86, 0.80, 0.62), Color(0.95, 0.90, 0.76), 5, 2, true, false)

	# 2. Sculpted Yukimi-doro (雪見灯籠 Snow-Viewing Stone Lantern) by Pond NW Shore (-7.6, -0.16, 8.8)
	var yuki := Vector3(-7.6, -0.16, 8.8)
	var gran := Color(0.52, 0.51, 0.48)
	var gran_moss := Color(0.42, 0.46, 0.38)
	# 3 arched granite tripod legs resting in the shallow pond edge
	for li in 3:
		var a := float(li) * TAU / 3.0 + 0.4
		var foot := yuki + Vector3(cos(a) * 0.56, -0.06, sin(a) * 0.56)
		var knee := yuki + Vector3(cos(a) * 0.42, 0.44, sin(a) * 0.42)
		var top  := yuki + Vector3(cos(a) * 0.16, 0.74, sin(a) * 0.16)
		b.cylinder(foot, knee, 0.095, 0.082, gran_moss, gran, 6, 3, false, false)
		b.cylinder(knee, top, 0.082, 0.075, gran, gran, 6, 3, false, false)
	# Hexagonal stone platform (chudai)
	b.cylinder(yuki + Vector3(0, 0.72, 0), yuki + Vector3(0, 0.86, 0), 0.34, 0.46, gran, gran, 6, 3, true, true)
	# Glowing paper fire-box core (k=7) framed by 6 granite corner mullions
	b.cylinder(yuki + Vector3(0, 0.86, 0), yuki + Vector3(0, 1.24, 0), 0.24, 0.24, Color(1.0, 0.82, 0.52), Color(1.0, 0.76, 0.44), 6, 7, false, false)
	for mi in 6:
		var a := float(mi) * TAU / 6.0
		var p := yuki + Vector3(cos(a) * 0.27, 0.86, sin(a) * 0.27)
		b.cylinder(p, p + Vector3(0, 0.40, 0), 0.036, 0.034, gran, gran, 5, 3, false, false)
	# Wide umbrella hexagonal stone roof (kasa) + lotus bud finial (hoju)
	b.cylinder(yuki + Vector3(0, 1.24, 0), yuki + Vector3(0, 1.44, 0), 0.82, 0.48, gran_moss, gran, 6, 3, false, true)
	b.cylinder(yuki + Vector3(0, 1.44, 0), yuki + Vector3(0, 1.62, 0), 0.48, 0.14, gran, gran, 6, 3, true, false)
	b.sphere(yuki + Vector3(0, 1.68, 0), 0.11, gran, 3, 4, 6)

	# 3. Tsukubai Stone Water Basin & Shishi-odoshi (鹿威し) on East Pond Bank (4.8, -0.10, 7.6)
	var tsu := Vector3(4.8, -0.10, 7.6)
	b.cylinder(tsu, tsu + Vector3(0, 0.42, 0), 0.44, 0.40, gran_moss, gran, 8, 3, true, false)
	b.cylinder(tsu + Vector3(0, 0.36, 0), tsu + Vector3(0, 0.435, 0), 0.26, 0.26, Color(0.10, 0.19, 0.18), Color(0.12, 0.22, 0.20), 8, 5, true, false)
	# Bamboo kakehi water spout & tipping shishi-odoshi clapper
	var bcol := Color(0.36, 0.50, 0.24)
	b.cylinder(tsu + Vector3(0.42, 0.0, -0.22), tsu + Vector3(0.42, 0.92, -0.22), 0.052, 0.048, bcol, bcol, 7, 13, true, false)
	b.cylinder(tsu + Vector3(0.44, 0.84, -0.22), tsu + Vector3(0.06, 0.72, -0.04), 0.036, 0.032, bcol, bcol, 6, 13, true, false)
	# Tipping bamboo tube on paired wooden posts
	for sgn in [-1.0, 1.0]:
		b.cylinder(tsu + Vector3(0.28, 0.0, 0.24 + sgn * 0.10), tsu + Vector3(0.28, 0.52, 0.24 + sgn * 0.10), 0.026, 0.024, bcol * 0.85, bcol, 5, 13, true, false)
	b.cylinder(tsu + Vector3(0.54, 0.24, 0.24), tsu + Vector3(-0.04, 0.58, 0.24), 0.042, 0.040, bcol, bcol * 1.08, 6, 13, true, true)
	# Dark river cobbles at base
	for ci in 7:
		var ca := float(ci) * 0.92
		b.sphere(tsu + Vector3(cos(ca) * 0.56, 0.04, sin(ca) * 0.52), 0.11 + 0.03 * float(ci % 3), Color(0.32, 0.34, 0.31), 3, 3, 6)

	# 4. Blooming Floating Water Lilies & Cupped Pink/Ivory Lotus Flowers across Moon Pond (y = -0.145)
	var pond_clusters := [
		Vector3(-4.2, -0.145, 11.5),
		Vector3(1.8, -0.145, 14.5),
		Vector3(-6.2, -0.145, 16.5),
		Vector3(-1.8, -0.145, 8.6),
		Vector3(2.8, -0.145, 10.2),
	]
	for ci in pond_clusters.size():
		var cpos: Vector3 = pond_clusters[ci]
		for pi in 7:
			var ang := float(pi) * 2.39996 + float(ci) * 1.1
			var dist := 0.22 + 0.28 * float(pi % 4)
			var pad_p := cpos + Vector3(cos(ang) * dist, 0.008 * float(pi % 2), sin(ang) * dist)
			var pad_r := 0.19 + 0.045 * float(pi % 3)
			var pad_col := Color(0.18, 0.38, 0.17).lerp(Color(0.28, 0.46, 0.21), float(pi % 3) * 0.5)
			b.cylinder(pad_p, pad_p + Vector3(0.0, 0.014, 0.0), pad_r, pad_r * 0.96, pad_col, pad_col * 1.08, 7, 9, true, false)
		# 2 sculptural multi-petal lotus blooms per cluster!
		for fi in 2:
			var fa := float(fi) * 2.8 + float(ci) * 0.7
			var fp := cpos + Vector3(cos(fa) * 0.32, 0.025, sin(fa) * 0.32)
			var petal_col := Color(0.98, 0.78, 0.84) if (ci + fi) % 2 == 0 else Color(0.97, 0.94, 0.88)
			for ring in 2:
				var n_pet := 7 if ring == 0 else 5
				for k in n_pet:
					var pa := float(k) * TAU / float(n_pet) + float(ring) * 0.45
					var pd := Vector3(cos(pa), 0.0, sin(pa))
					var ps := Vector3(-pd.z, 0.0, pd.x)
					var len_p := 0.15 if ring == 0 else 0.105
					var lift := 0.055 if ring == 0 else 0.095
					var p_tip := fp + pd * len_p + Vector3.UP * lift
					var p_l := fp + pd * (len_p * 0.48) - ps * 0.042 + Vector3.UP * (lift * 0.45)
					var p_r := fp + pd * (len_p * 0.48) + ps * 0.042 + Vector3.UP * (lift * 0.45)
					b.quad(fp, p_l, p_tip, p_r, petal_col, 2)
			b.sphere(fp + Vector3(0.0, 0.045, 0.0), 0.036, gold, 5, 3, 6)

	# 5. Eirin's Apothecary Glazed Ceramic Medicine Jars along Inner Veranda (9.2, 0.60, -1.8)
	var apoth := Vector3(9.2, 0.60, -1.8)
	var jar_specs := [
		[Vector3(0.0, 0.0, 0.0), 0.17, 0.42, Color(0.24, 0.36, 0.42)],
		[Vector3(-0.34, 0.0, 0.16), 0.14, 0.34, Color(0.46, 0.32, 0.22)],
		[Vector3(0.22, 0.0, 0.30), 0.13, 0.28, Color(0.32, 0.42, 0.34)],
	]
	for js in jar_specs:
		var jp: Vector3 = apoth + js[0]
		var jr: float = js[1]; var jh: float = js[2]; var jc: Color = js[3]
		b.cylinder(jp, jp + Vector3(0, jh * 0.55, 0), jr * 0.72, jr, jc * 0.88, jc, 8, 2, false, false)
		b.cylinder(jp + Vector3(0, jh * 0.55, 0), jp + Vector3(0, jh * 0.90, 0), jr, jr * 0.48, jc, jc * 1.06, 8, 2, false, false)
		b.cylinder(jp + Vector3(0, jh * 0.90, 0), jp + Vector3(0, jh, 0), jr * 0.52, jr * 0.52, Color(0.62, 0.48, 0.32), Color(0.66, 0.52, 0.35), 8, 1, true, false)


# =============================================================================
# MYOUREN TEMPLE (命莲寺): Carved Chozuya Water Purification Pavilion,
# Ornate Bronze Temple Incense Burner (Jokoro), Twin Bronze Temple Lanterns
# (Dodoro), and Palanquin Ship (宝船) Deck Cargo, Ropes & Bow Lanterns.
# =============================================================================
static func _build_myouren(b: MeshBuilder) -> void:
	var gran := Color(0.54, 0.53, 0.50)
	var gran_dark := Color(0.42, 0.43, 0.40)
	var timber_dark := Color(0.38, 0.24, 0.16)
	var lacquer := Color(0.56, 0.11, 0.09)
	var bronze := Color(0.32, 0.34, 0.28)
	var gold := Color(0.76, 0.60, 0.25)
	var roof_blue := Color(0.24, 0.31, 0.41)

	# 1. Traditional Temple Chozuya (手水舎 Water Purification Pavilion) on West Courtyard (-12.5, -0.02, 22.0)
	var cho := Vector3(-12.5, -0.02, 22.0)
	# Raised cut-granite curb platform
	b.box(cho + Vector3(0.0, 0.09, 0.0), Vector3(3.4, 0.18, 2.5), gran, 3)
	# 4 heavy timber pillars seated on carved granite base stones (soseki)
	for sx in [-1.25, 1.25]:
		for sz in [-0.85, 0.85]:
			var pp := cho + Vector3(sx, 0.18, sz)
			b.cylinder(pp, pp + Vector3(0, 0.16, 0), 0.20, 0.16, gran_dark, gran, 8, 3, true, false)
			b.cylinder(pp + Vector3(0, 0.16, 0), pp + Vector3(0, 2.65, 0), 0.115, 0.105, timber_dark, timber_dark * 1.08, 8, 1, false, false)
	# Tie beams, eave purlins & bracket rafters
	for sz in [-0.85, 0.85]:
		b.box(cho + Vector3(0.0, 2.58, sz), Vector3(2.90, 0.16, 0.15), timber_dark, 1)
	for sx in [-1.25, 1.25]:
		b.box(cho + Vector3(sx, 2.68, 0.0), Vector3(0.15, 0.16, 2.15), timber_dark, 1)
	b.box(cho + Vector3(0.0, 2.82, 0.0), Vector3(3.2, 0.12, 2.3), timber_dark * 0.92, 1)
	# Graceful curved hipped tiled roof + gilded ridge finials
	b.hip_roof(cho + Vector3(0.0, 2.86, 0.0), 4.5, 3.6, 1.75, 0.18, 1.28, roof_blue, 0, 0.16)
	for sx in [-0.92, 0.92]:
		b.sphere(cho + Vector3(sx, 4.24, 0.0), 0.10, gold, 5, 4, 6)
	# Carved rectangular granite water basin (chozubachi) with mirror water surface
	b.box(cho + Vector3(0.0, 0.48, 0.0), Vector3(1.56, 0.62, 0.88), gran_dark, 3)
	b.box(cho + Vector3(0.0, 0.78, 0.0), Vector3(1.30, 0.04, 0.64), Color(0.10, 0.20, 0.22), 5)
	# Bamboo water spout beam & 2 wooden purification ladles (hishaku)
	var bam := Color(0.38, 0.50, 0.25)
	b.cylinder(cho + Vector3(-0.78, 0.82, -0.34), cho + Vector3(0.78, 0.82, -0.34), 0.036, 0.036, bam, bam, 6, 13, true, true)
	for lx in [-0.34, 0.34]:
		# Ladle handle + bamboo cup resting across rim
		b.cylinder(cho + Vector3(lx, 0.85, -0.36), cho + Vector3(lx, 0.85, 0.24), 0.011, 0.011, Color(0.68, 0.55, 0.36), Color(0.68, 0.55, 0.36), 5, 1, true, true)
		b.cylinder(cho + Vector3(lx, 0.82, -0.05), cho + Vector3(lx, 0.91, -0.05), 0.055, 0.055, Color(0.66, 0.54, 0.36), Color(0.72, 0.58, 0.40), 7, 1, true, false)
	# Warm hanging paper lantern under Chozuya center beam (k=7)
	b.cylinder(cho + Vector3(0.0, 2.38, 0.0), cho + Vector3(0.0, 2.74, 0.0), 0.14, 0.14, Color(1.0, 0.78, 0.44), Color(1.0, 0.72, 0.38), 8, 7, true, true)
	b.cylinder(cho + Vector3(0.0, 2.74, 0.0), cho + Vector3(0.0, 2.86, 0.0), 0.02, 0.02, bronze, bronze, 5, 5, false, false)

	# 2. Ornate Bronze Temple Incense Burner (常香炉 Jokoro) on East Courtyard Apron (6.8, -0.02, 12.2)
	var joko := Vector3(6.8, -0.02, 12.2)
	# Two-tier octagonal granite dais
	b.cylinder(joko, joko + Vector3(0, 0.16, 0), 1.05, 0.98, gran_dark, gran, 8, 3, true, false)
	b.cylinder(joko + Vector3(0, 0.16, 0), joko + Vector3(0, 0.56, 0), 0.74, 0.66, gran, gran * 1.05, 8, 3, true, false)
	# Sculpted cast-bronze cauldron on tripod feet with gilded lotus rim & ash bed
	for fi in 3:
		var fa := float(fi) * TAU / 3.0
		b.cylinder(joko + Vector3(cos(fa) * 0.42, 0.56, sin(fa) * 0.42),
			joko + Vector3(cos(fa) * 0.36, 0.84, sin(fa) * 0.36), 0.095, 0.085, bronze, bronze, 6, 5, false, false)
	b.cylinder(joko + Vector3(0, 0.78, 0), joko + Vector3(0, 1.24, 0), 0.54, 0.62, bronze * 0.90, bronze * 1.08, 10, 5, false, true)
	b.cylinder(joko + Vector3(0, 1.24, 0), joko + Vector3(0, 1.32, 0), 0.66, 0.64, gold * 0.82, gold, 10, 5, true, false)
	# Pale grey incense ash mound + small glowing incense bundle sticks
	b.cylinder(joko + Vector3(0, 1.32, 0), joko + Vector3(0, 1.36, 0), 0.48, 0.40, Color(0.62, 0.61, 0.58), Color(0.70, 0.68, 0.64), 8, 3, true, false)
	for si in 5:
		var sa := float(si) * 1.25
		b.cylinder(joko + Vector3(cos(sa) * 0.12, 1.35, sin(sa) * 0.12),
			joko + Vector3(cos(sa) * 0.15, 1.54, sin(sa) * 0.15), 0.012, 0.010, Color(0.32, 0.25, 0.20), Color(1.0, 0.56, 0.22), 4, 7, true, false)
	# Curved bronze pagoda canopy over the Jokoro on 4 corner bronze rods
	for ci in 4:
		var ca := float(ci) * PI * 0.5 + PI * 0.25
		var p := joko + Vector3(cos(ca) * 0.56, 1.28, sin(ca) * 0.56)
		b.cylinder(p, p + Vector3(0, 0.88, 0), 0.032, 0.028, bronze, bronze, 5, 5, false, false)
	b.hip_roof(joko + Vector3(0, 2.14, 0), 1.65, 1.65, 0.0, 0.0, 0.64, bronze * 1.05, 5, 0.08)

	# 3. Pair of Ornate Bronze Temple Lanterns (銅灯籠 Dodoro) Flanking Main Hall Stairs (±4.25, -0.02, 10.6)
	for sx in [-4.25, 4.25]:
		var dl := Vector3(sx, -0.02, 10.6)
		b.cylinder(dl, dl + Vector3(0, 0.22, 0), 0.56, 0.48, gran_dark, gran, 6, 3, true, false)
		b.cylinder(dl + Vector3(0, 0.22, 0), dl + Vector3(0, 0.54, 0), 0.38, 0.28, bronze * 0.90, bronze, 6, 5, true, false)
		b.cylinder(dl + Vector3(0, 0.54, 0), dl + Vector3(0, 1.56, 0), 0.16, 0.14, bronze, bronze * 1.06, 8, 5, false, false)
		b.cylinder(dl + Vector3(0, 1.56, 0), dl + Vector3(0, 1.74, 0), 0.22, 0.44, bronze, gold * 0.78, 6, 5, true, false)
		# Warm glowing fire-box + 6 bronze corner posts
		b.cylinder(dl + Vector3(0, 1.74, 0), dl + Vector3(0, 2.24, 0), 0.26, 0.26, Color(1.0, 0.80, 0.46), Color(1.0, 0.72, 0.38), 6, 7, false, false)
		for mi in 6:
			var ma := float(mi) * TAU / 6.0
			var mp := dl + Vector3(cos(ma) * 0.30, 1.74, sin(ma) * 0.30)
			b.cylinder(mp, mp + Vector3(0, 0.52, 0), 0.028, 0.026, bronze, bronze, 4, 5, false, false)
		# Curved bronze pagoda roof & lotus finial
		b.cylinder(dl + Vector3(0, 2.24, 0), dl + Vector3(0, 2.46, 0), 0.74, 0.38, bronze * 1.04, bronze * 0.94, 6, 5, false, true)
		b.cylinder(dl + Vector3(0, 2.46, 0), dl + Vector3(0, 2.66, 0), 0.38, 0.10, bronze, gold, 6, 5, true, false)
		b.sphere(dl + Vector3(0, 2.74, 0), 0.10, gold, 5, 4, 6)

	# 4. Palanquin Ship (宝船) Deck Enrichment (y = 19.2, keeping starboard stair entry z≈44..47 clear!)
	# 4a. Brass-bound wooden supply chests & timber barrels at mid-starboard (40.6, 19.2, 42.0)
	var mid := Vector3(40.6, 19.2, 42.0)
	b.box(mid + Vector3(0.0, 0.36, 0.0), Vector3(1.15, 0.72, 0.68), timber_dark * 1.12, 1, 0.14)
	b.box(mid + Vector3(0.0, 0.74, 0.0), Vector3(1.18, 0.08, 0.70), gold * 0.85, 5, 0.14)
	for bx in [-0.42, 0.42]:
		b.box(mid + Vector3(bx, 0.36, 0.0), Vector3(0.08, 0.74, 0.71), gold * 0.82, 5, 0.14)
	# Twin oak barrels beside chest
	for boff in [Vector3(-0.92, 0.0, -0.18), Vector3(-0.62, 0.0, -0.78)]:
		var bp: Vector3 = mid + boff
		b.cylinder(bp, bp + Vector3(0, 0.42, 0), 0.25, 0.29, timber_dark, timber_dark * 1.12, 8, 1, false, false)
		b.cylinder(bp + Vector3(0, 0.42, 0), bp + Vector3(0, 0.82, 0), 0.29, 0.25, timber_dark * 1.12, timber_dark, 8, 1, true, false)
		b.cylinder(bp + Vector3(0, 0.22, 0), bp + Vector3(0, 0.27, 0), 0.285, 0.29, bronze, bronze, 8, 5, false, false)
		b.cylinder(bp + Vector3(0, 0.56, 0), bp + Vector3(0, 0.61, 0), 0.29, 0.285, bronze, bronze, 8, 5, false, false)

	# 4b. Coiled hemp mooring ropes & deck chest at port-aft (36.2, 19.2, 51.0)
	var aft := Vector3(36.2, 19.2, 51.0)
	var rope := Color(0.62, 0.52, 0.36)
	for r_layer in 3:
		var ry := 0.05 + float(r_layer) * 0.085
		var rr := 0.46 - float(r_layer) * 0.06
		b.cylinder(aft + Vector3(0, ry - 0.04, 0), aft + Vector3(0, ry + 0.04, 0), rr, rr * 0.96, rope * 0.90, rope * 1.04, 10, 1, true, false)
	b.box(aft + Vector3(0.10, 0.32, 1.05), Vector3(0.95, 0.64, 0.58), lacquer * 0.88, 4, -0.18)
	b.box(aft + Vector3(0.10, 0.65, 1.05), Vector3(0.98, 0.07, 0.60), gold, 5, -0.18)

	# 4c. Twin Ornate Gilded Deck Lantern Stanchions near ship rails (35.4, 19.2, 42.5) & (41.2, 19.2, 50.5)
	for lp in [Vector3(35.4, 19.2, 42.5), Vector3(41.2, 19.2, 50.5)]:
		b.cylinder(lp, lp + Vector3(0, 2.35, 0), 0.075, 0.062, lacquer, lacquer * 1.06, 7, 4, true, false)
		b.cylinder(lp + Vector3(0, 2.15, 0), lp + Vector3(0.0, 2.15, 0.42), 0.036, 0.030, gold, gold, 5, 5, true, false)
		b.cylinder(lp + Vector3(0.0, 1.72, 0.38), lp + Vector3(0.0, 2.10, 0.38), 0.14, 0.14, Color(1.0, 0.82, 0.46), Color(1.0, 0.74, 0.38), 8, 7, true, true)
		b.cylinder(lp + Vector3(0.0, 2.10, 0.38), lp + Vector3(0.0, 2.18, 0.38), 0.16, 0.08, bronze, gold, 8, 5, true, false)

extends RefCounted
# 운영자 · 봇 자동 플레이 (생산 · 채굴 · 정찰 · 시야 폭탄 · 공격 · 레이드 방어)
# game.gd 가 1초마다 tick() 을 불러요
var g
var cur = null
var cur_t := 0.0
var last_s := -99.0
var THR := 0.7
var danger: Array = []
var sp_last := {}

func army() -> Array:
	return g.bots.filter(func(u): return g.is_cmb(u.t))

func pw(u) -> float:
	if u.t == "h":
		return g.heal_v(u) * u.mh * 0.6
	return g.patk(u) * u.aspd * u.mh

func dfn(o) -> float:
	var s := 0.0
	for e in g.ens:
		if e.hp > 0 and e.get("oid", -1) == o.id:
			s += e.atk * e.aspd * e.hp
	s += o.atk * 3.0 / 1.3 * o.hp * 1.5
	return s

func idle_mines() -> Array:
	return g.mines.filter(func(m): return m.amt > 0 and g.seen(m.p) and not m.ev and g.outs.all(func(o): return o.cap or (o.p as Vector2).distance_to(m.p) > 330.0))

func tick() -> void:
	var B: Vector2 = g.B
	var S: Array = g.bots.filter(func(u): return u.t == "s")
	var M: Array = g.bots.filter(func(u): return u.t == "m")
	var A := army()
	var mines := idle_mines()
	# ── 정찰
	for u in S:
		sp_last[u.id] = u.p
	for k in sp_last.keys():
		if not S.any(func(q): return q.id == k):
			danger.append(sp_last[k])
			sp_last.erase(k)
	var left: Array = g.outs.filter(func(o): return not o.cap)
	var few: bool = left.size() <= 5
	var known: int = g.outs.filter(func(o): return not o.cap and g.seen(o.p)).size()
	var unexplored := false
	var taken: Array = []
	for u in S:
		if u.goal != null:
			taken.append(u.goal)
	for u in S:
		if u.goal != null:
			continue
		if u.lv < mini(11, 1 + int(g.t / 150.0)) and (u.p as Vector2).distance_to(g.B) < 300.0 and g.t - last_s < 20.0:
			continue
		var best = null
		var bs := 1e18
		var j := 1
		while j < g.GN:
			var i := 1
			while i < g.GN:
				if not g.exa(i, j):
					var p := Vector2(i * g.CELL + 20, j * g.CELL + 20)
					var bad := false
					for o in g.outs:
						if not o.cap and (o.p as Vector2).distance_to(p) < 330.0 and g.seen(o.p):
							bad = true
							break
					for q in danger:
						if (q as Vector2).distance_to(p) < 300.0:
							bad = true
							break
					for q in taken:
						if (q as Vector2).distance_to(p) < 500.0:
							bad = true
							break
					if not bad:
						var sc: float = 0.4 * p.distance_to(B) + p.distance_to(u.p)
						if few:
							var md := 1e9
							for o in left:
								md = minf(md, (o.p as Vector2).distance_to(p))
							sc = md * 3.0 + p.distance_to(u.p)
						if sc < bs:
							bs = sc
							best = p
				i += 3
			j += 3
		if best != null:
			unexplored = true
			u.goal = best
			taken.append(best)
	if known < 3 and g.vb_cd <= 0.0 and g.ore >= 60.0 and g.t > 240.0:
		var bp = null
		var bd := 1e18
		var j := 1
		while j < g.GN:
			var i := 1
			while i < g.GN:
				if not g.exa(i, j):
					var p := Vector2(i * g.CELL + 20, j * g.CELL + 20)
					var d: float = p.distance_to(B)
					if d < bd:
						bd = d
						bp = p
				i += 2
			j += 2
		if bp != null:
			g.aim = "vb"
			g.throw_at(bp + (bp - B).normalized() * 120.0)
			g.aim = ""
	for u in M:
		if u.mine == null:
			var bm = null
			var bd := 1e9
			for m in mines:
				var n: int = M.filter(func(q): return is_same(q.mine, m)).size()
				var d: float = (m.p as Vector2).distance_to(B) + 400.0 * n
				if n < 3 and d < bd:
					bd = d
					bm = m
			if bm == null and u.lv >= 6:
				for m in g.mines:
					if m.ev and m.amt > 0 and g.seen(m.p) and M.filter(func(q): return is_same(q.mine, m)).size() < 2:
						bm = m
						break
			if bm != null:
				u.mine = bm
				u.st = "go" if u.c == 0 else "back"
				u.goal = null
	# ── 돈 쓰기
	var guard := 0
	while guard < 30:
		guard += 1
		S = g.bots.filter(func(u): return u.t == "s")
		M = g.bots.filter(func(u): return u.t == "m")
		A = army()
		var ns := known < 3
		var res := 15 if (S.size() < 2 and ns) else 0
		var mt: int = mini(15, mini(3 + int(g.t / 50.0), mines.size() * 3))
		if ns and S.size() < (1 if g.t < 180 or M.size() < 3 else 2) and g.ore >= 15 and (M.size() >= 2 or S.is_empty()) and g.t - last_s > (25.0 if M.size() >= 5 else 50.0):
			last_s = g.t
			g.produce("s")
			continue
		if M.size() < mt and g.ore >= 35:
			g.produce("m")
			continue
		var slo = null
		for u in S:
			if u.lv < mini(11, 1 + int(g.t / 150.0)) and u.goal == null and (u.p as Vector2).distance_to(g.B) < 300.0:
				slo = u
		if slo != null and g.ore >= g.lvup_cost(slo):
			g.lvup_one(slo)
			continue
		var mlo = null
		for u in M:
			if u.lv < mini(6, 1 + int(g.t / 150.0)) and (mlo == null or u.lv < mlo.lv):
				mlo = u
		if mlo != null and g.ore >= g.lvup_cost(mlo) + 20:
			g.lvup_one(mlo)
			continue
		# 진화
		var evd := false
		for u in A:
			if u.lv >= 11 and u.ev < 3 and g.stone >= g.EVC[u.ev]:
				g.stone -= g.EVC[u.ev]
				u.ev += 1
				g.calc(u)
				evd = true
				break
		if evd:
			continue
		var n_all: int = A.size() + g.dead.size()
		var want: int = mini(40, 6 + 2 * g.captured() + int(g.t / 90.0))
		if n_all < want:
			var nc: int = A.filter(func(u): return u.t == "c").size()
			var nr: int = A.filter(func(u): return u.t == "r").size()
			var nh: int = A.filter(func(u): return u.t == "h").size()
			var k := "c"
			if nh * 5 < n_all - 3:
				k = "h"
			elif nr < nc:
				k = "r"
			if g.ore >= g.UT[k].c + res:
				g.produce(k)
				continue
			break
		var lo = null
		for u in A:
			if u.lv < 11 and (lo == null or u.lv < lo.lv):
				lo = u
		if lo != null and g.ore >= g.lvup_cost(lo) + res:
			g.lvup_one(lo)
			continue
		break
	# ── 전투
	A = army()
	var raiders: Array = g.ens.filter(func(e): return e.raid and e.hp > 0 and (e.p as Vector2).distance_to(B) < 900.0)
	if not raiders.is_empty():
		var r0 = raiders[0]
		for u in A:
			if u.t != "h" and (u.tgt == null or not u.tgt.get("raid", false)):
				u.sq = null
				u.goal = null
				u.tgt = r0
		cur = null
		return
	if cur != null and (cur.cap or g.t - cur_t > 150.0):
		cur = null
	if cur != null:
		return
	if A.size() < 4:
		return
	var hp := 0.0
	var mh := 0.0
	var P := 0.0
	for u in A:
		hp += u.hp
		mh += u.mh
		P += pw(u)
	var home: int = A.filter(func(u): return (u.p as Vector2).distance_to(B) < 500.0).size()
	if hp / mh < 0.75 or home < A.size() * 0.6:
		if home < A.size() * 0.6:
			for u in A:
				if u.tgt == null and u.goal == null and u.sq == null and (u.p as Vector2).distance_to(B) > 500.0:
					g.clear_sel()
					u.sel = true
					g.command_move([u], B + Vector2(g.rng.randf_range(50, 200), g.rng.randf_range(-200, -50)))
		return
	var bo = null
	var bsc := 1e18
	for o in g.outs:
		if o.cap or not g.seen(o.p):
			continue
		var r: float = P / maxf(1.0, dfn(o))
		var full: bool = A.size() + g.dead.size() >= 40
		if r < THR and not (full and r > THR * 0.6):
			continue
		var sc: float = dfn(o) + 2.0 * (o.p as Vector2).distance_to(B)
		if sc < bsc:
			bsc = sc
			bo = o
	if bo == null:
		return
	g.clear_sel()
	for u in A:
		u.sel = true
	g._command(bo.p)
	g.clear_sel()
	cur = bo
	cur_t = g.t

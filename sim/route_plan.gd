class_name RoutePlan
extends RefCounted
## 考试路线：关键点 → Chaikin 平滑 → 0.5m 重采样 → 速度曲线（曲率限速 + 前后向加减速）。
## 同时供自动驾驶（纯追踪）与考试判定（按路线里程 s 划分项目窗口）使用。

## 关键点：[名称, x, z, 目标速度 km/h, 转向灯(0无 1左 2右), 信号灯轴(""|"ns"|"ew")]
const KEYS := [
	# ── 起步 → 直线行驶（右侧车道 x=+5.25）──
	["start", 8.40, 48.0, 0.0, 1, ""],
	["", 8.15, 42.0, 7.0, 1, ""],
	["", 6.90, 33.0, 11.0, 1, ""],
	["", 5.90, 24.0, 15.0, 1, ""],
	["started", 5.30, 13.0, 19.0, 1, ""],
	["", 5.25, 2.0, 23.0, 0, ""],
	["", 5.25, -30.0, 29.0, 0, ""],
	["st_a", 5.25, -60.0, 32.0, 0, ""],
	["", 5.25, -110.0, 34.0, 0, ""],
	["st_b", 5.25, -160.0, 34.0, 0, ""],
	# ── 加减档 ──
	["gr_a", 5.25, -163.0, 26.0, 0, ""],
	["", 5.25, -200.0, 36.0, 0, ""],
	["", 5.25, -236.0, 46.0, 0, ""],
	["", 5.25, -258.0, 32.0, 0, ""],
	["gr_b", 5.25, -276.0, 17.0, 0, ""],
	# ── 路口直行 ──
	["jA_z0", 5.25, -279.0, 22.0, 0, ""],
	["", 5.25, -291.0, 22.0, 0, "ns"],
	["", 5.25, -300.0, 26.0, 0, ""],
	["jA_done", 5.25, -322.0, 30.0, 0, ""],
	# ── 变更车道（右 5.25 → 左 1.75）──
	["lc_a", 5.25, -334.0, 30.0, 1, ""],
	["", 5.10, -356.0, 30.0, 1, ""],
	["", 3.60, -376.0, 31.0, 1, ""],
	["", 1.90, -386.0, 32.0, 1, ""],
	["lc_b", 1.75, -392.0, 34.0, 2, ""],
	# ── 驶回右道 → 超车 ──
	["", 1.75, -414.0, 34.0, 2, ""],
	["", 3.70, -428.0, 34.0, 2, ""],
	["", 5.15, -438.0, 32.0, 1, ""],
	["oc_a", 5.20, -446.0, 32.0, 1, ""],
	["", 4.95, -458.0, 34.0, 1, ""],
	["", 3.55, -468.0, 36.0, 1, ""],
	["", 2.00, -478.0, 38.0, 1, ""],
	["", 1.78, -488.0, 40.0, 1, ""],
	["", 1.75, -506.0, 42.0, 1, ""],
	["", 1.75, -510.0, 42.0, 2, ""],
	["", 1.75, -530.0, 40.0, 2, ""],
	["", 3.60, -548.0, 38.0, 2, ""],
	["", 5.10, -556.0, 34.0, 2, ""],
	["oc_b", 5.25, -562.0, 30.0, 0, ""],
	["", 5.25, -566.0, 28.0, 0, ""],
	# ── 公共汽车站 / 学校区域 / 人行横道 / 会车 ──
	["bus0", 5.25, -572.0, 27.0, 0, ""],
	["bus1", 5.25, -598.0, 27.0, 0, ""],
	["sch0", 5.25, -606.0, 27.0, 0, ""],
	["sch1", 5.25, -634.0, 27.0, 0, ""],
	["cw0", 5.25, -642.0, 26.0, 0, ""],
	["cw1", 5.25, -664.0, 26.0, 0, ""],
	["mt0", 5.25, -668.0, 26.0, 0, ""],
	["mt1", 5.25, -700.0, 26.0, 1, ""],
	# ── 变道至左道 → 掉头 ──
	["", 5.20, -712.0, 22.0, 1, ""],
	["", 4.95, -722.0, 18.0, 1, ""],
	["", 4.20, -730.0, 15.0, 1, ""],
	["", 3.20, -738.0, 12.0, 1, ""],
	["", 1.95, -742.0, 10.0, 1, ""],
	["ut_a", 2.20, -745.0, 9.0, 1, ""],
	["", 2.65, -749.5, 8.0, 1, ""],
	["", 3.05, -754.0, 8.0, 1, ""],
	["", 2.53, -756.0, 8.0, 1, ""],
	["", 1.10, -757.4, 8.0, 1, ""],
	["", -0.85, -757.9, 8.0, 1, ""],
	["", -2.80, -757.4, 8.0, 1, ""],
	["", -4.23, -756.0, 9.0, 1, ""],
	["", -4.75, -754.0, 10.0, 1, ""],
	["", -5.10, -748.0, 13.0, 1, ""],
	["", -5.25, -736.0, 16.0, 1, ""],
	["", -5.25, -720.0, 18.0, 1, ""],
	["ut_b", -5.25, -704.0, 20.0, 0, ""],
	# ── 南行回程（-5.25 右道 → 变道至 -1.75 左道）──
	["", -5.25, -692.0, 22.0, 1, ""],
	["", -5.10, -674.0, 24.0, 1, ""],
	["", -1.90, -662.0, 26.0, 1, ""],
	["", -1.75, -654.0, 27.0, 0, ""],
	["", -1.75, -640.0, 28.0, 0, ""],
	["", -1.75, -616.0, 28.0, 0, ""],
	["", -1.75, -590.0, 28.0, 0, ""],
	["", -1.75, -560.0, 28.0, 0, ""],
	["", -1.75, -530.0, 31.0, 0, ""],
	["", -1.75, -470.0, 36.0, 0, ""],
	["", -1.75, -400.0, 36.0, 0, ""],
	["", -1.75, -350.0, 26.0, 1, ""],
	# ── 路口左转（进入南街东行右侧车道 z=-294.75）──
	["lt_a", -1.75, -336.0, 20.0, 1, ""],
	["", -1.75, -318.0, 14.0, 1, ""],
	["", -1.75, -310.0, 13.0, 1, "ns"],
	["", -1.70, -304.5, 12.0, 1, ""],
	["", -1.20, -299.6, 12.0, 1, ""],
	["", 0.40, -296.2, 13.0, 1, ""],
	["", 4.00, -294.9, 15.0, 1, ""],
	["", 10.0, -294.75, 18.0, 1, ""],
	["", 18.0, -294.75, 21.0, 1, ""],
	["lt_b", 26.0, -294.75, 24.0, 0, ""],
	# ── 南街东行 → 路口右转 ──
	["", 60.0, -294.75, 34.0, 0, ""],
	["", 100.0, -294.75, 32.0, 2, ""],
	["", 126.0, -294.75, 24.0, 2, ""],
	["rt_a", 136.0, -294.75, 16.0, 2, ""],
	["", 150.0, -294.75, 12.0, 2, "ew"],
	["", 152.2, -294.3, 11.0, 2, ""],
	["", 154.2, -292.2, 11.0, 2, ""],
	["", 154.75, -288.0, 12.0, 2, ""],
	["", 154.75, -280.0, 15.0, 2, ""],
	["rt_b", 154.75, -272.0, 20.0, 2, ""],
	# ── 东远路南行 → 靠边停车 ──
	["", 154.75, -252.0, 26.0, 2, ""],
	["", 154.75, -236.0, 16.0, 2, ""],
	["", 154.45, -226.0, 10.0, 2, ""],
	["pk_a", 154.30, -218.0, 6.0, 2, ""],
	["", 154.12, -208.0, 3.0, 2, ""],
	["park", 154.07, -197.0, 0.0, 2, ""],
]

const DS := 0.5
const A_LAT := 2.0
const A_ACC := 1.3
const A_DEC := 1.7

var pts := PackedVector2Array()
var s_arr := PackedFloat32Array()
var vmax := PackedFloat32Array()
var sig := PackedInt32Array()
var marks: Dictionary = {}
var lights: Array = []
var total_s := 0.0


func build() -> void:
	var key_pts := PackedVector2Array()
	for k in KEYS:
		key_pts.append(Vector2(k[1], k[2]))
	var smooth := _chaikin(key_pts, 3)

	# ── 重采样 ──
	pts = PackedVector2Array()
	s_arr = PackedFloat32Array()
	pts.append(smooth[0])
	s_arr.append(0.0)
	var next_d := DS
	var travelled := 0.0
	for i in range(1, smooth.size()):
		var a := smooth[i - 1]
		var b := smooth[i]
		var seg := a.distance_to(b)
		if seg <= 1e-6:
			continue
		var seg_start := travelled
		travelled += seg
		while next_d <= travelled + 1e-6:
			var t := (next_d - seg_start) / seg
			pts.append(a.lerp(b, clampf(t, 0.0, 1.0)))
			s_arr.append(next_d)
			next_d += DS
	total_s = s_arr[s_arr.size() - 1]
	var n := pts.size()

	# ── 关键点里程 ──
	var key_s := PackedFloat32Array()
	var key_v := PackedFloat32Array()
	var key_sig := PackedInt32Array()
	for k in KEYS:
		var kp := Vector2(k[1], k[2])
		var nr := nearest(kp, -1, 1000000)
		var ks: float = nr.s
		if k[0] != "":
			marks[k[0]] = ks
		if k[5] != "":
			lights.append({"s": ks, "axis": k[5], "pos": kp})
		key_s.append(ks)
		key_v.append(float(k[3]) / 3.6)
		key_sig.append(int(k[4]))
	# 保证关键点里程单调（防坐标误差）
	for i in range(1, key_s.size()):
		if key_s[i] < key_s[i - 1]:
			key_s[i] = key_s[i - 1]

	# ── 速度/信号灯按关键点插值 ──
	var v_raw := PackedFloat32Array()
	v_raw.resize(n)
	sig = PackedInt32Array()
	sig.resize(n)
	var j := 0
	for i in n:
		var s := s_arr[i]
		while j < key_s.size() - 2 and key_s[j + 1] < s:
			j += 1
		var s0 := key_s[j]
		var s1 := key_s[j + 1]
		var t := 0.0 if s1 <= s0 else clampf((s - s0) / (s1 - s0), 0.0, 1.0)
		v_raw[i] = lerpf(key_v[j], key_v[j + 1], t)
		sig[i] = key_sig[j]

	# ── 曲率限速 ──
	vmax = PackedFloat32Array()
	vmax.resize(n)
	for i in n:
		var i0 := maxi(i - 2, 0)
		var i2 := mini(i + 2, n - 1)
		var v1 := pts[i] - pts[i0]
		var v2 := pts[i2] - pts[i]
		var cap := 99.0
		if v1.length() > 0.01 and v2.length() > 0.01:
			var ang := absf(v1.angle_to(v2))
			var arc := s_arr[i2] - s_arr[i0]
			if arc > 0.01:
				var kappa := ang / arc
				if kappa > 1e-4:
					cap = sqrt(A_LAT / kappa)
		vmax[i] = minf(v_raw[i], cap)
	# 终点必须停车
	if n > 0:
		vmax[n - 1] = 0.0
	# 后向：提前减速
	for i in range(n - 2, -1, -1):
		var lim := sqrt(vmax[i + 1] * vmax[i + 1] + 2.0 * A_DEC * DS)
		if lim < vmax[i]:
			vmax[i] = lim
	# 前向：加速能力
	for i in range(1, n):
		var reach := sqrt(vmax[i - 1] * vmax[i - 1] + 2.0 * A_ACC * DS)
		if reach < vmax[i]:
			vmax[i] = reach


func _chaikin(src: PackedVector2Array, iters: int) -> PackedVector2Array:
	var cur := src
	for _it in iters:
		var out := PackedVector2Array()
		out.append(cur[0])
		for i in range(cur.size() - 1):
			var a := cur[i]
			var b := cur[i + 1]
			out.append(a.lerp(b, 0.25))
			out.append(a.lerp(b, 0.75))
		out.append(cur[cur.size() - 1])
		cur = out
	return cur


func nearest(p: Vector2, hint: int = -1, window: int = 90) -> Dictionary:
	var n := pts.size()
	var lo := 0
	var hi := n - 1
	if hint >= 0:
		lo = maxi(0, hint - window)
		hi = mini(n - 1, hint + window)
	var bi := lo
	var bd := 1e18
	for i in range(lo, hi + 1):
		var d := pts[i].distance_squared_to(p)
		if d < bd:
			bd = d
			bi = i
	var best_s := s_arr[bi]
	var best_d2 := bd
	for k in [bi - 1, bi]:
		if k < 0 or k + 1 >= n:
			continue
		var a := pts[k]
		var ab := pts[k + 1] - a
		var l2 := ab.length_squared()
		if l2 < 1e-9:
			continue
		var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var q := a + ab * t
		var d2 := q.distance_squared_to(p)
		if d2 <= best_d2 + 1e-9:
			best_d2 = d2
			best_s = lerpf(s_arr[k], s_arr[k + 1], t)
	return {"i": bi, "s": best_s, "dist": sqrt(best_d2)}


func idx_at(s: float) -> int:
	return clampi(int(round(s / DS)), 0, pts.size() - 1)


func point_at(s: float) -> Vector2:
	var f := clampf(s / DS, 0.0, float(pts.size() - 1))
	var i := int(f)
	var t := f - float(i)
	if i >= pts.size() - 1:
		return pts[pts.size() - 1]
	return pts[i].lerp(pts[i + 1], t)


func vmax_at(s: float) -> float:
	return vmax[idx_at(s)]


func mark(n: String) -> float:
	return marks.get(n, 0.0)

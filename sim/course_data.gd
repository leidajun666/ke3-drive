class_name CourseData
extends RefCounted
## 考场静态数据与几何工具（纯逻辑，渲染层与判定层共用）。
##
## 坐标系：X 向东，Z 向南（Godot 约定 -Z 为北）。路网全部是轴对齐的直路。

const ROAD_HALF := 7.0
const LANE_W := 3.5
const SIDEWALK_W := 2.6
const CURB_H := 0.16
const LANE_DIVIDER := 3.5          # 车道分界线偏移
const EDGE_LINE := 6.7             # 路边缘实线偏移

const ROADS := [
	{"id": "east", "a": Vector2(0.0, 80.0), "b": Vector2(0.0, -860.0)},
	{"id": "south", "a": Vector2(-260.0, -300.0), "b": Vector2(167.0, -300.0)},
	{"id": "far", "a": Vector2(160.0, -300.0), "b": Vector2(160.0, -40.0)},
]

const JUNCTIONS := [
	{"id": "A", "rect": Rect2(-7.0, -307.0, 14.0, 14.0), "ns": "east", "ew": "south"},
	{"id": "B", "rect": Rect2(153.0, -307.0, 14.0, 14.0), "ns": "far", "ew": "south"},
]

## 起点停车带：东大街东侧 (x∈[7,10], z∈[12,76])
const PARKING_BAY := Rect2(7.0, 12.0, 3.0, 64.0)
## 掉头开口（东大街）：z 范围，中心双黄线在此断开
const UTURN_OPENING := Vector2(-790.0, -744.0)
const START_POS := Vector2(8.4, 48.0)

## 限速 30 区域（东大街双向）
const SPEED_ZONES := [
	{"road": 0, "z0": -572.0, "z1": -598.0, "limit": 30.0, "name": "公共汽车站"},
	{"road": 0, "z0": -606.0, "z1": -634.0, "limit": 30.0, "name": "学校区域"},
	{"road": 0, "z0": -642.0, "z1": -664.0, "limit": 30.0, "name": "人行横道"},
	{"road": 0, "z0": -668.0, "z1": -700.0, "limit": 30.0, "name": "会车路段"},
]

const SPEED_LIMIT := 50.0
const CITY_HARD_LIMIT := 60.0

# ── 信号灯：周期 44s ──────────────────────────────────────────────
# [0,20) ns 绿 | [20,23) ns 黄 | [23,41) ew 绿 | [41,44) ew 黄
const LIGHT_CYCLE := 44.0
const LIGHT_NS_GREEN := 20.0
const LIGHT_NS_YELLOW := 23.0
const LIGHT_EW_GREEN := 41.0


static func road_length(idx: int) -> float:
	var r: Dictionary = ROADS[idx]
	return (r.b as Vector2).distance_to(r.a)


## 世界坐标 → 道路局部坐标 (s 沿道路方向, l 横向；l>0 为前进方向右侧)
static func to_local(idx: int, p: Vector2) -> Vector2:
	var r: Dictionary = ROADS[idx]
	var a: Vector2 = r.a
	var d: Vector2 = ((r.b as Vector2) - a).normalized()
	var v := p - a
	return Vector2(v.dot(d), v.dot(Vector2(-d.y, d.x)))


static func to_world(idx: int, s: float, l: float) -> Vector2:
	var r: Dictionary = ROADS[idx]
	var a: Vector2 = r.a
	var d: Vector2 = ((r.b as Vector2) - a).normalized()
	return a + d * s + Vector2(-d.y, d.x) * l


## 道路前进方向（单位向量）
static func road_dir(idx: int) -> Vector2:
	var r: Dictionary = ROADS[idx]
	return ((r.b as Vector2) - (r.a as Vector2)).normalized()


## 判断点位于哪条路上。
## 返回 {zone: "road"|"sidewalk"|"annex"|"off", idx, s, l}
static func locate(p: Vector2) -> Dictionary:
	var best := {}
	var best_abs := 1e9
	for i in ROADS.size():
		var sl := to_local(i, p)
		var road_len := road_length(i)
		if sl.x < -8.0 or sl.x > road_len + 1.5:
			continue
		var al := absf(sl.y)
		if al <= ROAD_HALF + SIDEWALK_W + 0.05 and al < best_abs:
			best_abs = al
			best = {"idx": i, "s": sl.x, "l": sl.y}
	if not best.is_empty():
		if best_abs <= ROAD_HALF + 0.05:
			best["zone"] = "road"
			return best
		if PARKING_BAY.has_point(p):
			best["zone"] = "annex"
			return best
		best["zone"] = "sidewalk"
		return best
	if PARKING_BAY.has_point(p):
		return {"zone": "annex", "idx": -1, "s": 0.0, "l": 0.0}
	return {"zone": "off", "idx": -1, "s": 0.0, "l": 0.0}


static func in_junction(p: Vector2) -> String:
	for j in JUNCTIONS:
		if (j.rect as Rect2).has_point(p):
			return j.id
	return ""


static func in_uturn_opening(p: Vector2) -> bool:
	if p.y <= UTURN_OPENING.x or p.y >= UTURN_OPENING.y:
		return false
	return absf(p.x) <= ROAD_HALF + 0.5


# ── 信号灯 ──────────────────────────────────────────────────────
static func light_state(axis: String, t: float) -> String:
	var tt := fposmod(t, LIGHT_CYCLE)
	if tt < LIGHT_NS_GREEN:
		return "green" if axis == "ns" else "red"
	if tt < LIGHT_NS_YELLOW:
		return "yellow" if axis == "ns" else "red"
	if tt < LIGHT_EW_GREEN:
		return "green" if axis == "ew" else "red"
	return "yellow" if axis == "ew" else "red"


## 当前灯色（本轴）还剩多少秒变化
static func light_remain(axis: String, t: float) -> float:
	var tt := fposmod(t, LIGHT_CYCLE)
	if axis == "ns":
		if tt < LIGHT_NS_GREEN:
			return LIGHT_NS_GREEN - tt
		if tt < LIGHT_NS_YELLOW:
			return LIGHT_NS_YELLOW - tt
		return LIGHT_CYCLE - tt
	else:
		if tt < LIGHT_NS_YELLOW:
			return LIGHT_NS_YELLOW - tt
		if tt < LIGHT_EW_GREEN:
			return LIGHT_EW_GREEN - tt
		return LIGHT_CYCLE - tt


## 距离本轴变绿还有多少秒（已绿返回 0）
static func light_time_to_green(axis: String, t: float) -> float:
	var tt := fposmod(t, LIGHT_CYCLE)
	if axis == "ns":
		if tt < LIGHT_NS_YELLOW:
			return 0.0
		return LIGHT_CYCLE - tt
	else:
		if tt < LIGHT_NS_YELLOW:
			return LIGHT_NS_YELLOW - tt
		return 0.0


## 各路口红灯检测的进口道（停止线位置以道路局部 s 表示；d = 行进方向与 s 增大的关系）
static func approaches() -> Array:
	return [
		{"id": "A_north", "road": 0, "s_stop": 371.0, "l0": 0.0, "l1": 7.4, "axis": "ns", "d": 1},     # 东大街北行，停止线 z=-291
		{"id": "A_south", "road": 0, "s_stop": 390.0, "l0": -7.4, "l1": 0.0, "axis": "ns", "d": -1},   # 东大街南行，停止线 z=-310
		{"id": "B_east", "road": 1, "s_stop": 410.0, "l0": 0.0, "l1": 7.4, "axis": "ew", "d": 1},      # 南街东行，停止线 x=150
	]


## 根据当前位置推断所处进口道（用于 HUD 显示信号灯）
static func approach_for(loc: Dictionary) -> Dictionary:
	if loc.get("zone", "off") != "road":
		return {}
	for a in approaches():
		if a.road == loc.idx and loc.l >= a.l0 and loc.l <= a.l1 and absf(loc.s - a.s_stop) < 90.0:
			return a
	return {}

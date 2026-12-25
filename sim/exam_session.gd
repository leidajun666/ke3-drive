class_name ExamSession
extends RefCounted
## 科目三考试状态机：上车准备 → 夜间灯光 → 16 项道路驾驶判定 → 成绩单。
## 纯逻辑：tick(dt, model) 推进，不依赖任何节点。

signal announced(text: String, kind: String)      # kind: voice / info / pass / fail
signal item_changed(id: String, state: int)
signal deducted(entry: Dictionary)
signal traffic_request(kind: String, params: Dictionary)
signal finished(result: Dictionary)
signal state_changed(state: int)
signal quiz_changed

enum State { IDLE, PREFLIGHT, QUIZ, DRIVING, FINISHED }
enum ItemState { PENDING, ACTIVE, DONE, FAILED }

const QUIZ_OPTIONS := ["近光灯", "远光灯", "交替使用远近光灯", "示廓灯 + 危险报警闪光灯", "雾灯 + 危险报警闪光灯"]
const QUIZ_BANK := [
	["夜间在没有路灯、照明不良的道路上行驶", 1],
	["夜间同方向近距离跟车行驶", 0],
	["夜间与机动车会车", 0],
	["夜间通过急弯、坡路、拱桥、人行横道", 2],
	["夜间通过没有交通信号灯控制的路口", 2],
	["夜间超越前方车辆", 2],
	["夜间在照明良好的道路上行驶", 0],
	["夜间直行通过有交通信号灯控制的路口", 0],
	["夜间在窄路、窄桥与非机动车会车", 0],
	["夜间进入无照明或照明不良的隧道", 1],
	["夜间在道路上发生故障，妨碍交通又难以移动", 3],
	["夜间在路边临时停车", 3],
	["雾天行驶", 4],
]
const QUIZ_COUNT := 5

const ITEM_DEFS := [
	{"id": "start", "name": "起步", "s0": "start", "s1": "started", "back": 0.0, "prompt": "请起步", "hint": "打左转向灯 · 挂 1 档 · 松驻车制动 · 平稳起步", "ann": "ready"},
	{"id": "straight", "name": "直线行驶", "s0": "st_a", "s1": "st_b", "back": 45.0, "prompt": "请保持直线行驶", "hint": "保持直线行驶，车速不低于 25 km/h", "ann": "voice"},
	{"id": "shift", "name": "加减档位操作", "s0": "gr_a", "s1": "gr_b", "back": 10.0, "prompt": "请完成加减档位操作", "hint": "逐级加至 4 档，再逐级减至 2 档", "ann": "voice"},
	{"id": "junc", "name": "路口直行", "s0": "jA_z0", "s1": "jA_done", "back": 28.0, "prompt": "前方路口直行", "hint": "减速慢行，注意信号灯", "ann": "voice"},
	{"id": "lane_change", "name": "变更车道", "s0": "lc_a", "s1": "lc_b", "back": 66.0, "prompt": "前方请变更车道", "hint": "打左灯 3 秒后，变更至左侧车道", "ann": "voice"},
	{"id": "overtake", "name": "超车", "s0": "oc_a", "s1": "oc_b", "back": 40.0, "prompt": "请超越前方车辆", "hint": "打左灯从左侧超越，再打右灯驶回原车道", "ann": "voice"},
	{"id": "bus", "name": "通过公共汽车站", "s0": "bus0", "s1": "bus1", "back": 26.0, "prompt": "前方通过公共汽车站", "hint": "减速慢行，车速不超过 30 km/h", "ann": "voice"},
	{"id": "school", "name": "通过学校区域", "s0": "sch0", "s1": "sch1", "back": 20.0, "prompt": "前方通过学校区域", "hint": "减速慢行，车速不超过 30 km/h", "ann": "voice"},
	{"id": "crosswalk", "name": "通过人行横道", "s0": "cw0", "s1": "cw1", "back": 22.0, "prompt": "前方通过人行横道", "hint": "减速慢行，车速不超过 30 km/h", "ann": "voice"},
	{"id": "meet", "name": "会车", "s0": "mt0", "s1": "mt1", "back": 36.0, "prompt": "前方会车", "hint": "减速靠右，与对向来车保持安全距离", "ann": "voice"},
	{"id": "uturn", "name": "掉头", "s0": "ut_a", "s1": "ut_b", "back": 44.0, "prompt": "前方请选择合适地点掉头", "hint": "打左灯，在开口处一次完成掉头", "ann": "voice"},
	{"id": "left_turn", "name": "路口左转", "s0": "lt_a", "s1": "lt_b", "back": 42.0, "prompt": "前方路口左转", "hint": "打左灯、减速，注意信号灯，驶入右侧车道", "ann": "voice"},
	{"id": "right_turn", "name": "路口右转", "s0": "rt_a", "s1": "rt_b", "back": 40.0, "prompt": "前方路口右转", "hint": "打右灯、减速，注意信号灯", "ann": "voice"},
	{"id": "park", "name": "靠边停车", "s0": "pk_a", "s1": "park", "back": 22.0, "prompt": "请靠边停车", "hint": "打右灯，靠右停稳，车身距路缘 ≤ 30cm，拉紧手刹", "ann": "voice"},
]

var route: RoutePlan
var model: VehicleModel
var state: int = State.IDLE
var items: Array = []
var score: int = 100
var minors_total: int = 0
var deductions: Array = []
var fail_reason: String = ""
var quiz: Array = []
var quiz_idx: int = 0
var quiz_wrong: int = 0
var result: Dictionary = {}
var traffic: Array = []
var clock: float = 0.0
var drive_clock: float = 0.0
var car_s: float = 0.0
var off_route: float = 0.0
var max_s: float = 0.0
var quiz_rng := RandomNumberGenerator.new()

var _hint: int = -1
var _lat: float = 0.0
var _announce_idx: int = 0
var _loc: Dictionary = {}
var _prev_loc: Dictionary = {}
var _last_pos: Vector2 = Vector2.ZERO
var _hb_time: float = 0.0
var _edge_time: float = 0.0
var _off_time: float = 0.0
var _offroad_time: float = 0.0
var _off_corner_time: float = 0.0
var _back_time: float = 0.0
var _max_kmh: float = 0.0
var _last_deduct: Dictionary = {}
var _collided: bool = false
var _t_drive_start: float = 0.0


func setup(route_: RoutePlan) -> void:
	route = route_
	_build_items()


func attach(m: VehicleModel) -> void:
	model = m
	m.stalled.connect(_on_stalled)


func _build_items() -> void:
	items = []
	for d in ITEM_DEFS:
		var s0: float = route.mark(d.s0)
		var s1: float = route.mark(d.s1)
		if d.id == "park":
			s1 += 14.0
		var ann_s: float = s0 - float(d.back)
		if d.id == "start":
			ann_s = s0
		items.append({
			"id": d.id, "name": d.name, "prompt": d.prompt, "hint": d.hint,
			"s0": s0, "s1": s1, "ann_s": ann_s, "ann_kind": d.ann,
			"state": ItemState.PENDING, "t_start": 0.0, "d": {},
		})


# ══════════════════════════════════════════════════════════════════
#  流程：上车准备 → 灯光 → 驾驶
# ══════════════════════════════════════════════════════════════════
func begin_preflight() -> void:
	state = State.PREFLIGHT
	emit_signal("state_changed", state)


func complete_preflight() -> void:
	state = State.QUIZ
	quiz_idx = 0
	quiz_wrong = 0
	_make_quiz()
	emit_signal("state_changed", state)
	emit_signal("quiz_changed")


func _make_quiz() -> void:
	var pool: Array = []
	for i in QUIZ_BANK.size():
		pool.append(i)
	# Fisher–Yates
	for i in range(pool.size() - 1, 0, -1):
		var j := quiz_rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	quiz = []
	for i in mini(QUIZ_COUNT, pool.size()):
		var qb: Array = QUIZ_BANK[pool[i]]
		quiz.append({"q": qb[0], "a": int(qb[1])})


func quiz_current() -> Dictionary:
	if quiz_idx < 0 or quiz_idx >= quiz.size():
		return {}
	return {"q": quiz[quiz_idx].q, "index": quiz_idx, "total": quiz.size(), "options": QUIZ_OPTIONS}


## 提交一道灯光题答案；返回是否正确
func answer_quiz(opt: int) -> bool:
	if state != State.QUIZ or quiz_idx >= quiz.size():
		return false
	var correct: bool = opt == int(quiz[quiz_idx].a)
	if not correct:
		quiz_wrong += 1
		deduct("quiz_wrong")
	quiz_idx += 1
	emit_signal("quiz_changed")
	if quiz_idx >= quiz.size():
		if score < 90:
			_finish(false, "模拟夜间灯光考试成绩不合格")
		else:
			start_driving()
	return correct


func start_driving() -> void:
	state = State.DRIVING
	drive_clock = 0.0
	_t_drive_start = clock
	_announce_idx = 0
	_loc = {}
	car_s = 0.0
	max_s = 0.0
	_hint = -1
	emit_signal("state_changed", state)


# ══════════════════════════════════════════════════════════════════
#  每帧推进
# ══════════════════════════════════════════════════════════════════
func tick(dt: float, m: VehicleModel) -> void:
	clock += dt
	if state != State.DRIVING:
		return
	drive_clock += dt
	# 交通车
	for t in traffic:
		t.tick(dt)
	for t in traffic:
		if t.active:
			if t.kind == "van" and (car_s > route.mark("oc_b") + 25.0 or t.pos.y < -770.0):
				t.active = false
			elif t.kind != "van" and t.pos.y > -560.0:
				t.active = false

	var prev_loc := _loc
	_prev_loc = prev_loc
	_last_pos = m.pos
	_loc = CourseData.locate(m.pos)
	var nr := route.nearest(m.pos, _hint, 120)
	_hint = nr.i
	car_s = nr.s
	off_route = nr.dist
	if car_s > max_s:
		max_s = car_s
	_max_kmh = maxf(_max_kmh, absf(m.speed) * 3.6)

	_tick_globals(dt, m, prev_loc)
	if state != State.DRIVING:
		return

	# 播报下一个项目
	if _announce_idx < items.size():
		var it: Dictionary = items[_announce_idx]
		if car_s >= it.ann_s and not _any_active():
			_activate_item(_announce_idx, m)
	if state != State.DRIVING:
		return

	var i := 0
	while i < items.size():
		if items[i].state == ItemState.ACTIVE:
			_tick_item(i, dt, m)
			if state != State.DRIVING:
				return
		i += 1


func _any_active() -> bool:
	for it in items:
		if it.state == ItemState.ACTIVE:
			return true
	return false


func _activate_item(idx: int, m: VehicleModel) -> void:
	var it: Dictionary = items[idx]
	it.state = ItemState.ACTIVE
	it.t_start = clock
	it.d = {"entered": false}
	_announce_idx = idx + 1
	emit_signal("item_changed", it.id, ItemState.ACTIVE)
	if it.ann_kind == "ready":
		emit_signal("announced", it.prompt, "info")
	else:
		emit_signal("announced", it.prompt, "voice")
	match it.id:
		"start":
			it.d = {"sig_checked": false, "entered": true}
		"overtake":
			emit_signal("traffic_request", "van", {"pos": Vector2(5.25, -490.0), "yaw": 0.0, "speed": 2.78})
		"meet":
			emit_signal("traffic_request", "oncoming", {"pos": Vector2(-1.75, -734.0), "yaw": PI, "speed": 6.94})
		"park":
			it.d = {"stop_t": 0.0, "stopped": false, "eval_clock": 0.0, "sig_checked": false, "entered": true}


## 进入项目判定窗口（car_s 到达 s0）时初始化判定数据
func _on_window_enter(id: String, it: Dictionary, m: VehicleModel) -> void:
	var d: Dictionary = it.d
	d["entered"] = true
	match id:
		"straight":
			d["x0"] = m.pos.x
			d["yaw0"] = m.yaw
			d["weave_t"] = 0.0
			d["head_t"] = 0.0
			d["max_kmh"] = 0.0
		"shift":
			d["last_gear"] = m.gear
			d["max_gear"] = m.gear if m.gear > 0 else 0
			d["reached4"] = m.gear >= 4
			d["skip_done"] = false
		"lane_change":
			d["lane0"] = _lane_idx(m.pos.x)
			d["changed"] = _lane_idx(m.pos.x) == 0
		"overtake":
			d["passed"] = false
			d["wrong_side"] = false
		"uturn":
			d["yaw0"] = m.yaw
			d["sig_checked"] = false
			d["turned"] = false
		"left_turn", "right_turn":
			d["yaw0"] = m.yaw
			d["sig_checked"] = false


func _tick_item(i: int, dt: float, m: VehicleModel) -> void:
	var it: Dictionary = items[i]
	var id: String = it.id
	var d: Dictionary = it.d
	if id != "park" and clock - float(it.t_start) > 150.0:
		_fail_item(i, "not_follow")
		return
	if not bool(d.get("entered", true)) and car_s >= float(it.s0) - 0.3:
		_on_window_enter(id, it, m)
	var entered: bool = bool(d.get("entered", false))

	match id:
		"start":
			if not d.sig_checked and m.speed > 0.6:
				d.sig_checked = true
				if not m.sig_left:
					_try_deduct("start_nosignal", 1.0)
			if car_s > float(it.s1):
				_pass_item(i)
		"straight":
			if not entered:
				return
			var dx: float = absf(m.pos.x - float(d.x0))
			var dyaw: float = absf(angle_difference(m.yaw, float(d.yaw0)))
			d.max_kmh = maxf(float(d.max_kmh), absf(m.speed) * 3.6)
			if dx > 0.9:
				d.weave_t = float(d.weave_t) + dt
				if float(d.weave_t) > 0.25:
					_fail_item(i, "straight_weave")
					return
			else:
				d.weave_t = 0.0
			if dyaw > 0.105:
				d.head_t = float(d.head_t) + dt
				if float(d.head_t) > 1.0:
					_fail_item(i, "straight_weave")
					return
			else:
				d.head_t = 0.0
			if car_s > float(it.s1):
				if float(d.max_kmh) < 25.0:
					_try_deduct("straight_slow", 1.0)
				_pass_item(i)
		"shift":
			if not entered:
				return
			var g: int = m.gear
			var last: int = int(d.last_gear)
			if g != last:
				if last >= 1 and g >= 1 and absi(g - last) > 1 and not d.skip_done:
					d.skip_done = true
					_try_deduct("gear_skip", 1.0)
				d.last_gear = g
				if g > int(d.max_gear):
					d.max_gear = g
				if int(d.max_gear) >= 4:
					d.reached4 = true
			if car_s > float(it.s1):
				if not d.reached4 or m.gear > 2:
					_try_deduct("shift_incomplete", 1.0)
				_pass_item(i)
		"junc":
			if car_s > float(it.s1):
				_pass_item(i)
		"lane_change":
			if not entered:
				return
			if not d.changed and _lane_idx(m.pos.x) == 0:
				d.changed = true
			if car_s > float(it.s1):
				if not d.changed:
					_fail_item(i, "lane_change_fail")
					return
				_pass_item(i)
		"overtake":
			if not entered:
				return
			var van: TrafficActor = _find_traffic("van")
			if van != null and van.active and not d.passed:
				if m.pos.y < van.pos.y - 5.0:
					d.passed = true
					if absf(m.pos.x - van.pos.x) < 2.2:
						d.wrong_side = true
						_fail_item(i, "overtake_wrong_side")
						return
			if car_s > float(it.s1):
				if not d.passed:
					_fail_item(i, "overtake_fail")
					return
				if _lane_idx(m.pos.x) != 1:
					_try_deduct("overtake_noreturn", 1.0)
				_pass_item(i)
		"bus", "school", "crosswalk", "meet":
			if car_s > float(it.s1):
				_pass_item(i)
		"uturn":
			if not entered:
				return
			var dyaw: float = m.yaw - float(d.yaw0)
			if not d.sig_checked and dyaw > 0.30:
				d.sig_checked = true
				_check_turn_signal(m, 1)
			if dyaw > 2.6:
				d.turned = true
			if car_s > float(it.s1):
				if not d.turned or m.pos.x > -0.05:
					_fail_item(i, "uturn_fail")
					return
				_pass_item(i)
		"left_turn":
			if not entered:
				return
			var dyaw_l: float = m.yaw - float(d.yaw0)
			if not d.sig_checked and dyaw_l > 0.30:
				d.sig_checked = true
				_check_turn_signal(m, 1)
			if absf(m.speed) * 3.6 > 32.0:
				deduct("zone_speed", {"zone": "路口"})
				return
			if car_s > float(it.s1):
				var loc := CourseData.locate(m.pos)
				if not (loc.zone == "road" and loc.idx == 1 and loc.l >= 3.6 and loc.l <= 7.0 and m.forward().x > 0.5):
					_fail_item(i, "turn_lane_wrong")
					return
				_pass_item(i)
		"right_turn":
			if not entered:
				return
			var dyaw_r: float = m.yaw - float(d.yaw0)
			if not d.sig_checked and dyaw_r < -0.30:
				d.sig_checked = true
				_check_turn_signal(m, 2)
			if absf(m.speed) * 3.6 > 32.0:
				deduct("zone_speed", {"zone": "路口"})
				return
			if car_s > float(it.s1):
				var loc2 := CourseData.locate(m.pos)
				if not (loc2.zone == "road" and loc2.idx == 2 and loc2.l >= 3.6 and loc2.l <= 7.2 and m.forward().y > 0.5):
					_fail_item(i, "turn_lane_wrong")
					return
				_pass_item(i)
		"park":
			_tick_park(i, dt, m)


func _tick_park(i: int, dt: float, m: VehicleModel) -> void:
	var it: Dictionary = items[i]
	var d: Dictionary = it.d
	if clock - float(it.t_start) > 50.0:
		_fail_item(i, "park_fail")
		return
	if not d.stopped:
		if absf(m.speed) < 0.12:
			d.stop_t = float(d.stop_t) + dt
			if float(d.stop_t) >= 0.8:
				if not d.sig_checked:
					d.sig_checked = true
					_check_turn_signal(m, 2)
				var clearance: float = (m.pos.x - VehicleModel.HALF_W) - 153.0
				if clearance < -0.05:
					_fail_item(i, "park_fail")
					return
				elif clearance <= 0.30:
					pass
				elif clearance <= 0.50:
					_try_deduct("park_far", 1.0)
				else:
					_fail_item(i, "park_too_far")
					return
				d.stopped = true
				d.eval_clock = clock
				if state != State.DRIVING:
					return
		else:
			d.stop_t = 0.0
		if not d.stopped and car_s > float(it.s1):
			_fail_item(i, "park_fail")
			return
	else:
		var el: float = clock - float(d.eval_clock)
		if m.handbrake:
			_pass_item(i)
		elif el > 3.0:
			_try_deduct("park_nobrake", 1.0)
			if state == State.DRIVING:
				_pass_item(i)


func _check_turn_signal(m: VehicleModel, which: int) -> void:
	var on: bool = m.sig_left if which == 1 else m.sig_right
	if not on:
		_try_deduct("signal_missing", 1.0)
	elif m.signal_time(which) < 3.0:
		_try_deduct("signal_short", 1.0)


func _pass_item(i: int) -> void:
	var it: Dictionary = items[i]
	it.state = ItemState.DONE
	emit_signal("item_changed", it.id, ItemState.DONE)
	emit_signal("announced", "已通过 · " + str(it.name), "pass")
	if _all_done():
		_finish(true, "")


func _fail_item(i: int, code: String) -> void:
	var it: Dictionary = items[i]
	it.state = ItemState.FAILED
	emit_signal("item_changed", it.id, ItemState.FAILED)
	deduct(code)


func _all_done() -> bool:
	for it in items:
		if it.state != ItemState.DONE:
			return false
	return true


# ══════════════════════════════════════════════════════════════════
#  全程通用规则
# ══════════════════════════════════════════════════════════════════
func _tick_globals(dt: float, m: VehicleModel, prev_loc: Dictionary) -> void:
	var loc := _loc
	var kmh := absf(m.speed) * 3.6

	# 档位与速度不匹配
	if m.engine_on and m.gear >= 2 and m.shift_timer <= 0.0 and absf(m.speed) > 1.2:
		var rg: float = absf(m.speed) * float(VehicleModel.GEAR_RATIO[m.gear]) * VehicleModel.RPM_PER_MS
		if rg < 1100.0:
			_try_deduct("gear_high_low", 4.0)
		elif rg > 4200.0:
			_try_deduct("gear_low_high", 4.0)

	# 手刹拖行
	if m.handbrake and absf(m.speed) > 2.5:
		_hb_time += dt
		if _hb_time > 1.2 and car_s > route.mark("started") + 3.0:
			_try_deduct("handbrake_drag", 999.0)
	else:
		_hb_time = 0.0

	# 超速
	if kmh > CourseData.CITY_HARD_LIMIT:
		_try_deduct("overspeed_major", 1.0)
		return
	elif kmh > CourseData.SPEED_LIMIT + 3.0:
		_try_deduct("overspeed_minor", 6.0)

	# 限速区
	if loc.zone == "road":
		for z in CourseData.SPEED_ZONES:
			if loc.idx == int(z.road) and absf(loc.l) <= 7.3 and m.pos.y <= float(z.z0) and m.pos.y >= float(z.z1):
				if kmh > float(z.limit) + 2.0:
					deduct("zone_speed", {"zone": z.name})
					return

	# 道路边界
	if loc.zone == "sidewalk" or loc.zone == "off":
		_offroad_time += dt
		if _offroad_time > 0.25:
			deduct("off_road")
			return
	else:
		_offroad_time = 0.0

	if loc.zone == "road":
		var jid := CourseData.in_junction(m.pos)
		var corners: Array = m.corners()
		var started_s: float = route.mark("started")
		var park_zone := _park_active()
		# 角点逐一判定：压路边缘线 / 角点越过路缘
		var any_edge := false
		var any_off := false
		for c in corners:
			if CourseData.in_junction(c) != "":
				continue
			var cl: Dictionary = CourseData.locate(c)
			if cl.zone == "road":
				if absf(cl.l) > 6.93:
					any_edge = true
			elif cl.zone == "annex":
				pass
			else:
				any_off = true
		if any_off and not park_zone:
			_off_corner_time += dt
			if _off_corner_time > 0.2:
				deduct("off_road")
				return
		else:
			_off_corner_time = 0.0
		# 中心实线（以车辆中心所在道路的局部 l 判定）
		if jid == "" and not CourseData.in_uturn_opening(m.pos) and car_s > started_s + 6.0:
			var mn := 999.0
			var mx := -999.0
			for c in corners:
				var lc: float = CourseData.to_local(loc.idx, c).y
				mn = minf(mn, lc)
				mx = maxf(mx, lc)
			if mn < -0.15 and mx > 0.15:
				_lat += dt
				if _lat > 0.2:
					deduct("center_line")
					return
			else:
				_lat = 0.0
		# 路边缘线
		if jid == "" and car_s > started_s + 6.0 and not park_zone and any_edge and not any_off:
			_edge_time += dt
			if _edge_time > 0.25:
				_try_deduct("edge_line", 2.5)
		else:
			_edge_time = 0.0
		_check_lane_cross(m, loc)
		_check_red_light(loc, prev_loc)
		if state != State.DRIVING:
			return
		_check_collision(m)
		if state != State.DRIVING:
			return

	# 转向灯长时间不关闭
	if m.sig_left and m.signal_dist(1) > 260.0:
		m.set_signal(1, false)
		_try_deduct("signal_left_on", 999.0)
	if m.sig_right and m.signal_dist(2) > 260.0:
		m.set_signal(2, false)
		_try_deduct("signal_left_on", 999.0)

	# 路线跟随
	if off_route > 8.0:
		_off_time += dt
		if _off_time > 2.2:
			deduct("not_follow")
			return
	else:
		_off_time = 0.0
	if car_s < max_s - 16.0:
		_back_time += dt
		if _back_time > 2.5:
			deduct("not_follow")
			return
	else:
		_back_time = 0.0


func _park_active() -> bool:
	for it in items:
		if it.id == "park" and it.state == ItemState.ACTIVE:
			return true
	return false


## 0 = 左侧车道（靠中心线），1 = 右侧车道（靠路缘）
func _lane_idx(x: float) -> int:
	return 0 if absf(x) < 3.5 else 1


func _check_lane_cross(m: VehicleModel, loc: Dictionary) -> void:
	if car_s < route.mark("started") + 5.0:
		return
	if loc.idx == 0 and m.pos.y < CourseData.UTURN_OPENING.y:
		return
	# 路口内部不判车道穿越（此时定位会在两条路之间切换）
	if CourseData.in_junction(m.pos) != "" or CourseData.in_junction(_last_pos) != "":
		return
	# 掉头过程中允许向右借道、向左越过中心线
	for it in items:
		if it.id == "uturn" and it.state == ItemState.ACTIVE:
			return
	if _prev_loc.get("zone", "") != "road" or int(_prev_loc.get("idx", -1)) != int(loc.idx):
		return
	var l_now: float = loc.l
	var l_prev: float = _prev_loc.l
	var pl := 0 if absf(l_prev) < 3.5 else 1
	var cl := 0 if absf(l_now) < 3.5 else 1
	if pl == cl:
		return
	var which := 1 if cl == 0 else 2
	var on: bool = m.sig_left if which == 1 else m.sig_right
	if not on:
		_try_deduct("signal_missing", 1.0)
	elif m.signal_time(which) < 3.0:
		_try_deduct("signal_short", 1.0)


func _check_red_light(loc: Dictionary, prev_loc: Dictionary) -> void:
	if prev_loc.get("zone", "") != "road":
		return
	for a in CourseData.approaches():
		if loc.idx != int(a.road) or int(prev_loc.get("idx", -1)) != int(a.road):
			continue
		var l1: float = loc.l
		var l0: float = prev_loc.l
		if l1 < float(a.l0) or l1 > float(a.l1) or l0 < float(a.l0) or l0 > float(a.l1):
			continue
		var crossed := false
		if int(a.d) > 0:
			crossed = float(prev_loc.s) < float(a.s_stop) and float(loc.s) >= float(a.s_stop)
		else:
			crossed = float(prev_loc.s) > float(a.s_stop) and float(loc.s) <= float(a.s_stop)
		if crossed:
			if CourseData.light_state(a.axis, drive_clock) == "red":
				deduct("red_light")
				return


func _check_collision(m: VehicleModel) -> void:
	if _collided:
		return
	for t in traffic:
		if not t.active:
			continue
		if _obb_overlap(m.pos, m.yaw, VehicleModel.HALF_L, VehicleModel.HALF_W, t.pos, t.yaw, t.half_l, t.half_w):
			_collided = true
			deduct("collision")
			return


static func _obb_overlap(pa: Vector2, ya: float, al: float, aw: float, pb: Vector2, yb: float, bl: float, bw: float) -> bool:
	var fa := Vector2(-sin(ya), -cos(ya))
	var ra := Vector2(cos(ya), -sin(ya))
	var fb := Vector2(-sin(yb), -cos(yb))
	var rb := Vector2(cos(yb), -sin(yb))
	var d := pb - pa
	for axis in [fa, ra, fb, rb]:
		var r1: float = al * absf(fa.dot(axis)) + aw * absf(ra.dot(axis))
		var r2: float = bl * absf(fb.dot(axis)) + bw * absf(rb.dot(axis))
		if absf(d.dot(axis)) > r1 + r2:
			return false
	return true


func _find_traffic(kind: String) -> TrafficActor:
	for t in traffic:
		if t.kind == kind:
			return t
	return null


func _try_deduct(code: String, cooldown: float) -> void:
	var last: float = float(_last_deduct.get(code, -9999.0))
	if clock - last < cooldown:
		return
	deduct(code)


# ══════════════════════════════════════════════════════════════════
#  扣分与结算
# ══════════════════════════════════════════════════════════════════
func deduct(code: String, params: Dictionary = {}) -> void:
	if state == State.FINISHED or state == State.IDLE:
		return
	if not ExamRules.RULES.has(code):
		return
	var pts: int = ExamRules.points_of(code)
	var text: String = ExamRules.text_of(code, params)
	score = maxi(0, score - pts)
	minors_total += pts
	_last_deduct[code] = clock
	var entry := {
		"code": code, "text": text, "points": pts, "time": drive_clock,
		"clock": clock, "s": car_s, "fail": ExamRules.is_fail(code),
	}
	deductions.append(entry)
	emit_signal("deducted", entry)
	if state == State.QUIZ:
		return
	if ExamRules.is_fail(code) or score < 90:
		fail_reason = text
		_finish(false, text)


func _on_stalled() -> void:
	if state == State.DRIVING:
		_try_deduct("stall", 0.5)


func _finish(passed: bool, reason: String) -> void:
	if state == State.FINISHED:
		return
	state = State.FINISHED
	var passed_items := 0
	for it in items:
		if it.state == ItemState.DONE:
			passed_items += 1
	if reason == "":
		if not passed:
			reason = fail_reason
	result = {
		"passed": passed, "score": score, "minors": minors_total,
		"deductions": deductions.duplicate(), "items": items.duplicate(true),
		"time": drive_clock, "distance": car_s, "reason": reason,
		"passed_items": passed_items, "total_items": items.size(),
		"max_speed": _max_kmh,
	}
	emit_signal("finished", result)
	emit_signal("state_changed", state)

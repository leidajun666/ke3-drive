class_name Autopilot
extends RefCounted
## 「教练演示」自动驾驶：纯追踪转向 + 路线速度曲线 + 红绿灯停车 + 自动换挡/打灯。
## 同时用于无头回归测试（完整跑完科目三考试）。

const LD_MIN := 2.2
const LD_K := 0.42
const LD_MAX := 14.0
const STOP_GAP := 1.6

var route: RoutePlan
var s: float = 0.0
var done: bool = false
var t: float = 0.0
var brake_note: String = ""
var _hint: int = -1
var _started: bool = false


func setup(route_: RoutePlan) -> void:
	route = route_
	s = 0.0
	done = false
	t = 0.0
	_hint = -1
	_started = false


func drive(dt: float, m: VehicleModel, drive_clock: float) -> void:
	t += dt
	var nr := route.nearest(m.pos, _hint, 140)
	_hint = nr.i
	s = nr.s
	var v := maxf(m.speed, 0.0)

	# ── 1) 目标速度 ──
	var vt: float = route.vmax_at(s + 0.35)
	# 红绿灯
	for lt in route.lights:
		var ls: float = lt.s
		if ls < s - 0.6:
			continue
		var dist: float = ls - s
		if dist > 90.0:
			break
		var st := CourseData.light_state(lt.axis, drive_clock)
		if st == "green":
			break
		if st == "yellow" and dist < 5.5:
			break
		var stop_d: float = maxf(dist - STOP_GAP, 0.0)
		var v_stop: float = sqrt(2.0 * 1.5 * stop_d)
		if v_stop < vt:
			vt = v_stop
		brake_note = "light"
		break

	# ── 2) 纵向控制 ──
	var err: float = vt - v
	var thr := 0.0
	var brk := 0.0
	if vt < 0.12 and v < 0.5:
		thr = 0.0
		brk = 0.7
	elif err > 0.3:
		thr = clampf(err * 0.5 + 0.18, 0.0, 1.0)
	elif err < -0.35:
		brk = clampf(-err * 0.34, 0.0, 1.0)
	else:
		thr = clampf(0.2 + err * 0.35, 0.0, 0.5)

	# ── 3) 纯追踪转向 ──
	var ld: float = clampf(LD_MIN + LD_K * v, LD_MIN, LD_MAX)
	var target: Vector2 = route.point_at(s + ld)
	var to: Vector2 = target - m.pos
	var yaw_t: float = atan2(-to.x, -to.y)
	var alpha: float = angle_difference(m.yaw, yaw_t)
	var delta: float = atan(2.0 * VehicleModel.WHEELBASE * sin(alpha) / ld)
	var max_st: float = VehicleModel.MAX_STEER / (1.0 + v * 0.075)
	m.steer_in = clampf(delta / max_st, -1.0, 1.0)
	m.throttle = thr
	m.brake = brk

	# ── 4) 换挡 ──
	if m.engine_on:
		if m.gear <= 0:
			if m.shift_timer <= 0.0:
				m.request_gear(1)
		elif m.shift_timer <= 0.0:
			var rg: float = v * float(VehicleModel.GEAR_RATIO[m.gear]) * VehicleModel.RPM_PER_MS
			if thr > 0.22 and rg > 2500.0 and m.gear < 5:
				m.request_gear(m.gear + 1)
			elif rg < 1500.0 and v > 0.3 and m.gear > 1:
				m.request_gear(m.gear - 1)

	# ── 5) 转向灯 ──
	var want_sig: int = route.sig[route.idx_at(s + 0.2)]
	if want_sig == 0:
		if m.sig_left:
			m.set_signal(1, false)
		if m.sig_right:
			m.set_signal(2, false)
	elif want_sig == 1:
		if m.sig_right:
			m.set_signal(2, false)
		if not m.sig_left:
			m.set_signal(1, true)
	else:
		if m.sig_left:
			m.set_signal(1, false)
		if not m.sig_right:
			m.set_signal(2, true)

	# ── 6) 起步松手刹 / 终点拉手刹 ──
	if not _started and t > 0.5 and m.handbrake:
		m.handbrake = false
		_started = true
	if route.total_s - s < 6.0 and v < 0.25:
		m.throttle = 0.0
		m.brake = 0.5
		m.handbrake = true
		if v < 0.05:
			done = true

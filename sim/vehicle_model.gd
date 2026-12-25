class_name VehicleModel
extends RefCounted
## 街机化手动挡车辆模型（纯逻辑，不依赖节点/物理引擎）。
## 单车模型 + 转速/档位/熄火/转向灯/手刹/灯光，足够支撑科目三判定。

signal stalled
signal shifted(from_gear: int, to_gear: int)
signal gear_refused(reason: String)
signal engine_started
signal signal_changed(which: int, on: bool)

const WHEELBASE := 2.70
const HALF_W := 0.92
const HALF_L := 2.30
const WHEEL_R := 0.32
const TRACK := 1.58
const AXLE_F := 1.36           # 前轴到车身中心（-Z 方向）
const FINAL_DRIVE := 3.9

const IDLE_RPM := 800.0
const REDLINE_RPM := 5500.0
const STALL_RPM := 620.0
const RPM_PER_MS := 116.4      # rpm = |v| · ratio · 116.4

const GEAR_RATIO := {-1: 3.90, 1: 5.67, 2: 3.40, 3: 2.27, 4: 1.62, 5: 1.21}
const GEAR_ACCEL := {1: 3.7, 2: 2.8, 3: 2.2, 4: 1.7, 5: 1.35}
const BRAKE_DECEL := 7.4
const HANDBRAKE_DECEL := 5.2
const MAX_STEER := 0.80
const A_LAT_MAX := 6.4
# 漂移：正常行驶横向抓地很高（几乎不侧滑）；拉手刹甩尾时后轮失去侧向抓地
const GRIP_LAT := 26.0           # 正常横向减速度 m/s²（快速收住侧滑）
const GRIP_LAT_DRIFT := 1.6      # 手刹漂移时后轮残余侧向抓地
const HANDBRAKE_DRIFT_DECEL := 1.0   # 漂移中后轮抱死滑动的纵向减速度（比正常刹车小得多）
const A_LAT_MAX_DRIFT := 15.0    # 漂移时允许的横摆角速度上限（受侧向加速度约束更宽松）
const DRIFT_YAW_GAIN := 1.45     # 手刹时转向横摆增益
const DRIFT_MIN_SPEED := 3.0     # 低于此速度拉手刹只是停车，不甩尾

# ── 状态 ──
var pos := Vector2.ZERO
var yaw := 0.0
var speed := 0.0               # 纵向速度 m/s（沿车头方向，前进为正）
var lat_v := 0.0               # 横向速度 m/s（沿车身右侧为正），漂移时非零
var drifting := false          # 当前是否处于漂移（大侧滑角）
var drift_slip := 0.0          # 侧滑角 rad（atan2(lat_v, |speed|)）
var steer := 0.0               # 当前前轮转角 rad（左正）
var steer_in := -1.0           # 输入：转向 -1..1（左正）
var throttle := 0.0
var brake := 0.0
var handbrake := false
var gear := 0                  # 0=N, -1=R, 1..5
var engine_on := true
var rpm := IDLE_RPM
var yaw_rate := 0.0
var lat_acc := 0.0
var acc := 0.0
var clock := 0.0
var odo := 0.0

var sig_left := false
var sig_right := false
var sig_left_t := -1000.0
var sig_right_t := -1000.0
var sig_left_s := -1000.0
var sig_right_s := -1000.0
var hazard := false
var headlight := 0             # 0 关 1 示廓 2 近光 3 远光
var fog_lamp := false

var shift_timer := 0.0
var crank_timer := 0.0
var stall_timer := 0.0

var _sig_left_yaw0 := 0.0
var _sig_right_yaw0 := 0.0
var _sig_short_yaw0 := 0.0


func reset(p: Vector2, yaw_: float, g: int = 0, handbrake_on: bool = false, engine: bool = true) -> void:
	pos = p
	yaw = yaw_
	speed = 0.0
	lat_v = 0.0
	drifting = false
	drift_slip = 0.0
	steer = 0.0
	steer_in = -1.0
	throttle = 0.0
	brake = 0.0
	yaw_rate = 0.0
	lat_acc = 0.0
	acc = 0.0
	gear = g
	handbrake = handbrake_on
	engine_on = engine
	rpm = IDLE_RPM if engine else 0.0
	sig_left = false
	sig_right = false
	sig_left_t = -1000.0
	sig_right_t = -1000.0
	hazard = false
	shift_timer = 0.0
	crank_timer = 0.0
	stall_timer = 0.0


func forward() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func right() -> Vector2:
	return Vector2(cos(yaw), -sin(yaw))


func speed_kmh() -> float:
	return sqrt(speed * speed + lat_v * lat_v) * 3.6


func total_speed() -> float:
	return sqrt(speed * speed + lat_v * lat_v)


## 侧滑角（度），漂移时绝对值变大
func slip_deg() -> float:
	return rad_to_deg(atan2(lat_v, maxf(absf(speed), 0.6)))


func signed_kmh() -> float:
	return speed * 3.6


## 车身四角（世界坐标），顺序：左前、右前、右后、左后
func corners() -> Array:
	var f := forward() * HALF_L
	var r := right() * HALF_W
	return [pos + f - r, pos + f + r, pos - f + r, pos - f - r]


func gear_name() -> String:
	if gear == 0:
		return "N"
	if gear == -1:
		return "R"
	return str(gear)


# ── 控制接口 ──
func request_gear(g: int) -> bool:
	if not engine_on:
		emit_signal("gear_refused", "发动机未启动")
		return false
	if g == gear:
		return false
	if g == -1 and absf(speed) > 1.2:
		emit_signal("gear_refused", "车速过高，无法挂入倒档")
		return false
	if g >= 1 and speed < -0.8:
		emit_signal("gear_refused", "倒车中，请先停车")
		return false
	var from_g := gear
	gear = g
	shift_timer = 0.22
	emit_signal("shifted", from_g, g)
	return true


func restart_engine() -> void:
	if engine_on or crank_timer > 0.0:
		return
	crank_timer = 0.9


func set_signal(which: int, on: bool) -> void:
	var cur := sig_left if which == 1 else sig_right
	if cur == on:
		return
	if which == 1:
		sig_left = on
		sig_left_t = clock
		sig_left_s = odo
		_sig_left_yaw0 = yaw
	else:
		sig_right = on
		sig_right_t = clock
		sig_right_s = odo
		_sig_right_yaw0 = yaw
	emit_signal("signal_changed", which, on)


func signal_time(which: int) -> float:
	if which == 1:
		return clock - sig_left_t if sig_left else -1.0
	return clock - sig_right_t if sig_right else -1.0


func signal_dist(which: int) -> float:
	if which == 1:
		return odo - sig_left_s if sig_left else 0.0
	return odo - sig_right_s if sig_right else 0.0


func cycle_headlight() -> void:
	headlight = (headlight + 1) % 4


func rpm_in_gear(g: int, v: float) -> float:
	if g == 0:
		return IDLE_RPM
	return absf(v) * GEAR_RATIO[g] * RPM_PER_MS


func step(dt: float) -> void:
	clock += dt
	# 点火
	if crank_timer > 0.0:
		crank_timer -= dt
		if crank_timer <= 0.0:
			engine_on = true
			rpm = IDLE_RPM
			emit_signal("engine_started")
	if shift_timer > 0.0:
		shift_timer = maxf(0.0, shift_timer - dt)

	var spd := absf(speed)

	# ── 转向 ──
	var max_steer := MAX_STEER / (1.0 + spd * 0.075)
	var target := steer_in * max_steer
	var rate := 3.4 if absf(steer_in) > 0.05 else 4.2
	steer = move_toward(steer, target, rate * dt)

	# ── 漂移状态：拉手刹 + 有车速（按合速度算）+ 打方向（或已经在侧滑）──
	var f0 := forward()
	var r0 := right()
	var vtot0 := sqrt(speed * speed + lat_v * lat_v)
	var hb_drift := handbrake and vtot0 > DRIFT_MIN_SPEED and (absf(steer_in) > 0.12 or absf(lat_v) > 0.8)

	# ── 纵向 ──
	var a := 0.0
	if engine_on and gear != 0 and throttle > 0.01 and shift_timer <= 0.02:
		var gdir := signf(float(gear))
		var ratio: float = GEAR_RATIO[gear]
		var v_lim: float = REDLINE_RPM / (ratio * RPM_PER_MS)
		if speed * gdir >= -0.05:
			var base: float = GEAR_ACCEL[abs(gear)]
			var curve := clampf(1.0 - pow(spd / v_lim, 2.2), 0.0, 1.0)
			var tq := 1.0 - 0.45 * clampf((rpm - 4000.0) / 1500.0, 0.0, 1.0)
			a += throttle * base * curve * tq * gdir
	if engine_on and gear != 0 and throttle <= 0.01 and spd > 0.15:
		a -= signf(speed) * (0.26 + 0.055 * float(mini(absi(gear), 4)))
	if spd > 0.05:
		a -= signf(speed) * (0.00075 * speed * speed + 0.10)
	# 漂移时后轮抱死侧滑，纵向阻力反而小；平路正常拉手刹仍按 HANDBRAKE_DECEL 减速
	if hb_drift and absf(lat_v) > 1.0:
		a -= signf(speed) * 0.45
	speed += a * dt
	acc = a

	var decel := 0.0
	if brake > 0.01:
		decel = brake * BRAKE_DECEL
	if handbrake:
		var hb := HANDBRAKE_DECEL
		if hb_drift:
			hb = HANDBRAKE_DRIFT_DECEL
		decel = maxf(decel, hb)
	if decel > 0.0:
		if absf(speed) <= decel * dt:
			speed = 0.0
		else:
			speed -= signf(speed) * decel * dt

	# ── 横向抓地：正常几乎立刻收住侧滑，漂移时后轮残余抓地很小 ──
	var grip_lat := GRIP_LAT_DRIFT if hb_drift else GRIP_LAT
	if absf(lat_v) > 0.001:
		if absf(lat_v) <= grip_lat * dt:
			lat_v = 0.0
		else:
			lat_v -= signf(lat_v) * grip_lat * dt

	# ── 横摆 ──
	var yr := 0.0
	if spd > 0.05:
		yr = speed * tan(steer) / WHEELBASE
		var alat := A_LAT_MAX
		if hb_drift:
			# 后轮抱死失去侧向抓地：车尾向外甩，横摆响应更快、上限更高；
			# 侧滑角越大前轮越饱和，横摆增益回落，避免无限打转
			var sat := clampf(1.0 - (absf(drift_slip) - 0.55) / 0.75, 0.22, 1.0)
			yr *= 1.0 + (DRIFT_YAW_GAIN - 1.0) * sat
			alat = A_LAT_MAX_DRIFT
		if spd > 1.2:
			var max_yr := alat / spd
			if absf(yr) > max_yr:
				yr = signf(yr) * max_yr
	yaw_rate = lerpf(yaw_rate, yr, 1.0 - exp(-dt * (10.0 if hb_drift else 22.0)))
	yaw += yaw_rate * dt
	lat_acc = speed * yaw_rate

	# ── 世界速度守恒：车头转过一个角度后，把旧的世界速度重新分解到新车轴 ──
	#    这就是「车头已经甩进去、车身还在按原方向滑」的漂移来源
	var vel_w := f0 * speed + r0 * lat_v
	pos += vel_w * dt
	var f1 := forward()
	var r1 := right()
	speed = vel_w.dot(f1)
	lat_v = vel_w.dot(r1)
	var vtot := sqrt(speed * speed + lat_v * lat_v)
	drift_slip = atan2(lat_v, maxf(absf(speed), 0.6)) if vtot > 0.5 else 0.0
	drifting = absf(drift_slip) > 0.17 and vtot > 4.0
	odo += vtot * dt

	# ── 转速 ──
	var rpm_target := 0.0
	if engine_on:
		if crank_timer > 0.0:
			rpm_target = 260.0
		elif gear == 0 or shift_timer > 0.0:
			rpm_target = IDLE_RPM + throttle * 2400.0
		else:
			var rg: float = spd * float(GEAR_RATIO[gear]) * RPM_PER_MS
			rpm_target = minf(maxf(rg, IDLE_RPM + throttle * 1500.0), REDLINE_RPM)
	rpm = lerpf(rpm, rpm_target, 1.0 - exp(-dt * 12.0))

	# ── 熄火判定（2 档及以上转速过低；拉手刹漂移时视作踩下离合，不熄火）──
	if engine_on and gear >= 2 and shift_timer <= 0.0 and not handbrake and spd > 0.15 and spd * GEAR_RATIO[gear] * RPM_PER_MS < STALL_RPM:
		stall_timer += dt
		if stall_timer > 0.3:
			_stall()
	else:
		stall_timer = 0.0

	# ── 转向灯随转向回正自动关闭 ──
	if sig_left and not hazard and (yaw - _sig_left_yaw0) > 0.55 and steer_in < 0.25:
		set_signal(1, false)
	if sig_right and not hazard and (_sig_right_yaw0 - yaw) > 0.55 and steer_in > -0.25:
		set_signal(2, false)


func _stall() -> void:
	engine_on = false
	stall_timer = 0.0
	emit_signal("stalled")

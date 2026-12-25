extends Node
## 总调度：构建场景 → 主菜单 → 上车准备 → 灯光考试 → 驾驶（考试 / 自由）→ 成绩单。
## 全部界面与场景节点在运行时用代码构建。

const DT := 1.0 / 60.0
const REC_PATH := "user://ke3_records.cfg"

var route: RoutePlan
var world: CourseBuilder
var car_view: CarView
var skids: SkidMarks
var audio: EngineAudio
var cam: DriveCamera
var ui: CanvasLayer
var hud: Hud
var menu: MenuOverlay
var overlay: Control = null

var model: VehicleModel
var session: ExamSession
var autopilot: Autopilot
var auto_demo := false
var mode := ""
var state := "menu"
var clock := 0.0
var traffic_views: Array = []
var _night := 0.0
var _night_target := 0.0
var _state_before_pause := ""
var _halt_t := 0.0

# 截图模式
var _shot_mode := false
var _shot_dir := ""
var _fast_steps := 1
var _free_hint := -1
var _free_s := 0.0
var _drift_cur := 0.0
var _drift_total := 0
var _drift_hold := 0.0
var _scripted := false           # 截图模式：由脚本直接给油/转向，不读键盘


func _ready() -> void:
	get_window().title = "科目三 · 道路驾驶模拟"
	_parse_args()
	route = RoutePlan.new()
	route.build()
	world = CourseBuilder.new()
	world.name = "World"
	add_child(world)
	world.build()
	skids = SkidMarks.new()
	skids.name = "SkidMarks"
	world.add_child(skids)
	model = VehicleModel.new()
	audio = EngineAudio.new()
	audio.name = "EngineAudio"
	add_child(audio)
	car_view = CarView.new()
	car_view.name = "Car"
	world.add_child(car_view)
	model.reset(CourseData.START_POS, 0.0, 1, true, true)
	car_view.update_view(DT, model, 0.0)
	cam = DriveCamera.new()
	cam.name = "Camera"
	add_child(cam)
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	hud = Hud.new()
	hud.visible = false
	ui.add_child(hud)
	hud.set_route(route)
	menu = MenuOverlay.new()
	ui.add_child(menu)
	menu.start_exam.connect(func() -> void: start_mode("exam"))
	menu.start_free.connect(func() -> void: start_mode("free"))
	enter_menu()
	if _shot_mode:
		_run_shots()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot_mode = true
			_shot_dir = arg.substr(7)


# ══════════════════════════════════════════════════════════════════
#  状态切换
# ══════════════════════════════════════════════════════════════════
func enter_menu() -> void:
	state = "menu"
	_remove_overlay()
	_clear_traffic()
	session = null
	autopilot = null
	auto_demo = false
	_night_target = 0.0
	_night = 0.0
	world.set_night(0.0)
	hud.visible = false
	menu.visible = true
	model.reset(CourseData.START_POS, 0.0, 1, true, true)
	car_view.update_view(DT, model, 0.0)
	# 菜单镜头：斜前方俯视考场起点
	cam.mode = 0
	cam.global_position = Vector3(14.5, 3.6, 57.5)
	cam.look_at(Vector3(-3.5, 1.15, 34.0), Vector3.UP)
	cam.fov = 54.0
	menu.set_record(_record_text())


func start_mode(m: String) -> void:
	mode = m
	_remove_overlay()
	menu.visible = false
	hud.visible = (m == "free")
	hud.set_exam(m == "exam")
	hud.clear_transient()
	_clear_traffic()
	model.reset(CourseData.START_POS, 0.0, 1, true, true)
	model.clock = 0.0
	auto_demo = false
	autopilot = null
	_night_target = 0.0
	world.set_night(_night)
	cam.mode = 0
	cam.snap(model)
	_halt_t = 0.0
	_reset_drift_state()
	if m == "exam":
		session = ExamSession.new()
		session.setup(route)
		session.attach(model)
		_connect_session(session)
		state = "preflight"
		session.begin_preflight()
		var pf := PreflightOverlay.new()
		ui.add_child(pf)
		overlay = pf
		pf.completed.connect(_on_preflight_done)
	else:
		session = null
		state = "driving"
		hud.banner("自由练习 · 随意驾驶", "info")


func _connect_session(s: ExamSession) -> void:
	s.announced.connect(_on_announced)
	s.deducted.connect(_on_deducted)
	s.traffic_request.connect(_on_traffic_request)
	s.finished.connect(_on_finished)


func _on_preflight_done() -> void:
	_remove_overlay()
	state = "quiz"
	_night_target = 1.0
	session.complete_preflight()
	var qz := LightsQuizOverlay.new()
	qz.session = session
	ui.add_child(qz)
	overlay = qz
	qz.quiz_finished.connect(_on_quiz_finished)


func _on_quiz_finished() -> void:
	if state != "quiz":
		return
	_remove_overlay()
	if session.state == ExamSession.State.DRIVING:
		_enter_driving_exam()
	# 若灯光考试直接不合格，session.finished 已触发 _on_finished


func _enter_driving_exam() -> void:
	_remove_overlay()
	state = "driving"
	_night_target = 0.0
	hud.visible = true
	hud.set_exam(true)
	hud.clear_transient()


func _on_finished(res: Dictionary) -> void:
	if state == "result":
		return
	state = "result"
	_remove_overlay()
	_save_record(res)
	var r := ResultOverlay.new()
	ui.add_child(r)
	overlay = r
	r.present(res)
	r.retry.connect(func() -> void: start_mode(mode))
	r.to_menu.connect(func() -> void: enter_menu())


func _pause() -> void:
	if state != "driving":
		return
	_state_before_pause = state
	state = "paused"
	var p := PauseOverlay.new()
	ui.add_child(p)
	overlay = p
	p.resume.connect(_resume)
	p.restart.connect(func() -> void: start_mode(mode))
	p.to_menu.connect(func() -> void: enter_menu())


func _resume() -> void:
	if state != "paused":
		return
	_remove_overlay()
	state = _state_before_pause
	model.throttle = 0.0
	model.brake = 0.0


func _remove_overlay() -> void:
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	overlay = null


# ══════════════════════════════════════════════════════════════════
#  考试事件
# ══════════════════════════════════════════════════════════════════
func _on_announced(text: String, kind: String) -> void:
	hud.banner(text, kind)


func _on_deducted(entry: Dictionary) -> void:
	hud.toast(entry)


func _on_traffic_request(kind: String, params: Dictionary) -> void:
	var actor := TrafficActor.create(kind, params)
	if session != null:
		session.traffic.append(actor)
	var tv := TrafficView.new()
	tv.build(kind)
	world.add_child(tv)
	tv.position = Vector3(actor.pos.x, 0.0, actor.pos.y)
	tv.rotation.y = actor.yaw
	traffic_views.append({"actor": actor, "view": tv})


func _clear_traffic() -> void:
	for e in traffic_views:
		if is_instance_valid(e.view):
			e.view.queue_free()
	traffic_views.clear()
	if session != null:
		session.traffic.clear()


func _reset_drift_state() -> void:
	_drift_cur = 0.0
	_drift_total = 0
	_drift_hold = 0.0
	if skids != null:
		skids.clear()
	if hud != null:
		hud.set_drift(false, 0.0, 0.0, 0)


## 自由练习漂移计分：侧滑角 × 合速度积分，回正 0.55s 后结算
func _update_drift(dt: float) -> void:
	if mode != "free" or state != "driving":
		return
	var v := model.total_speed()
	var on := model.drifting and v > 4.5
	if on:
		_drift_cur += absf(model.drift_slip) * v * 5.0 * dt
		_drift_hold = 0.0
	elif _drift_cur > 0.0:
		_drift_hold += dt
		if _drift_hold > 0.55:
			var banked := int(_drift_cur)
			_drift_total += banked
			if banked >= 15:
				hud.banner("漂移 +%d 分" % banked, "pass")
			_drift_cur = 0.0
			_drift_hold = 0.0
	hud.set_drift(on, absf(model.slip_deg()), _drift_cur, _drift_total)


func _actors() -> Array:
	if session != null:
		return session.traffic
	return []


# ══════════════════════════════════════════════════════════════════
#  输入
# ══════════════════════════════════════════════════════════════════
func _toggle_signal(which: int) -> void:
	if which == 1:
		var on := not model.sig_left
		model.set_signal(1, on)
		if on:
			model.set_signal(2, false)
	else:
		var on2 := not model.sig_right
		model.set_signal(2, on2)
		if on2:
			model.set_signal(1, false)


func _toggle_auto() -> void:
	if mode != "free" or state != "driving":
		return
	auto_demo = not auto_demo
	if auto_demo:
		autopilot = Autopilot.new()
		autopilot.setup(route)
		hud.banner("教练演示 · 自动驾驶", "info")
	else:
		model.throttle = 0.0
		model.brake = 0.0
		hud.banner("已接管车辆", "info")


func _reset_free() -> void:
	if mode != "free" or state != "driving":
		return
	_clear_traffic()
	auto_demo = false
	autopilot = null
	model.reset(CourseData.START_POS, 0.0, 1, true, true)
	_free_hint = -1
	_reset_drift_state()
	cam.snap(model)
	hud.clear_transient()
	hud.banner("已回到起点", "info")


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = (event as InputEventKey).keycode
	if state == "menu":
		return
	if state == "paused":
		if k == KEY_ESCAPE:
			_resume()
		return
	if state == "result" or state == "preflight" or state == "quiz":
		return
	if state != "driving":
		return
	match k:
		KEY_Q:
			_toggle_signal(1)
		KEY_E:
			_toggle_signal(2)
		KEY_H:
			model.hazard = not model.hazard
		KEY_SPACE:
			model.handbrake = not model.handbrake
		KEY_L:
			model.cycle_headlight()
		KEY_C:
			cam.next_mode()
			cam.snap(model)
		KEY_I:
			model.restart_engine()
		KEY_M:
			var muted := audio.toggle_mute()
			hud.banner("已静音 —— 按 M 恢复" if muted else "声音已开启", "info")
		KEY_P:
			_toggle_auto()
		KEY_BACKSPACE:
			_reset_free()
		KEY_ESCAPE:
			_pause()
		KEY_1:
			model.request_gear(1)
		KEY_2:
			model.request_gear(2)
		KEY_3:
			model.request_gear(3)
		KEY_4:
			model.request_gear(4)
		KEY_5:
			model.request_gear(5)
		KEY_R:
			model.request_gear(-1)
		KEY_N:
			model.request_gear(0)


func _read_input() -> void:
	var thr := 0.0
	var brk := 0.0
	var st := 0.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		thr = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		brk = 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		st += 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		st -= 1.0
	model.throttle = thr
	model.brake = brk
	model.steer_in = st


# ══════════════════════════════════════════════════════════════════
#  主循环
# ══════════════════════════════════════════════════════════════════
func _sim_step(dt: float) -> void:
	if state != "driving":
		return
	if auto_demo and autopilot != null:
		autopilot.drive(dt, model, session.drive_clock if session != null else clock)
	elif not _scripted:
		_read_input()
	model.step(dt)
	if session != null:
		session.tick(dt, model)


func _refresh_visuals(dt: float) -> void:
	car_view.update_view(dt, model, _night)
	if skids != null:
		skids.update_marks(model, state == "driving")
	cam.follow(dt, model)
	for e in traffic_views:
		var a: TrafficActor = e.actor
		var v: TrafficView = e.view
		if is_instance_valid(v):
			v.visible = a.active
			if a.active:
				v.position = Vector3(a.pos.x, 0.0, a.pos.y)
				v.rotation.y = a.yaw
	world.update(session.drive_clock if (session != null and session.state == ExamSession.State.DRIVING) else clock)
	var hud_s := 0.0
	if session != null and session.state == ExamSession.State.DRIVING:
		hud_s = session.car_s
	elif session == null:
		var nr := route.nearest(model.pos, _free_hint, 200)
		_free_hint = nr.i
		_free_s = nr.s
		hud_s = _free_s
	hud.tick(dt, model, session, route, _actors(), mode, hud_s, clock)


func _process(delta: float) -> void:
	var dt: float = clampf(delta, 0.001, 0.05)
	clock += dt
	_night = move_toward(_night, _night_target, dt * 1.6)
	world.set_night(_night)
	if state == "menu":
		audio.update(dt, model, false)
		return
	if state == "paused" or state == "result" or state == "preflight" or state == "quiz":
		audio.update(dt, model, false)
		_refresh_visuals(dt)
		return
	# 驾驶中
	if _fast_steps > 1:
		for _i in _fast_steps:
			_sim_step(DT)
			if state != "driving":
				break
	else:
		_sim_step(dt)
	var vdt := DT * float(_fast_steps) if _fast_steps > 1 else dt
	audio.update(vdt, model, state == "driving")
	_update_drift(vdt)
	_refresh_visuals(vdt)


# ══════════════════════════════════════════════════════════════════
#  成绩记录
# ══════════════════════════════════════════════════════════════════
func _load_records() -> Dictionary:
	var cfg := ConfigFile.new()
	var err := cfg.load(REC_PATH)
	if err != OK:
		return {"best_score": 0, "best_time": 0.0, "exams": 0, "passes": 0, "best_date": ""}
	return {
		"best_score": int(cfg.get_value("rec", "best_score", 0)),
		"best_time": float(cfg.get_value("rec", "best_time", 0.0)),
		"exams": int(cfg.get_value("rec", "exams", 0)),
		"passes": int(cfg.get_value("rec", "passes", 0)),
		"best_date": str(cfg.get_value("rec", "best_date", "")),
	}


func _save_record(res: Dictionary) -> void:
	if _shot_mode:
		return
	var r := _load_records()
	var score: int = int(res.get("score", 0))
	var passed: bool = bool(res.get("passed", false))
	r.exams = int(r.exams) + 1
	if passed:
		r.passes = int(r.passes) + 1
	if score > int(r.best_score) or (score == int(r.best_score) and passed and float(res.time) < float(r.best_time)):
		r.best_score = score
		r.best_time = float(res.time)
		r.best_date = Time.get_date_string_from_system()
		if not passed:
			r.best_time = 0.0
	var cfg := ConfigFile.new()
	cfg.set_value("rec", "best_score", r.best_score)
	cfg.set_value("rec", "best_time", r.best_time)
	cfg.set_value("rec", "exams", r.exams)
	cfg.set_value("rec", "passes", r.passes)
	cfg.set_value("rec", "best_date", r.best_date)
	cfg.save(REC_PATH)


func _record_text() -> String:
	var r := _load_records()
	if int(r.exams) == 0:
		return "尚无考试记录 —— 祝你一次通过"
	var t := float(r.best_time)
	var s := "最佳成绩：%d 分" % int(r.best_score)
	if int(r.best_score) >= 90 and t > 0.0:
		s += " · 用时 %02d:%02d" % [int(t) / 60, int(t) % 60]
	s += "　　已考 %d 次 · 合格 %d 次" % [int(r.exams), int(r.passes)]
	return s


# ══════════════════════════════════════════════════════════════════
#  截图模式（-- --shot=目录）
# ══════════════════════════════════════════════════════════════════
func _wait_frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _save_shot(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _shot_dir.path_join(file_name)
	var err := img.save_png(path)
	print("[shot] %s -> %s" % [file_name, "ok" if err == OK else "ERR %d" % err])


func _run_shots() -> void:
	await _wait_frames(30)
	await _save_shot("01_menu.png")
	start_mode("exam")
	await _wait_frames(16)
	await _save_shot("02_preflight.png")
	# 完成上车准备
	if overlay is PreflightOverlay:
		for _i in 3:
			(overlay as PreflightOverlay)._advance()
	var guard := 0
	while not (overlay is LightsQuizOverlay) and guard < 300:
		guard += 1
		await get_tree().process_frame
	await _wait_frames(20)
	await _save_shot("03_lights_quiz.png")
	# 全部答对灯光题（等每题反馈结束）
	guard = 0
	while state == "quiz" and guard < 4000:
		guard += 1
		if overlay is LightsQuizOverlay and session.state == ExamSession.State.QUIZ:
			var qz := overlay as LightsQuizOverlay
			if not qz._locked:
				var q: Dictionary = session.quiz_current()
				if not q.is_empty():
					var ans := 0
					for row in ExamSession.QUIZ_BANK:
						if row[0] == q.q:
							ans = int(row[1])
					qz._answer(ans)
		await get_tree().process_frame
	# 驾驶：教练演示 + 8 倍速
	if state == "driving":
		auto_demo = true
		autopilot = Autopilot.new()
		autopilot.setup(route)
		_fast_steps = 8
		var plan := [
			[11.0, "04_start.png"],
			[38.0, "05_gear.png"],
			[72.5, "06_overtake.png"],
			[104.0, "07_uturn.png"],
			[181.0, "08_left_turn.png"],
			[201.0, "09_right_turn.png"],
			[226.0, "10_park.png"],
		]
		var pi := 0
		guard = 0
		while state == "driving" and guard < 6000:
			guard += 1
			await get_tree().process_frame
			if pi < plan.size() and session.drive_clock >= float(plan[pi][0]):
				await _save_shot(str(plan[pi][1]))
				pi += 1
		_fast_steps = 1
	await _wait_frames(24)
	if state == "result":
		await _save_shot("11_result.png")
	# 自由练习一帧
	start_mode("free")
	await _wait_frames(25)
	await _save_shot("12_free.png")
	# 漂移演示：直路加速 → 拉手刹打方向甩尾 → 回正，保存胎烟 / 胎痕 / 计分画面
	# 截图模式窗口常跑在无垂直同步的高帧率下，用 3 倍定步长推进保证 0.6s 内甩出明显侧滑
	_scripted = true
	_fast_steps = 3
	start_mode("free")
	_scripted = true
	_fast_steps = 3
	model.reset(Vector2(1.75, -30.0), 0.0, 2, false, true)
	model.speed = 11.5
	model.rpm = model.rpm_in_gear(2, 11.5)
	_free_hint = -1
	cam.snap(model)
	for _i in 16:
		model.throttle = 0.9
		model.steer_in = 0.0
		model.handbrake = false
		await get_tree().process_frame
	var shot_done := false
	for _i in 24:
		model.throttle = 0.55
		model.steer_in = 1.0
		model.handbrake = true
		await get_tree().process_frame
		if not shot_done and absf(model.slip_deg()) > 24.0:
			shot_done = true
			await _save_shot("13_drift.png")
		if shot_done:
			break
	for _i in 22:
		model.throttle = 0.35
		model.steer_in = 0.0
		model.handbrake = false
		await get_tree().process_frame
		if _i == 17:
			await _save_shot("14_drift_exit.png")
	_scripted = false
	_fast_steps = 1
	print("[shot] sfx ", audio.played)
	print("[shot] done")
	get_tree().quit()

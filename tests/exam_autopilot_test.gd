extends SceneTree
## 无头回归测试：自动驾驶完整跑完科目三考试，断言满分合格。
## 运行：godot --headless --path . -s tests/exam_autopilot_test.gd [-- --log]

const DT := 1.0 / 60.0
const MARK_NAMES := ["start", "started", "st_a", "st_b", "gr_a", "gr_b", "jA_z0", "jA_done", "lc_a", "lc_b", "oc_a", "oc_b",
	"bus0", "bus1", "sch0", "sch1", "cw0", "cw1", "mt0", "mt1", "ut_a", "ut_b", "lt_a", "lt_b", "rt_a", "rt_b", "pk_a", "park"]


func _initialize() -> void:
	var verbose := "--log" in OS.get_cmdline_user_args()
	var route := RoutePlan.new()
	route.build()
	print("[test] route total_s=%.1f m  lights=%d" % [route.total_s, route.lights.size()])
	var line := ""
	for k in MARK_NAMES:
		line += "%s=%.0f " % [k, route.mark(k)]
	print("[test] marks: " + line)

	var m := VehicleModel.new()
	m.reset(CourseData.START_POS, 0.0, 1, true, true)
	var session := ExamSession.new()
	session.setup(route)
	session.attach(m)

	session.announced.connect(func(text: String, kind: String) -> void:
		if kind == "voice" or kind == "info":
			print("[播报 %6.1fs s=%4.0f] %s" % [session.drive_clock, session.car_s, text])
		elif verbose:
			print("        (%s %s)" % [kind, text])
	)
	session.deducted.connect(func(e: Dictionary) -> void:
		print("[扣分 %6.1fs s=%4.1f %s] -%d %s" % [e.time, e.s, "FAIL " if e.fail else "minor", e.points, e.text])
	)
	session.traffic_request.connect(func(kind: String, params: Dictionary) -> void:
		session.traffic.append(TrafficActor.create(kind, params))
		print("[交通车 %6.1fs] spawn %s at %s v=%.1f" % [session.drive_clock, kind, str(params.pos), params.speed])
	)
	session.finished.connect(func(res: Dictionary) -> void:
		print("[结束] passed=%s score=%d time=%.1fs dist=%.0fm max=%.1fkm/h items=%d/%d reason=%s" % [
			str(res.passed), res.score, res.time, res.distance, res.max_speed, res.passed_items, res.total_items, res.reason])
	)

	# 上车准备 + 灯光考试（全部答对）
	session.begin_preflight()
	session.complete_preflight()
	var guard := 0
	while session.state == ExamSession.State.QUIZ and guard < 20:
		guard += 1
		var q: Dictionary = session.quiz_current()
		var ans := 0
		for row in ExamSession.QUIZ_BANK:
			if row[0] == q.q:
				ans = int(row[1])
		session.answer_quiz(ans)

	if session.state != ExamSession.State.DRIVING:
		print("[test] FAILED: 未能进入驾驶阶段 state=%d" % session.state)
		quit(1)
		return

	# 可选：--offset=秒 给信号灯时钟加偏移，用于测试红灯等待
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--offset="):
			session.drive_clock = float(arg.substr(9))
			print("[test] light clock offset = %.1f s" % session.drive_clock)

	var ap := Autopilot.new()
	ap.setup(route)
	var steps := 0
	var max_steps := 60 * 60 * 12
	while session.state == ExamSession.State.DRIVING and steps < max_steps:
		ap.drive(DT, m, session.drive_clock)
		m.step(DT)
		session.tick(DT, m)
		steps += 1
		if verbose and (session.car_s > 786.0 and session.car_s < 840.0 or session.car_s > 1412.0 and session.car_s < 1462.0) and steps % 6 == 0:
			var rp: Vector2 = route.point_at(session.car_s)
			print("   D s=%.1f pos=(%.2f, %.2f) route=(%.2f, %.2f) yaw=%.2f steer=%.2f v=%.2f" % [session.car_s, m.pos.x, m.pos.y, rp.x, rp.y, m.yaw, m.steer, m.speed])
		if verbose and steps % 600 == 0:
			print("  [%5.1fs] s=%4.0f pos=(%.1f, %.1f) v=%4.1f km/h gear=%s rpm=%4.0f score=%d item=%s" % [
				steps * DT, session.car_s, m.pos.x, m.pos.y, m.speed * 3.6, m.gear_name(), m.rpm, session.score, _cur_item(session)])

	if session.state == ExamSession.State.DRIVING:
		print("[test] TIMEOUT 未在限定时间内完成 s=%.1f/%.1f pos=(%.1f, %.1f)" % [session.car_s, route.total_s, m.pos.x, m.pos.y])
		quit(1)
		return

	var res: Dictionary = session.result
	var ok: bool = bool(res.get("passed", false)) and int(res.get("score", 0)) == 100
	print("[test] RESULT %s  score=%d  deductions=%d  time=%.1fs" % ["PASS" if ok else "FAIL", res.get("score", -1), res.deductions.size(), res.get("time", 0.0)])
	for it in res.get("items", []):
		print("   %-14s %s" % [it.name, ["等待", "进行", "通过", "未通过"][int(it.state)]])
	quit(0 if ok else 1)


func _cur_item(session: ExamSession) -> String:
	for it in session.items:
		if it.state == ExamSession.ItemState.ACTIVE:
			return it.name
	return "-"

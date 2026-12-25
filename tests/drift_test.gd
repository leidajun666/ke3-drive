extends SceneTree
## 漂移回归测试（无头）：
##   1) 40 km/h 2 档，拉手刹 + 左打方向 0.45s → 应甩出明显侧滑角与横摆；
##   2) 松开手刹回正 0.5s → 应恢复抓地（侧滑角回到 2° 以内）；
##   3) 普通高速转向（不拉手刹）→ 不应进入漂移。

func _initialize() -> void:
	var dt := 1.0 / 60.0
	var m := VehicleModel.new()
	m.reset(Vector2.ZERO, 0.0, 2, false, true)
	m.speed = 11.0
	m.rpm = m.rpm_in_gear(2, 11.0)
	var max_slip := 0.0
	for _i in 27:
		m.steer_in = 1.0
		m.throttle = 0.35
		m.handbrake = true
		m.step(dt)
		max_slip = maxf(max_slip, absf(m.slip_deg()))
	var yaw_after := m.yaw
	assert(max_slip > 14.0, "drift slip too small: %.2f" % max_slip)
	assert(yaw_after > 0.25, "yaw response too weak: %.3f" % yaw_after)

	var recover_slip := 0.0
	for i in 30:
		m.steer_in = 0.0
		m.throttle = 0.35
		m.handbrake = false
		m.step(dt)
		if i == 29:
			recover_slip = absf(m.slip_deg())
	assert(recover_slip < 2.0, "did not recover grip: %.2f" % recover_slip)

	var n := VehicleModel.new()
	n.reset(Vector2.ZERO, 0.0, 3, false, true)
	n.speed = 14.0
	n.rpm = n.rpm_in_gear(3, 14.0)
	var max_normal := 0.0
	for _i in 60:
		n.steer_in = 1.0
		n.throttle = 0.3
		n.step(dt)
		max_normal = maxf(max_normal, absf(n.slip_deg()))
	assert(max_normal < 3.0, "normal cornering slips too much: %.2f" % max_normal)
	assert(not n.drifting)

	print("[drift_test] PASS max_slip=%.1f° yaw=%.1f° recover_slip=%.2f° normal_slip=%.2f°" % [max_slip, rad_to_deg(yaw_after), recover_slip, max_normal])
	quit()

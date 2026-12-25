class_name TrafficActor
extends RefCounted
## 考试中出现的交通车（纯逻辑）。渲染层只读它的 pos / yaw。

var kind := "van"
var pos := Vector2.ZERO
var yaw := 0.0
var speed := 0.0
var half_l := 2.4
var half_w := 0.98
var active := true
var color_hint := 0


func dir() -> Vector2:
	return Vector2(-sin(yaw), -cos(yaw))


func tick(dt: float) -> void:
	if not active:
		return
	pos += dir() * speed * dt


static func create(kind_: String, params: Dictionary) -> TrafficActor:
	var a := TrafficActor.new()
	a.kind = kind_
	a.pos = params.get("pos", Vector2.ZERO)
	a.yaw = params.get("yaw", 0.0)
	a.speed = params.get("speed", 0.0)
	if kind_ == "van":
		a.half_l = 3.3
		a.half_w = 1.08
	else:
		a.half_l = 2.3
		a.half_w = 0.94
	return a

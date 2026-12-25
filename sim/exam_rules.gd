class_name ExamRules
extends RefCounted
## 科目三评判规则表。points=10 为一般扣分（可累积），points=100 为不合格（立即结束）。

const RULES := {
	# ── 一般扣分 ──
	"stall": {"points": 10, "text": "发动机熄火一次"},
	"gear_high_low": {"points": 10, "text": "高挡低速行驶，挡位与速度不匹配"},
	"gear_low_high": {"points": 10, "text": "低挡高速行驶，挡位与速度不匹配"},
	"signal_short": {"points": 10, "text": "转向灯开启不足3秒即转向"},
	"signal_missing": {"points": 10, "text": "变更车道/转向未按规定开启转向灯"},
	"signal_left_on": {"points": 10, "text": "转向灯开启后长时间未关闭"},
	"handbrake_drag": {"points": 10, "text": "起步后未及时松开驻车制动器"},
	"edge_line": {"points": 10, "text": "车轮轧路边缘线"},
	"overspeed_minor": {"points": 10, "text": "超过规定车速（未达50%）"},
	"park_far": {"points": 10, "text": "靠边停车车身距路缘超过30厘米未超过50厘米"},
	"park_nobrake": {"points": 10, "text": "停车后未拉紧驻车制动器"},
	"start_nosignal": {"points": 10, "text": "起步前未开启左转向灯"},
	"gear_skip": {"points": 10, "text": "加减档操作未逐级换挡"},
	"shift_incomplete": {"points": 10, "text": "未按要求完成加减档操作（加至4档后减至2档）"},
	"straight_slow": {"points": 10, "text": "直线行驶速度过低"},
	"overtake_noreturn": {"points": 10, "text": "超车后未及时驶回原车道"},
	"quiz_wrong": {"points": 10, "text": "模拟夜间灯光考试操作错误"},

	# ── 不合格 ──
	"zone_speed": {"points": 100, "text": "通过{zone}未减速慢行", "fail": true},
	"red_light": {"points": 100, "text": "闯红灯", "fail": true},
	"center_line": {"points": 100, "text": "轧中心实线 / 逆向行驶", "fail": true},
	"off_road": {"points": 100, "text": "驶出路面", "fail": true},
	"collision": {"points": 100, "text": "与车辆发生碰撞", "fail": true},
	"overspeed_major": {"points": 100, "text": "超速50%以上", "fail": true},
	"straight_weave": {"points": 100, "text": "方向控制不稳，不能保持直线行驶", "fail": true},
	"not_follow": {"points": 100, "text": "不按考试指令 / 路线行驶", "fail": true},
	"park_too_far": {"points": 100, "text": "靠边停车车身距路缘超过50厘米", "fail": true},
	"park_fail": {"points": 100, "text": "未按规定靠边停车", "fail": true},
	"lane_change_fail": {"points": 100, "text": "未按指令完成变更车道", "fail": true},
	"overtake_wrong_side": {"points": 100, "text": "未从左侧超越车辆", "fail": true},
	"overtake_fail": {"points": 100, "text": "未完成超车动作", "fail": true},
	"turn_lane_wrong": {"points": 100, "text": "未按导向车道行驶", "fail": true},
	"uturn_fail": {"points": 100, "text": "未按规定掉头", "fail": true},
	"quiz_fail": {"points": 100, "text": "模拟夜间灯光考试成绩不合格", "fail": true},
	"belt": {"points": 100, "text": "未系安全带起步", "fail": true},
}


static func text_of(code: String, params: Dictionary = {}) -> String:
	var t: String = RULES[code].text
	for k in params:
		t = t.replace("{" + str(k) + "}", str(params[k]))
	return t


static func points_of(code: String) -> int:
	return int(RULES[code].points)


static func is_fail(code: String) -> bool:
	return bool(RULES[code].get("fail", false))

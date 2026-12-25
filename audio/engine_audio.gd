class_name EngineAudio
extends AudioStreamPlayer
## 程序化「声浪 + 涡轮」：零音频素材，用 AudioStreamGenerator 实时合成。
## 参考网上对马自达 RX-7 涡轮声的描述（WattGrowl 合成的 stututu / pssh 示例）：
##   · 引擎：四缸机排气脉冲（点火基频 = rpm/60 × 2）叠加 2/3/4/5/6/8 阶谐波 + 半频起伏；
##   · 涡轮起压：随增压值升高的高频哨音（spool whine）+ 进气嘶声；
##   · 收油泄压：大增压松油门时一声「呲 / pssh」泄压阀，高增压时叠上「stu-tu-tu」喘振脉冲。
## 全部实时合成，不依赖任何外部音频文件与版权素材。

const MIX_RATE := 22050
const BUFFER_LEN := 0.12
const DT_S := 1.0 / 22050.0
const TWO_PI := TAU

# 引擎谐波次数 / 初相 / 基础幅度（内联展开便于提速）
const O2 := 2.0
const O3 := 3.0
const O4 := 4.0
const O5 := 5.0
const O6 := 6.0
const O8 := 8.0
const P2 := 0.35
const P3 := 0.90
const P4 := 1.25
const P5 := 0.55
const P6 := 2.05
const P8 := 0.75
const A1 := 0.40
const A2 := 0.50
const A3 := 0.24
const A4 := 0.30
const A5 := 0.10
const A6 := 0.16
const A8 := 0.09

var muted := false

var _pb: AudioStreamGeneratorPlayback
# ── 引擎 ──
var _w := 0.0
var _w_half := 0.0
var _g := 0.0
var _g_t := 0.0
var _amp := [A1, A2, A3, A4, A5, A6, A8]
var _amp_t := [A1, A2, A3, A4, A6, A8]
var _noise_g := 0.0
var _noise_t := 0.0
var _noise_lp := 0.0
var _lp := 0.0
var _lp_coef := 0.25
var _seed := 20261225
var _dw := 0.0
# ── 涡轮 ──
var _boost := 0.0              # 0..1 增压值（带涡轮迟滞）
var _prev_thr := 0.0
var _prev_active := false
var _wh_phase := 0.0
var _wh_freq := 1800.0
var _wh_freq_t := 1800.0
var _wh_amp := 0.0
var _wh_amp_t := 0.0
var _hiss_g := 0.0
var _hiss_t := 0.0
var _hp_lp := 0.0
# ── 泄压阀 / 喘振 ──
var _bov_t := 99.0
var _bov_len := 0.5
var _bov_amp := 0.0
var _bov_flutter := 0.0
var _flut_phase := 0.0
# ── 轮胎尖叫（漂移 / 手刹抱死）──
var _sq_phase := 0.0
var _sq_freq := 1200.0
var _sq_amp := 0.0
var _sq_amp_t := 0.0


func _ready() -> void:
	# 无头 / 无声卡环境（Dummy 驱动）不创建播放实例，避免无意义的混音缓冲
	if AudioServer.get_driver_name() == "Dummy":
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = BUFFER_LEN
	stream = gen
	play()
	_pb = get_stream_playback() as AudioStreamGeneratorPlayback


func _exit_tree() -> void:
	stop()
	_pb = null
	stream = null


## 返回切换后的静音状态（true = 已静音）
func toggle_mute() -> bool:
	muted = not muted
	return muted


func _process(_delta: float) -> void:
	# 兜底：main 正常每帧调用 update() 填缓冲；这里只防饿死
	if _pb != null and _pb.get_frames_available() > MIX_RATE / 20:
		_push_frames(mini(_pb.get_frames_available(), 2048))


## 每帧由 main 调用：active = 当前是否应该出声（菜单/暂停/成绩单时为 false）
func update(dt: float, m: VehicleModel, active: bool) -> void:
	var on := active and not muted
	var gain_t := 0.0
	var freq := 26.7
	var noise_t := 0.0
	var bright := 0.55
	var boost_t := 0.0
	var load := 0.0
	if on:
		if m.engine_on:
			load = clampf(m.throttle, 0.0, 1.0)
			var rpm01 := clampf((m.rpm - 800.0) / 4700.0, 0.0, 1.0)
			freq = clampf(m.rpm, 600.0, 6200.0) / 60.0 * 2.0
			gain_t = 0.20 + 0.24 * load + 0.20 * rpm01
			noise_t = 0.05 + 0.16 * load + 0.08 * rpm01
			bright = 0.55 + 0.65 * maxf(load, rpm01 * 0.9)
			# 涡轮：需要油门 + 转速起来才建压
			boost_t = load * clampf((rpm01 - 0.08) / 0.55, 0.0, 1.0)
		elif m.crank_timer > 0.0:
			# 起动机拖转
			freq = 30.0
			gain_t = 0.34
			noise_t = 0.22
			bright = 0.7
	_dw = TWO_PI * freq / float(MIX_RATE)
	_g_t = gain_t
	_noise_t = noise_t

	# ── 涡轮迟滞：建压较慢、泄压较快 ──
	var rate := 2.6 if boost_t > _boost else 5.0
	_boost = lerpf(_boost, boost_t, minf(1.0, dt * rate))

	# ── 收油瞬间触发泄压阀（换挡松油也会响，很像真车）──
	if _prev_active and on and m.engine_on and _prev_thr > 0.30 and m.throttle < 0.12 and _boost > 0.22:
		_bov_t = 0.0
		_bov_len = 0.40 + 0.24 * _boost
		_bov_amp = 0.38 + 0.62 * _boost
		_bov_flutter = 1.0 if _boost > 0.62 else (0.5 if _boost > 0.40 else 0.0)
		_flut_phase = 0.0
	_prev_thr = m.throttle if on else 0.0
	_prev_active = on

	# ── 哨音 / 进气嘶声目标（参考 Turbo-Boost 素材：主体峰值 1.4~1.9kHz 随速度上扫）──
	var spool := clampf(_boost, 0.0, 1.0)
	var rpm01b := clampf((m.rpm - 800.0) / 4700.0, 0.0, 1.0)
	_wh_freq_t = 1050.0 + 2500.0 * spool * (0.55 + 0.45 * rpm01b)
	_wh_amp_t = 0.085 * spool * (0.40 + 0.60 * load)
	_hiss_t = 0.060 * spool
	var kk := minf(1.0, dt * 14.0)
	_wh_freq = lerpf(_wh_freq, _wh_freq_t, kk)
	_wh_amp = lerpf(_wh_amp, _wh_amp_t, kk)
	_hiss_g = lerpf(_hiss_g, _hiss_t, kk)

	# ── 轮胎尖叫目标（参考 Tire-Skid 素材：约 1.3kHz 窄带尖啸 + 噪声）──
	var vtot := m.total_speed()
	var skid_t := 0.0
	if on and vtot > 2.0:
		var slide := clampf((absf(m.lat_v) - 0.5) / 4.2, 0.0, 1.0)
		var lock := 0.55 if (m.handbrake and absf(m.speed) > 1.2) else 0.0
		skid_t = clampf(slide + lock * clampf(vtot / 8.0, 0.35, 1.0), 0.0, 1.0) * clampf(vtot / 6.0, 0.25, 1.0)
	_sq_amp_t = 0.20 * skid_t
	var sq_target_f := 1080.0 + 420.0 * clampf(vtot / 14.0, 0.0, 1.0) - 140.0 * absf(m.drift_slip)
	_sq_freq = lerpf(_sq_freq, sq_target_f, minf(1.0, dt * 10.0))
	_sq_amp = lerpf(_sq_amp, _sq_amp_t, minf(1.0, dt * (20.0 if _sq_amp_t > _sq_amp else 10.0)))

	# 谐波亮度（高次谐波随负载变强）
	var k := minf(1.0, dt * 12.0)
	_amp_t[0] = A1
	_amp_t[1] = A2 * bright
	_amp_t[2] = A3 * bright
	_amp_t[3] = A4 * bright
	_amp_t[4] = A6 * (bright + 0.1)
	_amp_t[5] = A8 * (bright + 0.1)
	_amp[0] = lerpf(float(_amp[0]), float(_amp_t[0]), k)
	_amp[1] = lerpf(float(_amp[1]), float(_amp_t[1]), k)
	_amp[2] = lerpf(float(_amp[2]), float(_amp_t[2]), k)
	_amp[3] = lerpf(float(_amp[3]), float(_amp_t[3]), k)
	_amp[4] = lerpf(float(_amp[4]), float(_amp_t[4]), k)
	_amp[5] = lerpf(float(_amp[5]), float(_amp_t[5]), k)
	# 低通截止随转速上升（怠速闷、高转亮）
	var cutoff := 260.0 + m.rpm * 0.36
	_lp_coef = clampf(1.0 - exp(-TWO_PI * cutoff / float(MIX_RATE)), 0.05, 0.9)

	if _pb == null:
		return
	var frames := _pb.get_frames_available()
	if frames <= 0:
		return
	_push_frames(mini(frames, 4096))


func _push_frames(frames: int) -> void:
	var buf := PackedVector2Array()
	buf.resize(frames)
	# 引擎
	var w := _w
	var wh := _w_half
	var dw := _dw
	var dwh := dw * 0.5
	var g := _g
	var gt := _g_t
	var ng := _noise_g
	var ngt := _noise_t
	var nl := _noise_lp
	var lp := _lp
	var lpc := _lp_coef
	var seed_i := _seed
	var a1 := float(_amp[0])
	var a2 := float(_amp[1])
	var a3 := float(_amp[2])
	var a4 := float(_amp[3])
	var a6 := float(_amp[4])
	var a8 := float(_amp[5])
	# 涡轮
	var wh_phase := _wh_phase
	var dwhf := TWO_PI * _wh_freq / float(MIX_RATE)
	var wh_amp := _wh_amp
	var hiss_g := _hiss_g
	var hp_lp := _hp_lp
	# 泄压阀
	var bt := _bov_t
	var blen := _bov_len
	var bamp := _bov_amp
	var bflut := _bov_flutter
	var fph := _flut_phase
	var bov_on := bt < blen
	# 轮胎尖叫
	var sq_phase := _sq_phase
	var sq_inc := TWO_PI * _sq_freq / float(MIX_RATE)
	var sq_amp := _sq_amp
	for i in frames:
		w += dw
		if w >= TWO_PI:
			w -= TWO_PI
		wh += dwh
		if wh >= TWO_PI:
			wh -= TWO_PI
		# 线性同余噪声（排气/进气/泄压共用）
		seed_i = (seed_i * 1664525 + 1013904223) & 0xFFFFFFFF
		var nz := float(seed_i & 0x7FFFFFFF) * (1.0 / 1073741823.0) - 1.0
		nl += (nz - nl) * 0.30
		# 明亮的嘶声分量（高通）
		hp_lp += (nz - hp_lp) * 0.10
		var hp := nz - hp_lp
		# 排气脉冲：基频 + 2/3/4/5/6/8 阶谐波
		var s := a1 * sin(w)
		s += a2 * sin(w * O2 + P2)
		s += a3 * sin(w * O3 + P3)
		s += a4 * sin(w * O4 + P4)
		s += a6 * sin(w * O6 + P6)
		s += a8 * sin(w * O8 + P8)
		# 半频起伏：怠速「突突」的不均匀感
		s *= 0.84 + 0.16 * sin(wh)
		g += (gt - g) * 0.0018
		ng += (ngt - ng) * 0.0012
		lp += (s * g + nl * ng - lp) * lpc
		# 涡轮层（不经过引擎低通，保持哨音清亮）
		var turbo := 0.0
		if wh_amp > 0.0005:
			wh_phase += dwhf
			if wh_phase >= TWO_PI:
				wh_phase -= TWO_PI
			turbo += (sin(wh_phase) + 0.28 * sin(wh_phase * 2.0 + 0.5)) * wh_amp
		if hiss_g > 0.0005:
			turbo += hp * hiss_g
		if bov_on:
			bt += DT_S
			if bt >= blen:
				bov_on = false
				turbo += 0.0
			else:
				var tt := bt
				# 起音 12ms，指数衰减
				var eb := minf(1.0, tt / 0.012) * exp(-tt / 0.095)
				var pulse := 1.0
				if bflut > 0.0:
					# stututu：脉冲频率从 ~27Hz 降到 ~12Hz，像压气机倒流喘振
					fph += TWO_PI * (27.0 - 15.0 * tt / blen) * DT_S
					if fph >= TWO_PI:
						fph -= TWO_PI
					var sp := sin(fph)
					var pp := 0.0
					if sp > 0.0:
						pp = sp * sp * sp * 1.35
					pulse = lerpf(1.0, pp, bflut)
				turbo += hp * bamp * eb * pulse * 0.62
		# 轮胎尖叫层：约 1.1~1.5kHz 基频 + 2/3 阶泛音 + 少量嘶声，轻微抖动
		var sq := 0.0
		if sq_amp > 0.0008:
			sq_phase += sq_inc * (1.0 + 0.016 * sin(wh * 3.0))
			if sq_phase >= TWO_PI:
				sq_phase -= TWO_PI
			sq = (sin(sq_phase) + 0.48 * sin(sq_phase * 2.0 + 0.4) + 0.22 * sin(sq_phase * 3.0 + 0.9) + hp * 0.35) * sq_amp * (0.82 + 0.18 * sin(wh))
		var v := lp * 0.82 + turbo + sq
		buf[i] = Vector2(clampf(v, -0.96, 0.96), clampf(v, -0.96, 0.96))
	_w = w
	_w_half = wh
	_g = g
	_noise_g = ng
	_noise_lp = nl
	_lp = lp
	_seed = seed_i
	_wh_phase = wh_phase
	_hp_lp = hp_lp
	_bov_t = bt
	_bov_flutter = bflut
	_flut_phase = fph
	_sq_phase = sq_phase
	_pb.push_buffer(buf)

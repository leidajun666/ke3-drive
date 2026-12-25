# assets/audio —— 实录音效采样

本目录的 7 个 WAV 都裁切 / 重采样 / 归一化自 [TopsTip · Car Action Sound Effects](https://topstip.com/car-action-sound-effects/)。
全部是 **44.1 kHz · 单声道 · 16-bit PCM**（导入设置 `compress/mode=0`），由 `audio/engine_audio.gd` 播放；
引擎 / 涡轮 / 泄压 / 胎尖啸的连续变化层仍由 `AudioStreamGenerator` 实时合成，两者混合输出。

| 文件 | 时长 | 游戏内用途 | 来源文件 | 处理 |
| --- | --- | --- | --- | --- |
| `blinker_tick.wav` | 0.19 s | 转向灯「嘀」（高） | `（转向灯）turn-signal-switch.wav` 0.596–0.786 s | 4 ms 淡入 / 20 ms 淡出，峰值归一 0.86，播放 -4 dB |
| `blinker_tock.wav` | 0.15 s | 转向灯「嗒」（低） | 同上 0.320–0.472 s | 4 ms 淡入 / 20 ms 淡出，峰值归一 0.86，播放 -4 dB |
| `turbo_spool.wav` | 1.74 s 循环 | 涡轮增压哨音（增压越高越响、越尖；低沉圆润，主峰约 1.0–1.2 kHz） | `（涡轮增压）Turbo-Boost-Acceleration.wav` 起压段 1.80–3.00 s | 250 Hz 高通 + 2.6 kHz 二阶低通 ×2 → 0.15 s 交叉淡化循环 → 整体降调 1.45×（重采样到 44.1k）→ 循环高通 175 Hz / 低通 2.4 kHz → 叠 0.32× 周期连续气流嘶声（500–2200 Hz）→ 峰值 0.86；导入 `edit/loop_mode=2` |
| `bov_whoosh.wav` | 1.36 s | 收油泄压「咻」（游戏内音高 1.18–1.54×） | `（快速驶过2）Car-Passing-By-Whoosh.wav` 0.38–1.74 s | 20 ms 淡入 / 300 ms 淡出，峰值 0.92 |
| `tire_skid.wav` | 0.95 s 循环 | 漂移 / 手刹抱死胎响循环 | `（漂移）Tire-Skid-1.wav` 0.80–1.95 s | 0.14 s 交叉淡化循环 → 峰值 0.80；导入 `edit/loop_mode=2` |
| `handbrake.wav` | 0.53 s | 拉手刹机械声（一次性） | `（手刹）Handbrake.wav` 0.33–0.86 s | 5 ms 淡入 / 40 ms 淡出，峰值 0.89，播放 -5 dB |
| `gear_shift.wav` | 0.45 s | 换挡机械声（一次性） | `（换挡）Gear-Shift.wav` 0.07–0.52 s | 4 ms 淡入 / 50 ms 淡出，峰值 0.90，播放 -8 dB |

说明：

- 原文件为 48 kHz / 96 kHz 立体声 24-bit 或 32-bit float，已混成单声道并用线性插值重采样到 44.1 kHz。
- 循环文件的首尾接缝：尾部 0.15 s（胎响 0.14 s）等增益交叉淡入循环起点之前的原素材，接缝两侧是原波形相邻采样；`turbo_spool.wav` 在降调后做了循环滤波（先预热 0.4 s 尾巴再截取）并叠加频域随机相位噪声（长度 = 循环长度，天然周期），接缝处样本差不超过普通相邻样本差的 p99。
- `turbo_spool.wav` 初版（v1.3.0）用 6–10 s 稳态段、主峰 2.1 kHz 且游戏内抬到 1.42×，听感偏尖；v1.3.1 换成起压段并降调 1.45×，2 kHz 以上能量 < 2%。
- **许可**：TopsTip 页面标注 CC BY-NC-SA（非商业），且素材原始出处不明；本目录采样沿用该限制，非商用可直接玩，商用请替换为自有授权音频（保持文件名即可，`.wav.import` 里的循环 / 压缩设置会继续生效）。
- 想换成别的素材：`ffmpeg` 裁切 → `-ac 1 -ar 44100 -sample-rate 44100 -c:a pcm_s16le` 输出同名 WAV，重新 `godot --headless --path . --import` 即可。

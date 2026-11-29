# VIVID 一键恢复脚本 / one-command recovery

VIVID（https://github.com/yuwenhan07/VIVID）是一个"视觉+音频证据"视频编辑技能，供 Claude Code 等
编码 agent 调用。它安装到 `~/.claude/skills/vivid/` 和 `~/.local/share/vivid/venv/`。

**为什么需要这个脚本**：云端 session 跑在临时容器里，容器回收后上述目录会被清空，所以 VIVID
**不会跨 session 保留**。仓库（git）是唯一能跨 session 保留的地方，因此把一键安装脚本放进仓库，
任何新 session 都能用一条命令恢复。

## 用法

```bash
bash tools/vivid-bootstrap/install-vivid.sh
```

脚本会：
1. 检查 Python ≥3.11、ffmpeg、ffprobe；
2. 克隆/更新 VIVID 源码到 `~/.local/share/vivid/src`；
3. 运行官方安装器 `skills/install.sh claude`（建 venv + 拷贝 SKILL.md）；
4. 运行 `vivid doctor` 自检，`ok=true` 才算成功。

可选环境变量：`VIVID_REPO`、`VIVID_REF`（锁定分支/commit）、`VIVID_AGENT`（claude|codex）、`VIVID_SRC`。

## 重要约束

- **不使用付费 API**：媒体检测 / 剪辑 / 校验工具（`vivid tool ... inspect|edit|verify`）无需 OpenRouter
  密钥。只有托管模式 `vivid worker` 才需要密钥——本脚本和技能用法都**不使用**它。
- 装完后让 `vivid` 直接可用：`export PATH="$HOME/.local/share/vivid/venv/bin:$PATH"`。
- 新 session 里技能通常会自动被识别为 `/vivid`；若没有，重启 session 即可。

## 基本编辑流程（无需密钥）

```bash
VV="$HOME/.local/share/vivid/venv/bin/vivid"; WS=/path/to/workspace   # 内含 materials/ 与 output/
"$VV" tool --workspace "$WS" inspect --arguments '{"path":"materials/source.mp4","mode":"overview","max_frames":9}'
"$VV" tool --workspace "$WS" edit    --arguments '{"action":"render","segments":[{"source":"materials/source.mp4","source_range":[3,9]}],"audio":true,"output":"output/final.mp4"}'
# edit 返回 job_id；用 action=status 轮询到 completed
"$VV" tool --workspace "$WS" verify  --arguments '{"path":"output/final.mp4","expected_duration":6.0,"expected_audio":true}'
```

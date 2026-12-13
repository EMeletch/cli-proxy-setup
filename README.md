# CLI & 常用工具局部代理一键配置 (`proxy-setup`)

本分支仅包含 Windows（Git Bash / PowerShell）下的局部代理自动化配置脚本，用于在新设备上快速打通 **Codex、Antigravity (`agy`)、GitHub 和 Google Chrome** 的代理，同时保持 `pip`、国内 Git 源和系统全局直连不受影响。

默认代理地址：`127.0.0.1:7897`（Clash Verge）。

## 给 AI 代理（Codex / Antigravity）的执行指令

如果你是 Codex 或 Antigravity，且用户要求你根据本仓库配置代理，请严格按顺序执行：
1. 确认用户是否指定了非默认端口（默认 `7897`）。
2. 在当前目录运行配置脚本（加 `--no-pause` 防止阻塞）：
   ```bash
   ./setup_proxy.sh 7897 --no-pause
   ```
3. 执行完成后进行两项只读验收并向用户汇报结果：
   - 运行 `git config --global --get http.https://github.com.proxy`，确认输出为 `http://127.0.0.1:7897`。
   - 运行 `agy -p "请只读回复OK，不要调用任何工具" --output-format json`，确认返回 `"status":"SUCCESS"`。

## 包含的 5 项自动配置（幂等，可重复运行）

1. **Git Bash (`~/.bashrc`)**：为 `codex` 和 `agy` 绑定局部代理 `alias`，不污染全局环境变量。
2. **PowerShell (`$PROFILE`)**：通过包装函数实现 `codex` / `agy` 运行时临时注入代理，退出后自动恢复。
3. **Codex 沙箱联网 (`~/.codex/config.toml`)**：开启 `[sandbox_workspace_write]` 下的 `network_access = true`。
4. **GitHub 专属代理 (`git config --global`)**：仅对 `https://github.com` 生效，不影响 Gitee 或其他内网仓库。
5. **Google Chrome 快捷方式**：自动为桌面 Chrome 快捷方式追加 `--proxy-server="http://127.0.0.1:7897"`（无需开启系统代理或 TUN 模式）。

## 手动一键拉取与运行

```bash
HTTPS_PROXY="[http://127.0.0.1:7897](http://127.0.0.1:7897)" git clone --single-branch -b proxy-setup --depth 1 [https://github.com/EMeletch/phd_scouting.git](https://github.com/EMeletch/phd_scouting.git) cli-proxy-setup
cd cli-proxy-setup
./setup_proxy.sh
```

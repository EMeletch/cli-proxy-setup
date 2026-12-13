# cli-proxy-setup

一键为 Windows 下的 **Git Bash / PowerShell CLI 工具**、**Git (仅 GitHub)** 以及 **Chrome / Antigravity 桌面端** 配置局部代理（默认端口 `7897`），无需开启全局系统代理或虚拟网卡（TUN），不干扰 `pip` 等国内直连工具。

## 功能清单

1. **Git Bash (`~/.bashrc`)**：为 `codex`、`agy` 添加局部代理 `alias`。
2. **PowerShell (`$PROFILE`)**：注入 `Invoke-WithCliProxy` 函数包装器，执行完自动还原进程环境变量。
3. **Codex 沙箱 (`~/.codex/config.toml`)**：自动开启 `[sandbox_workspace_write]` 下的 `network_access = true`。
4. **Git 专属代理**：仅对 `[https://github.com](https://github.com)` 启用代理，不影响 Gitee 或内网仓库。
5. **桌面端快捷方式**：
   - **Chrome**：自动追加 `--proxy-server="[http://127.0.0.1](http://127.0.0.1):<PORT>"`。
   - **Antigravity**：在 `~/.cli-proxy/launch_antigravity.vbs` 生成无黑框启动器，为界面及后台子进程注入进程级代理环境变量，彻底摆脱虚拟网卡模式。

## 快速使用

在 **Git Bash** 中运行：

```bash
git clone https://github.com/EMeletch/cli-proxy-setup.git
cd cli-proxy-setup
./setup_proxy.sh
```

### 自定义端口与静默模式

```bash
# 指定代理端口（例如 7890）
./setup_proxy.sh 7890

# 指定端口且执行完不暂停（适合自动化更新）
./setup_proxy.sh 7897 --no-pause
```

## 更新配置

```bash
cd cli-proxy-setup
git pull origin main
./setup_proxy.sh 7897 --no-pause
```

> **提示**：更新桌面端配置后，需彻底退出 Chrome / Antigravity（包括右下角托盘后台进程），再通过桌面或开始菜单快捷方式重新打开生效。

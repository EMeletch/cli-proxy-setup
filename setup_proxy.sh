#!/usr/bin/env bash
set -euo pipefail

# 默认端口 7897，也可通过第一个参数自定义，例如：./setup_proxy.sh 7890
PORT="${1:-7897}"
NO_PAUSE="${2:-}"

echo "=========================================="
echo " 开始配置 CLI & 常用工具局部代理"
echo " 目标代理端口: 127.0.0.1:${PORT}"
echo "=========================================="

# 1. 配置 Git Bash (~/.bashrc & ~/.bash_profile)
echo "[1/5] 正在配置 Git Bash..."
touch ~/.bashrc ~/.bash_profile
sed -i '/# >>> cli-proxy-setup >>>/,/# <<< cli-proxy-setup <<</d' ~/.bashrc

cat << EOF >> ~/.bashrc
# >>> cli-proxy-setup >>>
export PATH="\$PATH:\$APPDATA/npm"
alias codex='HTTP_PROXY="http://127.0.0.1:${PORT}" HTTPS_PROXY="http://127.0.0.1:${PORT}" ALL_PROXY="socks5://127.0.0.1:${PORT}" http_proxy="http://127.0.0.1:${PORT}" https_proxy="http://127.0.0.1:${PORT}" all_proxy="socks5://127.0.0.1:${PORT}" codex'
alias agy='HTTP_PROXY="http://127.0.0.1:${PORT}" HTTPS_PROXY="http://127.0.0.1:${PORT}" ALL_PROXY="socks5://127.0.0.1:${PORT}" http_proxy="http://127.0.0.1:${PORT}" https_proxy="http://127.0.0.1:${PORT}" all_proxy="socks5://127.0.0.1:${PORT}" agy'
# <<< cli-proxy-setup <<<
EOF

grep -q 'source ~/.bashrc' ~/.bash_profile 2>/dev/null || echo 'if [ -f ~/.bashrc ]; then source ~/.bashrc; fi' >> ~/.bash_profile
echo "      Git Bash 配置完成。"

# 2. 配置 Windows PowerShell ($PROFILE)
echo "[2/5] 正在配置 Windows PowerShell..."
if command -v powershell.exe >/dev/null 2>&1; then
  CLI_PROXY_PORT="$PORT" powershell.exe -NoProfile -ExecutionPolicy Bypass -Command - << 'PS_EOF'
$port = $env:CLI_PROXY_PORT
if (!(Test-Path -Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force | Out-Null
}
$content = Get-Content -Path $PROFILE -Raw -ErrorAction SilentlyContinue
if ($null -eq $content) { $content = "" }
$content = $content -replace '(?s)# >>> cli-proxy-setup >>>.*?# <<< cli-proxy-setup <<<\r?\n?', ''

$block = @"
# >>> cli-proxy-setup >>>
function Invoke-WithCliProxy {
    param([string]`$CmdName, [Parameter(ValueFromRemainingArguments=`$true)]`$CmdArgs)
    `$vars = @('HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy')
    `$backup = @{}
    foreach (`$v in `$vars) { `$backup[`$v] = [Environment]::GetEnvironmentVariable(`$v, 'Process') }
    try {
        `$env:HTTP_PROXY  = 'http://127.0.0.1:$port'
        `$env:HTTPS_PROXY = 'http://127.0.0.1:$port'
        `$env:ALL_PROXY   = 'socks5://127.0.0.1:$port'
        `$env:http_proxy  = `$env:HTTP_PROXY
        `$env:https_proxy = `$env:HTTPS_PROXY
        `$env:all_proxy   = `$env:ALL_PROXY
        `$exe = (Get-Command `$CmdName -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
        & `$exe @CmdArgs
    } finally {
        foreach (`$v in `$vars) { [Environment]::SetEnvironmentVariable(`$v, `$backup[`$v], 'Process') }
    }
}
function codex { Invoke-WithCliProxy 'codex' @args }
function agy   { Invoke-WithCliProxy 'agy'   @args }
# <<< cli-proxy-setup <<<
"@

Set-Content -Path $PROFILE -Value ($content.TrimEnd() + "`r`n`r`n" + $block + "`r`n") -Encoding UTF8
PS_EOF
  echo "      PowerShell 配置完成。"
else
  echo "      未检测到 powershell.exe，已跳过。"
fi

# 3. 开启 Codex 沙箱联网权限 (~/.codex/config.toml)
echo "[3/5] 正在配置 ~/.codex/config.toml..."
mkdir -p ~/.codex
CODEX_CFG="$HOME/.codex/config.toml"
touch "$CODEX_CFG"

if grep -Eq '^[[:space:]]*network_access[[:space:]]*=[[:space:]]*true' "$CODEX_CFG"; then
  echo "      已开启 network_access = true，无需重复修改。"
elif grep -Eq '^\[sandbox_workspace_write\]' "$CODEX_CFG"; then
  sed -i '/^\[sandbox_workspace_write\]/a network_access = true' "$CODEX_CFG"
  echo "      已在现有 [sandbox_workspace_write] 下添加 network_access = true。"
else
  printf '\n[sandbox_workspace_write]\nnetwork_access = true\n' >> "$CODEX_CFG"
  echo "      已追加 [sandbox_workspace_write] 联网配置。"
fi

# 4. 配置 Git 仅对 GitHub 走代理
echo "[4/5] 正在配置 Git (仅 GitHub 走代理)..."
git config --global http.https://github.com.proxy "http://127.0.0.1:${PORT}"
git config --global https.https://github.com.proxy "http://127.0.0.1:${PORT}"
echo "      GitHub 专属代理配置完成。"

# 5. 配置 Chrome / Antigravity / Codex 桌面端快捷方式默认走代理
echo "[5/5] 正在配置 Chrome / Antigravity / Codex 桌面端快捷方式代理..."
if command -v powershell.exe >/dev/null 2>&1; then
  CLI_PROXY_PORT="$PORT" powershell.exe -NoProfile -ExecutionPolicy Bypass -Command - << 'APPS_EOF' || true
$port = $env:CLI_PROXY_PORT
$flag = "--proxy-server=`"http://127.0.0.1:$port`""
$shell = New-Object -ComObject WScript.Shell
$searchDirs = @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('CommonDesktopDirectory'),
    [Environment]::GetFolderPath('Programs'),
    [Environment]::GetFolderPath('CommonPrograms'),
    (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar')
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -Unique

$updated = 0
foreach ($dir in $searchDirs) {
    Get-ChildItem -Path $dir -Filter "*.lnk" -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
        try {
            $lnk = $shell.CreateShortcut($_.FullName)
            if ($lnk.TargetPath -match '(chrome|antigravity|codex|chatgpt)\.exe$') {
                $args = ($lnk.Arguments -replace '--proxy-server=("[^"]*"|\S+)', '').Trim()
                $lnk.Arguments = if ($args) { "$args $flag" } else { $flag }
                $lnk.Save()
                Write-Host "      已更新: $($_.Name)"
                $updated++
            }
        } catch {
            Write-Host "      跳过无权限修改的快捷方式: $($_.FullName)"
        }
    }
}
if ($updated -gt 0) {
    Write-Host "      共更新 $updated 个桌面端快捷方式（彻底退出对应软件后重启生效）。"
} else {
    Write-Host "      未找到可修改的 Chrome/Antigravity/Codex 快捷方式，已跳过。"
}
APPS_EOF
fi

echo "=========================================="
echo " 全部配置完成！请重新打开终端和对应桌面端软件。"
echo "=========================================="

if [ "$NO_PAUSE" != "--no-pause" ]; then
  read -r -p "按回车键退出..."
fi

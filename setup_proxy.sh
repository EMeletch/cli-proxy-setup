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
  TMP_PS_PROFILE=$(mktemp /tmp/cli_proxy_profile_XXXXXX.ps1)
  cat << 'PS_EOF' > "$TMP_PS_PROFILE"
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
  CLI_PROXY_PORT="$PORT" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$TMP_PS_PROFILE")"
  rm -f "$TMP_PS_PROFILE"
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

# 5. 配置 Chrome & Antigravity 桌面端快捷方式代理
echo "[5/5] 正在配置 Chrome / Antigravity 桌面端快捷方式代理..."
if command -v powershell.exe >/dev/null 2>&1; then
  TMP_PS_APPS=$(mktemp /tmp/cli_proxy_apps_XXXXXX.ps1)
  cat << 'APPS_EOF' > "$TMP_PS_APPS"
$port = $env:CLI_PROXY_PORT
$flag = "--proxy-server=`"http://127.0.0.1:$port`""
$shell = New-Object -ComObject WScript.Shell
$launcherDir = Join-Path $env:USERPROFILE '.cli-proxy'
if (!(Test-Path $launcherDir)) { New-Item -ItemType Directory -Path $launcherDir -Force | Out-Null }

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
            if ($lnk.TargetPath -match 'chrome\.exe$') {
                $args = ($lnk.Arguments -replace '--proxy-server=("[^"]*"|\S+)', '').Trim()
                $lnk.Arguments = if ($args) { "$args $flag" } else { $flag }
                $lnk.Save()
                Write-Host "      Updated Chrome: $($_.Name)"
                $updated++
            }
            elseif ($lnk.TargetPath -match 'antigravity\.exe$' -or ($lnk.TargetPath -match 'wscript\.exe$' -and $lnk.Arguments -match 'launch_antigravity\.vbs')) {
                $vbsPath = Join-Path $launcherDir 'launch_antigravity.vbs'
                $exePath = if ($lnk.TargetPath -match 'antigravity\.exe$') { $lnk.TargetPath } else { ($lnk.IconLocation -split ',')[0] }
                if ($exePath -and (Test-Path $exePath)) {
                    $vbs = @"
Set sh = CreateObject("WScript.Shell")
Set env = sh.Environment("Process")
env("HTTP_PROXY") = "http://127.0.0.1:$port"
env("HTTPS_PROXY") = "http://127.0.0.1:$port"
env("ALL_PROXY") = "socks5://127.0.0.1:$port"
env("http_proxy") = "http://127.0.0.1:$port"
env("https_proxy") = "http://127.0.0.1:$port"
env("all_proxy") = "socks5://127.0.0.1:$port"
sh.Run """$exePath"" --proxy-server=http://127.0.0.1:$port", 1, False
"@
                    Set-Content -Path $vbsPath -Value $vbs -Encoding ASCII
                    $lnk.TargetPath = "$env:WINDIR\System32\wscript.exe"
                    $lnk.Arguments = "`"$vbsPath`""
                    $lnk.WorkingDirectory = Split-Path $exePath -Parent
                    $lnk.IconLocation = "$exePath,0"
                    $lnk.Save()
                    Write-Host "      Updated Antigravity (env-proxy): $($_.Name)"
                    $updated++
                }
            }
        } catch {
            Write-Host "      Skipped read-only shortcut: $($_.FullName)"
        }
    }
}
if ($updated -gt 0) {
    Write-Host "      Updated $updated desktop shortcut(s) (restart apps to take effect)."
} else {
    Write-Host "      No Chrome/Antigravity shortcuts found, skipped."
}
APPS_EOF
  CLI_PROXY_PORT="$PORT" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$TMP_PS_APPS")"
  rm -f "$TMP_PS_APPS"
fi

echo "=========================================="
echo " 全部配置完成！请重新打开终端和对应桌面端软件。"
echo "=========================================="

if [ "$NO_PAUSE" != "--no-pause" ]; then
  read -r -p "按回车键退出..."
fi

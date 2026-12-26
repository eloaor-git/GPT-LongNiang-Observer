param([switch]$Open)
$ErrorActionPreference='Stop'
# SessionStart ends quickly. Windows PowerShell starts the supervisor with its
# own hidden window, independent of the hook's pipes and the MCP connection.
function Read-ObserverFile([string]$Path) {
  try{return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json}catch{return $null}
}
function Test-ObserverRunning {
  $status=Read-ObserverFile (Join-Path $dataDir 'supervisor-status.json')
  return $status -and $status.pluginConfig-eq $configPath -and
    ([DateTime]::UtcNow-([DateTime]$status.at).ToUniversalTime()).TotalSeconds-lt 12 -and
    (Get-Process -Id ([int]$status.pid) -ErrorAction SilentlyContinue)
}

[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$node=(Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if(!$node){throw '请安装 Node.js 20 或更高版本并重启 Codex。'}
$configPath=& $node (Join-Path $PSScriptRoot 'plugin-runtime.mjs') --config-path
if($LASTEXITCODE-ne 0 -or !$configPath){throw '白龙观察窗无法初始化。请检查 Node.js 和 Codex。'}
if($configPath-eq 'zip'){
  if($Open){Write-Output 'ZIP 模式。请使用原安装目录里的「打开白龙观察窗.cmd」。'}
  return
}
$config=Read-ObserverFile $configPath
if(!$config -or $config.appDir-ine (Split-Path $PSScriptRoot -Parent)){throw '白龙观察窗安装位置不匹配。'}
$dataDir=$config.dataDir
if($Open){Remove-Item -LiteralPath (Join-Path $dataDir 'supervisor-pause.json') -ErrorAction SilentlyContinue}
if(!(Test-ObserverRunning)){
  $arguments=@('-NoLogo','-NoProfile','-NonInteractive','-ExecutionPolicy','Bypass','-WindowStyle','Hidden',
    '-File',('"'+(Join-Path $PSScriptRoot 'supervisor.ps1')+'"'),'-PluginConfig',('"'+$configPath+'"'))
  Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $arguments -WorkingDirectory $dataDir -WindowStyle Hidden
}
if(!$Open){return}
$deadline=[DateTime]::UtcNow.AddSeconds(18)
do{
  $presence=Read-ObserverFile (Join-Path $dataDir 'presence.json')
  if($presence.visible -and [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()-[long]$presence.at-lt 5000 -and
     (Test-ObserverRunning) -and (Get-Process -Id ([int]$presence.pid) -ErrorAction SilentlyContinue)){
    Write-Output '白龙观察窗已显示。'
    return
  }
  Start-Sleep -Milliseconds 400
}while([DateTime]::UtcNow-lt $deadline)
throw '尚未确认挂件显示。请检查插件是否启用，并将 Codex 桌面主窗口切到前台。'

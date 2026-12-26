param([switch]$CheckOnly,[string]$UpdateToken)
$ErrorActionPreference='Stop'
$appDir=$PSScriptRoot
. (Join-Path $appDir 'runtime\supervisor-task.ps1')
. (Join-Path $appDir 'runtime\update-common.ps1')
. (Join-Path $appDir 'runtime\install-preflight.ps1')
$config=Get-WidgetInstallPreflight -SourceDir $appDir -AppDir $appDir
if($CheckOnly){@{ok=$true;appDir=$appDir;codex=$config.codexPath;startupShortcut=$config.startupShortcut}|ConvertTo-Json;return}
$lock=Enter-WidgetUpdateLock -Token $UpdateToken
try {
  $journal=Read-WidgetUpdateJson (Join-Path (Get-WidgetUpdateAgentDir) 'update-transaction.json')
  if(!$UpdateToken -and $journal -and $journal.phase-notin @('committed','rolled-back')){throw 'Recover the unfinished update before installing.'}
  $config=Get-WidgetInstallPreflight -SourceDir $appDir -AppDir $appDir
  $null=New-Item -ItemType Directory -Path $config.dataDir -Force
  Stop-WidgetSupervisorTask -AppDir $appDir -Configuration $config
  Stop-WidgetGui -AppDir $appDir -DataDir $config.dataDir
  Install-WidgetUpdateAgent $appDir $config.dataDir
  Write-WidgetSupervisorJson (Join-Path $appDir 'installation.json') $config
  Write-WidgetSupervisorJson (Join-Path $appDir '.mcp.json') @{mcpServers=@{'gpt-longniang-observer'=@{command=$config.nodePath;args=@((Join-Path $appDir 'runtime\mcp.mjs'))}}}
  & $config.codexPath plugin marketplace add $config.marketplaceRoot --json
  if($LASTEXITCODE-ne 0){throw 'Codex rejected the local marketplace.'}
  & $config.codexPath plugin add 'gpt-longniang-observer@gpt-longniang-local' --json
  if($LASTEXITCODE-ne 0){throw 'Codex rejected the GPT LongNiang plugin.'}
  Assert-WidgetPluginRegistration $config.codexPath $config.version
  $link=(New-Object -ComObject WScript.Shell).CreateShortcut($config.startupShortcut)
  # Startup is an independent fallback if the scheduled action cannot run.
  $link.TargetPath=Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $link.Arguments=Get-WidgetAgentPowerShellArguments $config.updateAgent
  $link.WorkingDirectory=Join-Path $env:WINDIR 'System32'
  $link.WindowStyle=7
  $link.Description='GPT LongNiang: Codex subscription quota widget'
  $link.Save()
  $task=Register-WidgetSupervisorTask -AppDir $appDir
  Write-Output ('GPT-LongNiang-Observer '+$config.version+' registered. Supervisor launch requested.')
} finally {Exit-WidgetUpdateLock $lock}

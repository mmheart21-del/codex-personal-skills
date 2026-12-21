param([switch]$Setup,[switch]$Watch)
$ErrorActionPreference='Stop'
$base=Join-Path $env:LOCALAPPDATA 'CodexPersonalSkills'
$url='https://github.com/mmheart21-del/codex-personal-skills.git'
$repo=Join-Path $base 'repo'
$state=Join-Path $base 'state.json'
if($Watch){
 $mutex=New-Object Threading.Mutex($false,'Local\CodexPersonalSkillsSync')
 if(!$mutex.WaitOne(0)){exit}
 try{
  while($true){
   & powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$base\Sync.ps1"
   Start-Sleep -Seconds 3600
  }
 }finally{$mutex.ReleaseMutex()}
}
New-Item -ItemType Directory -Force -Path $base | Out-Null
if(!$Setup){$env:GIT_TERMINAL_PROMPT='0';$env:GCM_INTERACTIVE='never'}
function Invoke-SkillGit {
 $result=& git -c core.autocrlf=false -c core.quotepath=false @args
 if($LASTEXITCODE){throw "Git failed: $($args[0])"}
 $result
}
function Get-Digest($file){
 if(Test-Path -LiteralPath $file -PathType Leaf){(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash}
}
function Copy-SkillFile($from,$to){
 [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to)) | Out-Null
 [IO.File]::Copy($from,$to,$true)
}
try {
 $handle=[IO.File]::Open("$base\sync.lock",'OpenOrCreate','ReadWrite','None')
 if(!(Test-Path "$repo\.git")){
  if(!$Setup){throw 'Run Restore.cmd first'}
  Invoke-SkillGit clone --branch main $url $repo
 }
 Set-Location $repo
 if((Invoke-SkillGit remote get-url origin) -ne $url){throw 'Unexpected remote'}
 if(Invoke-SkillGit status --porcelain){throw 'Inspect unsaved changes in sync repo'}
 Invoke-SkillGit pull --ff-only origin main
 $old=@{}
 if(Test-Path $state){(Get-Content $state -Raw -Encoding UTF8 | ConvertFrom-Json).PSObject.Properties | ForEach-Object {$old[$_.Name]=$_.Value}}
 $next=@{}
 $writes=@()
 $conflicts=@()
 $uploads=@()
 foreach($path in (Invoke-SkillGit ls-files -- payload/)){
  if($path -notmatch '^payload/(\.codex|\.agents)/skills/[^.][^:]*$' -or $path -match '(^|/)\.\.?/|\\'){throw "Invalid path $path"}
  $local=Join-Path $env:USERPROFILE $path.Substring(8)
  $remote=Join-Path $repo $path
  $a=Get-Digest $local
  $b=Get-Digest $remote
  if(!$b){throw "Missing $path"}
  if($a -eq $b){$next[$path]=$b;continue}
  if(!$a -or $a -eq $old[$path]){$writes+=,@($remote,$local,$a,$b);$next[$path]=$b;continue}
  if($b -eq $old[$path] -and !([IO.File]::ReadAllText($local) -match 'github_pat_|gh[pousr]_[A-Za-z0-9]{30}|sk-[a-zA-Z0-9_-]{25}|BEGIN [A-Z ]*PRIVATE KEY|(?i)(password|api_key|token)\s*[:=]\s*["''][^"'']{8,}')){
   $uploads+=,@($local,$remote,$a);$next[$path]=$a
  }else{$conflicts+=$path;$next[$path]=$old[$path]}
 }
 foreach($u in $uploads){
  if((Get-Digest $u[0]) -ne $u[2]){throw 'Local file changed during sync'}
  Copy-SkillFile $u[0] $u[1]
 }
 if($uploads.Count){
  Invoke-SkillGit add -u -- payload/
  if(Invoke-SkillGit diff --cached --name-only){Invoke-SkillGit -c user.name=SkillSync -c user.email=254357422+mmheart21-del@users.noreply.github.com commit -m 'Sync edited personal skills'}
 }
 if((Invoke-SkillGit rev-parse HEAD) -ne (Invoke-SkillGit rev-parse origin/main)){Invoke-SkillGit push origin main}
 foreach($w in $writes){
  if((Get-Digest $w[1]) -ne $w[2]){throw 'Local file changed during sync'}
  Copy-SkillFile $w[0] $w[1]
  if((Get-Digest $w[1]) -ne $w[3]){throw 'Restore verification failed'}
 }
 $next | ConvertTo-Json | Set-Content "$state.tmp" -Encoding UTF8
 Move-Item -Force "$state.tmp" $state
 $report="$(Get-Date -Format s) files=$($next.Count) restored=$($writes.Count) uploaded=$($uploads.Count) conflicts=$($conflicts.Count)"
 @($report)+$conflicts | Set-Content "$base\status.txt" -Encoding UTF8
 Write-Output $report
 if($Setup){
  Copy-SkillFile $PSCommandPath "$base\Sync.ps1"
  $action=New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "'+$base+'\Sync.ps1"')
  $user=[Security.Principal.WindowsIdentity]::GetCurrent().Name
  $triggers=@((New-ScheduledTaskTrigger -AtLogOn -User $user),(New-ScheduledTaskTrigger -Once -At (Get-Date).AddHours(1) -RepetitionInterval (New-TimeSpan -Hours 1)))
  $settings=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
  try {
   Register-ScheduledTask -TaskName 'CodexPersonalSkillsSync' -Action $action -Trigger $triggers -Settings $settings -User $user -RunLevel Limited -Force | Out-Null
  }catch{
   $startup=[Environment]::GetFolderPath('Startup')
   $shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut("$startup\CodexPersonalSkillsSync.lnk")
   $shortcut.TargetPath="$PSHOME\powershell.exe"
   $shortcut.Arguments=$action.Arguments+' -Watch'
   $shortcut.WindowStyle=7
   $shortcut.Save()
   Write-Output "Startup sync enabled: $startup"
   $handle.Dispose()
   Start-Process -WindowStyle Hidden -FilePath $shortcut.TargetPath -ArgumentList $shortcut.Arguments
  }
 }
 if($conflicts.Count){Write-Warning "Review $base\status.txt before resolving differing files";exit 2}
}catch{
 "$(Get-Date -Format s) $($_.Exception.Message)" | Add-Content "$base\status.txt" -Encoding UTF8
 throw
}finally{if($handle){$handle.Dispose()}}

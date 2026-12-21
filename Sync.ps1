param([switch]$Setup,[switch]$Watch)
$ErrorActionPreference='Stop'
$base=Join-Path $env:LOCALAPPDATA 'CodexPersonalSkills'
$url='https://github.com/mmheart21-del/codex-personal-skills.git'
$repo=Join-Path $base 'repo'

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
 Invoke-SkillGit fetch --no-tags origin '+refs/heads/main:refs/remotes/origin/main'
 $revision=Invoke-SkillGit rev-parse --verify origin/main
 $stage=Join-Path $base ([guid]::NewGuid().ToString())
 $zip="$stage.zip"
 try {
  Invoke-SkillGit archive --format=zip "--output=$zip" $revision -- payload/
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [IO.Compression.ZipFile]::ExtractToDirectory($zip,$stage)
  $count=0
  $restored=0
  foreach($entry in (Get-ChildItem -LiteralPath "$stage\payload" -Recurse -Force -File)){
   $relative=$entry.FullName.Substring($stage.Length+9)
   if($relative -notmatch '^\.(codex|agents)\\skills\\[^.\\][^\\]*\\' -or $relative -match '(^|\\)\.\.?\\|:'){throw "Invalid path $relative"}
   $local=Join-Path $env:USERPROFILE $relative
   $check=$local
   while($check -ne $env:USERPROFILE){
    if((Test-Path -LiteralPath $check) -and ((Get-Item -LiteralPath $check -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "Linked path $check"}
    $check=Split-Path -Parent $check
   }
   $digest=Get-Digest $entry.FullName
   if((Get-Digest $local) -ne $digest){
    Copy-SkillFile $entry.FullName $local
    if((Get-Digest $local) -ne $digest){throw "Verification failed: $relative"}
    $restored++
   }
   $count++
  }
  if(!$count){throw 'Empty payload'}
  $report="$(Get-Date -Format s) source=origin/main revision=$revision files=$count restored=$restored uploaded=0"
  $report | Set-Content "$base\status.txt" -Encoding UTF8
  Write-Output $report
 }finally{
  if(Test-Path -LiteralPath $zip){Remove-Item -LiteralPath $zip}
  if((Test-Path -LiteralPath $stage) -and ((Resolve-Path -LiteralPath $stage).Path -eq $stage) -and (Split-Path -Parent $stage) -eq $base -and (Split-Path -Leaf $stage) -match '^[0-9a-f-]{36}$'){Remove-Item -LiteralPath $stage -Force -Recurse}
 }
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

}catch{
 "$(Get-Date -Format s) $($_.Exception.Message)" | Add-Content "$base\status.txt" -Encoding UTF8
 throw
}finally{if($handle){$handle.Dispose()}}


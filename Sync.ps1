param([switch]$Setup,[switch]$Watch,[switch]$Menu)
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
if(!$Setup -and !$Menu){$env:GIT_TERMINAL_PROMPT='0';$env:GCM_INTERACTIVE='never'}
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
 $upload=$false
 if($Menu){
  Write-Host "技能同步  mmheart21-del/codex-personal-skills  main"
  Write-Host "1  用 GitHub 覆盖本地，补齐缺失文件并启用每小时下载"
  Write-Host "2  用本地覆盖 GitHub，仅上传双方已有且内容不同的文件"
  Write-Host "0  退出"
  $choice=Read-Host '请选择 1 或 2，直接回车退出'
  if($choice -notin '1','2'){return}
  $upload=$choice -eq '2'
  $Setup=!$upload
 }
 if(!(Test-Path "$repo\.git")){
  if(!$Setup -and !$Menu){throw 'Run Restore.cmd first'}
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
  $uploaded=0
  $changes=@()
  $missing=0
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
   $before=Get-Digest $local
   if($before -ne $digest){
    if($upload -and !$before){$missing++;continue}
    $changes+=[pscustomobject]@{local=$local;remote=$entry.FullName;path=('payload/'+$relative.Replace('\','/'));before=$before;digest=$digest}
   }
   $count++
  }
  if(!$count){throw 'Empty payload'}
  if($Menu){
   if($upload){Write-Host "本地缺失 $missing 个文件，保留 GitHub 上的版本。"}
   foreach($item in $changes){Write-Host $item.path}
   $target=if($upload){'GitHub main，其他电脑下次同步会下载这些改动'}else{'本地技能目录'}
   Write-Host "将写入 $($changes.Count) 个文件到 $target"
   if($changes.Count -and (Read-Host '输入 YES 确认，其他输入取消') -cne 'YES'){Write-Host '已取消';return}
  }
  if($upload -and $changes.Count){
   $previousIndex=$env:GIT_INDEX_FILE
   try{
    $env:GIT_INDEX_FILE="$stage\upload.index"
    Invoke-SkillGit read-tree $revision
    foreach($item in $changes){
     Copy-SkillFile $item.local $item.remote
     if((Get-Digest $item.remote) -ne $item.before){throw '文件已变化，请重新预览'}
     if([IO.File]::ReadAllText($item.remote) -match 'github_pat_|gh[pousr]_[A-Za-z0-9]{30}|sk-[a-zA-Z0-9_-]{25}|BEGIN [A-Z ]*PRIVATE KEY'){throw "疑似密钥，停止上传 $($item.path)"}
     $blob=Invoke-SkillGit hash-object -w --no-filters -- $item.remote
     $mode=((Invoke-SkillGit ls-tree $revision -- $item.path) -split ' ')[0]
     if($mode -notin '100644','100755'){throw 'Unexpected file type'}
     Invoke-SkillGit update-index --cacheinfo "$mode,$blob,$($item.path)"
    }
    $tree=Invoke-SkillGit write-tree
    $commit=Invoke-SkillGit -c user.name=SkillSync -c user.email=254357422+mmheart21-del@users.noreply.github.com commit-tree $tree -p $revision -m 'Publish selected local skill changes'
    Invoke-SkillGit push origin "${commit}:refs/heads/main"
    $revision=$commit
    $uploaded=$changes.Count
   }finally{$env:GIT_INDEX_FILE=$previousIndex}
  }elseif(!$upload){
   foreach($item in $changes){
    if((Get-Digest $item.local) -ne $item.before){throw '文件已变化，请重新预览'}
    Copy-SkillFile $item.remote $item.local
    if((Get-Digest $item.local) -ne $item.digest){throw "Verification failed: $($item.path)"}
    $restored++
   }
  }
  $report="$(Get-Date -Format s) revision=$revision files=$count restored=$restored uploaded=$uploaded"
  $report | Set-Content "$base\status.txt" -Encoding UTF8
  Write-Output $report
 }finally{
  if(Test-Path -LiteralPath $zip){Remove-Item -LiteralPath $zip}
  if((Test-Path -LiteralPath $stage) -and ((Resolve-Path -LiteralPath $stage).Path -eq $stage) -and (Split-Path -Parent $stage) -eq $base -and (Split-Path -Leaf $stage) -match '^[0-9a-f-]{36}$'){Remove-Item -LiteralPath $stage -Force -Recurse}
 }
 if($Setup){
  if($PSCommandPath -ne "$base\Sync.ps1"){Copy-SkillFile $PSCommandPath "$base\Sync.ps1"}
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


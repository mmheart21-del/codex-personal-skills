param([string]$Preview)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework
try{
[xml]$markup=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="技能同步 · Codex" Width="820" Height="640" MinWidth="710" MinHeight="535" WindowStartupLocation="CenterScreen" FontFamily="Microsoft YaHei UI" FontSize="14" Background="#F5F7FA" Foreground="#182738" UseLayoutRounding="True">
<Window.Resources>
<Style TargetType="Button">
<Setter Property="Padding" Value="20,11"/><Setter Property="Background" Value="#FFFFFF"/><Setter Property="Foreground" Value="#234054"/><Setter Property="BorderBrush" Value="#D2DCE5"/><Setter Property="Cursor" Value="Hand"/>
<Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
<Border x:Name="box" CornerRadius="8" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
<ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="box" Property="BorderBrush" Value="#32B9AE"/></Trigger><Trigger Property="IsPressed" Value="True"><Setter TargetName="box" Property="Opacity" Value=".72"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="box" Property="Opacity" Value=".48"/></Trigger></ControlTemplate.Triggers>
</ControlTemplate></Setter.Value></Setter></Style>
</Window.Resources>
<Grid><Grid.RowDefinitions><RowDefinition Height="88"/><RowDefinition Height="Auto"/><RowDefinition/><RowDefinition Height="80"/></Grid.RowDefinitions>
<Border Background="#11283A" Padding="28,0"><DockPanel VerticalAlignment="Center">
<Border DockPanel.Dock="Left" Background="#194655" CornerRadius="12" Width="48" Height="48" Margin="0,0,15,0"><Path Data="M 1,7 L 23,7 M 17,1 L 23,7 17,13 M 23,18 L 1,18 7,12 M 1,18 L 7,24" Stroke="#6FE6CB" StrokeThickness="2.5" StrokeLineJoin="Round" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
<TextBlock DockPanel.Dock="Right" Name="last" Foreground="#B4C9D6" FontSize="12" VerticalAlignment="Center"/>
<StackPanel><TextBlock Text="技能同步" Foreground="White" FontSize="23" FontWeight="SemiBold"/><TextBlock FontFamily="Segoe UI" Text="mmheart21-del / codex-personal-skills   ·   main" Foreground="#B4C9D6" Margin="0,3,0,0"/></StackPanel>
</DockPanel></Border>
<StackPanel Grid.Row="1"><DockPanel Margin="25,12,25,0">
<Button Name="connect" DockPanel.Dock="Right" Padding="13,6" FontSize="13" Content="重新检测"/>
<TextBlock Name="gitLabel" VerticalAlignment="Center" Foreground="#526678" Text="正在检测 Git"/>
<TextBlock Name="identity" Margin="22,0,0,0" VerticalAlignment="Center" FontWeight="SemiBold" Text="正在检测 GitHub"/>
<TextBlock Name="access" Foreground="#06746F" VerticalAlignment="Center" Margin="12,0,0,0"/>
</DockPanel><UniformGrid Columns="2" Margin="24,12,24,16">
<Button Name="down" Margin="0,0,7,0" Padding="12,14"><StackPanel><TextBlock Text="GitHub   →   本机" FontSize="19" FontWeight="SemiBold"/><TextBlock Margin="0,5,0,0" Text="恢复缺失文件，覆盖本地改动" FontSize="13"/></StackPanel></Button>
<Button Name="up" Margin="7,0,0,0" Padding="12,14"><StackPanel><TextBlock Text="本机   →   GitHub" FontSize="19" FontWeight="SemiBold"/><TextBlock Margin="0,5,0,0" Text="上传新技能和已修改的文件" FontSize="13"/></StackPanel></Button>
</UniformGrid><CheckBox Name="mirror" Margin="26,0,24,14" IsEnabled="False" VerticalContentAlignment="Center" Foreground="#A33620" Content="完全覆盖  ·  删除目标端独有的技能和配套文件（仅本次）"/></StackPanel>
<Border Grid.Row="2" Background="White" BorderBrush="#DBE3E9" BorderThickness="1" CornerRadius="10" Margin="24,0,24,0">
<Grid><Grid.RowDefinitions><RowDefinition Height="54"/><RowDefinition Height="3"/><RowDefinition/></Grid.RowDefinitions>
<DockPanel Margin="20,0" VerticalAlignment="Center"><TextBlock Name="stats" DockPanel.Dock="Right" Foreground="#06746F" VerticalAlignment="Center"/><TextBlock Name="heading" FontSize="16" FontWeight="SemiBold" Text="文件预览"/></DockPanel>
<ProgressBar Grid.Row="1" Name="progress" Visibility="Hidden" Foreground="#0C9184" IsIndeterminate="True"/>
<Grid Grid.Row="2">
<StackPanel Name="empty" VerticalAlignment="Center" HorizontalAlignment="Center">
<TextBlock Name="symbol" Text="&#xE721;" FontFamily="Segoe MDL2 Assets" FontSize="36" Foreground="#188379" HorizontalAlignment="Center"/>
<TextBlock Name="message" Text="先看看哪些文件会变化" HorizontalAlignment="Center" Margin="0,14,0,6" FontSize="17" FontWeight="SemiBold"/>
<TextBlock Name="detail" Text="点击「检查差异」查看清单，确认后才会写入。" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="570" Foreground="#536A7C"/>
</StackPanel>
<ListView Name="files" Visibility="Collapsed" BorderThickness="0" Margin="10,0,10,12" ScrollViewer.HorizontalScrollBarVisibility="Disabled" HorizontalContentAlignment="Stretch">
<ListView.ItemTemplate><DataTemplate><Border BorderBrush="#ECF0F3" BorderThickness="0,0,0,1" Padding="6,9"><DockPanel>
<TextBlock Text="{Binding Kind}" Width="60" FontWeight="SemiBold"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#087868"/><Style.Triggers><DataTrigger Binding="{Binding Kind}" Value="修改"><Setter Property="Foreground" Value="#A55310"/></DataTrigger><DataTrigger Binding="{Binding Kind}" Value="删除"><Setter Property="Foreground" Value="#B42924"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock>
<TextBlock Text="{Binding File}" ToolTip="{Binding File}" TextTrimming="CharacterEllipsis" FontFamily="Consolas, Microsoft YaHei UI" Foreground="#263F55"/>
</DockPanel></Border></DataTemplate></ListView.ItemTemplate></ListView>
</Grid></Grid></Border>
<DockPanel Grid.Row="3" Margin="24,0" VerticalAlignment="Center">
<Button DockPanel.Dock="Right" Name="go" Content="检查差异" MinWidth="136" Background="#08786F" BorderBrush="#08786F" Foreground="White" FontWeight="SemiBold"/>
<Button DockPanel.Dock="Right" Name="back" Margin="0,0,10,0" Content="关闭"/>
<TextBlock Name="hint" VerticalAlignment="Center" TextWrapping="Wrap" Foreground="#536A7C" FontSize="13" Margin="0,0,12,0"/>
</DockPanel></Grid></Window>
'@
$win=[Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($markup))
foreach($n in 'mirror','gitLabel','identity','access','connect','last','down','up','heading','stats','progress','empty','symbol','message','detail','files','go','back','hint'){Set-Variable $n $win.FindName($n)}
$sync=Join-Path $PSScriptRoot 'Sync.ps1'
$status=Join-Path $env:LOCALAPPDATA 'CodexPersonalSkills\status.txt'
if(Test-Path $status){$line=Get-Content $status -Tail 1 -Encoding UTF8;if($line -match '^(.{16}).*uploaded='){$last.Text='上次同步   '+$matches[1].Replace('T',' ')}}
function Select-Direction($send){
 $script:send=$send
 $down.Background='White';$up.Background='White';$down.BorderBrush=$up.BorderBrush='#D2DCE5'
 $active=if($send){$up}else{$down}
 $active.Background='#DEF5EE';$active.BorderBrush='#098579'
 $hint.Text=if($send){'上传内容将公开。首次写入可能需要 GitHub 授权。'}else{'恢复后启用每小时下载，保留本机独有文件。'}
 $heading.Text=if($send){'待上传到 GitHub'}else{'待写入本机'}
}
function Show-Info($icon,$title,$body){
 $files.Visibility='Collapsed';$empty.Visibility='Visible'
 $symbol.Text=[char]$icon;$message.Text=$title;$detail.Text=$body
}
Select-Direction $false
$checkAccount={
 param($p,$login,$install)
 $ErrorActionPreference='Stop'
 function Find-Git {
  $paths=@("$env:ProgramFiles\Git\cmd\git.exe","$env:LOCALAPPDATA\Programs\Git\cmd\git.exe")+@((Get-Command git.exe -ErrorAction SilentlyContinue).Source)
  foreach($path in $paths){if($path -and (Test-Path -LiteralPath $path -PathType Leaf)){return $path}}
 }
 try{
  $git=Find-Git
  if(!$git -and $install){
   $p.Stage='正在安装 Git for Windows，请允许 Windows 安装提示。'
   $winget=Get-Command winget.exe -ErrorAction SilentlyContinue
   if(!$winget){$p.Manual=$true;throw '未找到 Windows 程序包管理器。请从 Git 官网安装，再重新检测。'}
   $proc=Start-Process -FilePath $winget.Source -ArgumentList 'install --id Git.Git --exact --source winget --silent --disable-interactivity --accept-source-agreements --accept-package-agreements' -WindowStyle Hidden -Wait -PassThru
   $git=Find-Git
   if(!$git){$p.Manual=$true;throw "Git 安装未完成（$($proc.ExitCode)）。请从官网安装后重试。"}
  }
  if(!$git){throw '未找到 Git'}
  $version=& $git --version
  if($LASTEXITCODE){throw 'Git 无法启动，请修复安装。'}
  $p.Version=($version -replace 'git version ','Git ' -replace '\.windows\.\d+','')
  $p.GitPath=$git
  $env:Path=(Split-Path $git -Parent)+';'+$env:Path
  $ErrorActionPreference='Continue'
  $accounts=@(& $git credential-manager github list --no-ui 2>$null | Where-Object {$_ -match '^[a-zA-Z0-9-]+$'})
  if($accounts -contains 'mmheart21-del'){$p.Account='mmheart21-del'}elseif($accounts.Count){$p.Account=$accounts[0]}
  $p.OK=$true
 }catch{$p.Error=$_.Exception.Message}
}
$authTimer=[Windows.Threading.DispatcherTimer]::new()
$authTimer.Interval=[TimeSpan]::FromMilliseconds(180)
function Start-Check([bool]$login){
 $script:auth=[hashtable]::Synchronized(@{Stage='正在检测 Git…'})
 $go.IsEnabled=$up.IsEnabled=$down.IsEnabled=$connect.IsEnabled=$false
 $progress.Visibility='Visible'
 $identity.Text='正在检测 GitHub…'
 Show-Info 0xe895 '正在检查同步环境' $auth.Stage
 $script:probe=[PowerShell]::Create()
 $null=$probe.AddScript($checkAccount).AddArgument($auth).AddArgument($login).AddArgument(!$Preview)
 $script:pending=$probe.BeginInvoke()
 $authTimer.Start()
}
$authTimer.Add_Tick({
 $detail.Text=$auth.Stage
 if(!$pending.IsCompleted){return}
 $authTimer.Stop()
 try{$null=$probe.EndInvoke($pending)}catch{$auth.Error='检测失败，请重试。'}
 $probe.Dispose()
 $progress.Visibility='Hidden'
 $connect.IsEnabled=$true
 $gitLabel.Text=if($auth.Version){$auth.Version}else{'Git 未就绪'}
 $identity.Text=if($auth.Account){"本机 GitHub  @$($auth.Account)"}else{'免登录下载'}
 if($auth.OK){
  $access.Text='公开仓库'
  $connect.Content='重新检测'
  $go.IsEnabled=$down.IsEnabled=$up.IsEnabled=$true
  Select-Direction $false
  $go.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
 }else{
  $access.Text=''
  $connect.Content=if($auth.Manual){'下载 Git'}elseif($auth.Login){'登录 GitHub'}else{'重新检测'}
  Show-Info 0xe783 '同步前需要完成设置' $auth.Error
 }
})
$connect.Add_Click({
 if($auth.Manual){Start-Process 'https://git-scm.com/download/win';$auth.Manual=$false;$connect.Content='重新检测';return}
 Start-Check ([bool]$auth.Login)
})
$win.Add_ContentRendered({if(!$script:checked){$script:checked=$true;Start-Check $false}})

function Switch-SyncDirection($direction){
 if($timer.IsEnabled){
  $script:nextDirection=$direction
  $down.IsEnabled=$up.IsEnabled=$go.IsEnabled=$false
  $ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null
 }else{
  Select-Direction $direction
  $go.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
 }
}
$mirror.Add_Click({Switch-SyncDirection $send})
$down.Add_Click({Switch-SyncDirection $false})
$up.Add_Click({Switch-SyncDirection $true})
$timer=[Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[TimeSpan]::FromMilliseconds(180)
$back.Add_Click({if($timer.IsEnabled){$ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null;$back.IsEnabled=$false}else{$win.Close()}})
$win.Add_Closing({param($sender,$e)
 if($timer.IsEnabled){if($ctx.Apply){$e.Cancel=$true}else{$ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null}}
})
$go.Add_Click({
 if($timer.IsEnabled){
  $target=if($send){'公开的 GitHub 主分支（所有人可见）'}else{'本机技能目录'}
  $warning=if($ctx.Mirror){"完全覆盖 $target。将删除 $($ctx.Deleted) 个目标端独有文件，新增或覆盖 $($ctx.Rows.Count-$ctx.Deleted) 个文件。确认继续吗？"}else{"将向 $target 写入 $($ctx.Rows.Count) 个文件，同名文件会被覆盖。继续吗？"}
  if($ctx.Rows.Count -and [Windows.MessageBox]::Show($win,$warning,'确认同步','YesNo','Question','No') -ne 'Yes'){return}
  $mirror.IsEnabled=$false;$down.IsEnabled=$up.IsEnabled=$false;$ctx.Apply=$true;$ctx.Phase='Writing';$back.IsEnabled=$false
  $ctx.Signal.Set() | Out-Null
  Show-Info 0xe895 '正在同步' '正在写入并验证文件，请稍候。'
 }else{
  $script:ctx=[hashtable]::Synchronized(@{Mirror=[bool]$mirror.IsChecked;Upload=$send;Signal=[Threading.ManualResetEvent]::new($false);Phase='Scan';Apply=$false;Cancel=$false})
  $script:worker=[PowerShell]::Create()
  $null=$worker.AddScript({param($path,$p)
   try{
    if(!(Get-Command git -ErrorAction SilentlyContinue)){throw '未找到 Git，请先安装 Git for Windows。'}
    & $path -Panel $p
   }catch{$p.Failure=$_.Exception.Message}
  }).AddArgument($sync).AddArgument($ctx)
  $script:job=$worker.BeginInvoke()
  $mirror.IsEnabled=$false;$connect.IsEnabled=$false;$timer.Start()
  $stats.Text='';$back.Content='取消'
  Show-Info 0xe895 '正在检查差异' '正在连接 GitHub 并比对文件，暂未写入。'
 }
 $down.IsEnabled=$up.IsEnabled=$go.IsEnabled=$false
 $progress.Visibility='Visible'
})
$timer.Add_Tick({
 if($job.IsCompleted){
  $timer.Stop()
  try{$null=$worker.EndInvoke($job)}catch{$ctx.Failure=$_.Exception.Message}
  $worker.Dispose();$ctx.Signal.Dispose()
  $progress.Visibility='Hidden'
  $down.IsEnabled=$go.IsEnabled=$back.IsEnabled=$connect.IsEnabled=$true;$up.IsEnabled=$true
  $back.Content='关闭';$go.Content='重新检查';$stats.Text=''
  if($null -ne $script:nextDirection){
   $next=$script:nextDirection;$script:nextDirection=$null
   Switch-SyncDirection $next
   return
  }
  $mirror.IsChecked=$false;$mirror.IsEnabled=$true
  if($ctx.Failure){Show-Info 0xe783 '同步未完成' ($ctx.Failure+"  请检查网络、GitHub 登录状态或稍后重试。")}
  elseif($ctx.Cancel){Show-Info 0xe711 '已取消' '未写入技能文件。'}
  elseif($ctx.Apply){
   $last.Text='上次同步   '+(Get-Date -Format 'yyyy-MM-dd HH:mm')
   $done=if($send){'已上传到 GitHub'}else{'已恢复到本机，并启用每小时下载'}
   Show-Info 0xe73e '同步完成' "$done。共处理 $($ctx.Rows.Count) 个文件，删除 $($ctx.Deleted) 个。"
  }else{Show-Info 0xe73e '没有待上传的文件' '本地新增和改动已全部同步。'}
 }elseif($ctx.Phase -eq 'Ready' -and !$ctx.Cancel){
  $mirror.IsEnabled=$true
  $ctx.Phase='Confirm'
  $down.IsEnabled=$send;$up.IsEnabled=!$send
  $progress.Visibility='Hidden'
  $rows=@($ctx.Rows)
  $newCount=@($rows | Where-Object Kind -eq '新增').Count
  $ctx.Deleted=@($rows | Where-Object Kind -eq 删除).Count
  $stats.Text="新增  $newCount     修改  $($rows.Count-$newCount-$ctx.Deleted)     删除  $($ctx.Deleted)"
  if($ctx.Mirror){$hint.Text=if($send){"将公开本机技能并移除仓库独有文件。"}else{"将删除本机独有技能。系统内置技能不受影响。"}}
  if($rows.Count){
   $empty.Visibility='Collapsed';$files.ItemsSource=$rows;$files.Visibility='Visible'
   $go.Content=if($ctx.Mirror){if($send){"完全覆盖 GitHub"}else{"完全覆盖本机"}}elseif($send){'上传到 GitHub'}else{'恢复到本机'}
  }elseif($send){$ctx.Signal.Set() | Out-Null;return}
  else{Show-Info 0xe73e '本机文件已是最新' '无需下载。可启用或重新配置每小时自动下载。';$go.Content='启用自动下载'}
  $go.IsEnabled=$true
 }
})
if($Preview){
 Start-Check $false
 while($authTimer.IsEnabled -or ($timer.IsEnabled -and !$go.IsEnabled)){
  $frame=[Windows.Threading.DispatcherFrame]::new()
  $null=$win.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background,[action]{$frame.Continue=$false})
  [Windows.Threading.Dispatcher]::PushFrame($frame)
  Start-Sleep -Milliseconds 80
 }
 if($timer.IsEnabled){$ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null;$null=$worker.EndInvoke($job);$timer.Stop()}
 $view=$win.Content;$win.Content=$null;$view.Resources=$win.Resources;$view.SetValue([Windows.Documents.TextElement]::ForegroundProperty,$win.Foreground);$view.Background=$win.Background;$view.SetValue([Windows.Documents.TextElement]::FontFamilyProperty,$win.FontFamily);$view.SetValue([Windows.Documents.TextElement]::FontSizeProperty,14.0);$view.Measure([Windows.Size]::new(820,640));$view.Arrange([Windows.Rect]::new(0,0,820,640));$view.UpdateLayout()
 $bmp=[Windows.Media.Imaging.RenderTargetBitmap]::new(820,640,96,96,[Windows.Media.PixelFormats]::Pbgra32)
 $bmp.Render($view)
 $enc=[Windows.Media.Imaging.PngBitmapEncoder]::new();$enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp))
 $stream=[IO.File]::Create($Preview);$enc.Save($stream);$stream.Dispose()
}else{$null=$win.ShowDialog()}
}catch{
 if($Preview){throw}
 [Windows.MessageBox]::Show($_.Exception.Message,'技能同步') | Out-Null
}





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
<UniformGrid Grid.Row="1" Columns="2" Margin="24,22,24,20">
<Button Name="down" Margin="0,0,7,0" Padding="12,14"><StackPanel><TextBlock Text="GitHub   →   本机" FontSize="19" FontWeight="SemiBold"/><TextBlock Margin="0,5,0,0" Text="恢复缺失文件，覆盖本地改动" FontSize="13"/></StackPanel></Button>
<Button Name="up" Margin="7,0,0,0" Padding="12,14"><StackPanel><TextBlock Text="本机   →   GitHub" FontSize="19" FontWeight="SemiBold"/><TextBlock Margin="0,5,0,0" Text="上传新技能和已修改的文件" FontSize="13"/></StackPanel></Button>
</UniformGrid>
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
<TextBlock Text="{Binding Kind}" Width="60" FontWeight="SemiBold"><TextBlock.Style><Style TargetType="TextBlock"><Setter Property="Foreground" Value="#087868"/><Style.Triggers><DataTrigger Binding="{Binding Kind}" Value="修改"><Setter Property="Foreground" Value="#A55310"/></DataTrigger></Style.Triggers></Style></TextBlock.Style></TextBlock>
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
foreach($n in 'last','down','up','heading','stats','progress','empty','symbol','message','detail','files','go','back','hint'){Set-Variable $n $win.FindName($n)}
$sync=Join-Path $PSScriptRoot 'Sync.ps1'
$status=Join-Path $env:LOCALAPPDATA 'CodexPersonalSkills\status.txt'
if(Test-Path $status){$line=Get-Content $status -Tail 1 -Encoding UTF8;if($line -match '^(.{16}).*uploaded='){$last.Text='上次同步   '+$matches[1].Replace('T',' ')}}
function Select-Direction($send){
 $script:send=$send
 $down.Background='White';$up.Background='White';$down.BorderBrush=$up.BorderBrush='#D2DCE5'
 $active=if($send){$up}else{$down}
 $active.Background='#DEF5EE';$active.BorderBrush='#098579'
 $hint.Text=if($send){'保留云端独有文件。其他电脑下次同步时会收到改动。'}else{'恢复后启用每小时下载，保留本机独有文件。'}
 $heading.Text=if($send){'待上传到 GitHub'}else{'待写入本机'}
}
function Show-Info($icon,$title,$body){
 $files.Visibility='Collapsed';$empty.Visibility='Visible'
 $symbol.Text=[char]$icon;$message.Text=$title;$detail.Text=$body
}
Select-Direction $false
$down.Add_Click({Select-Direction $false})
$up.Add_Click({Select-Direction $true})
$timer=[Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[TimeSpan]::FromMilliseconds(180)
$back.Add_Click({if($timer.IsEnabled){$ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null;$back.IsEnabled=$false}else{$win.Close()}})
$win.Add_Closing({param($sender,$e)
 if($timer.IsEnabled){if($ctx.Apply){$e.Cancel=$true}else{$ctx.Cancel=$true;$ctx.Signal.Set() | Out-Null}}
})
$go.Add_Click({
 if($timer.IsEnabled){
  $target=if($send){'GitHub 主分支'}else{'本机技能目录'}
  if($ctx.Rows.Count -and [Windows.MessageBox]::Show($win,"将向 $target 写入 $($ctx.Rows.Count) 个文件，同名文件会被覆盖。继续吗？",'确认同步','YesNo','Question','No') -ne 'Yes'){return}
  $ctx.Apply=$true;$ctx.Phase='Writing';$back.IsEnabled=$false
  $ctx.Signal.Set() | Out-Null
  Show-Info 0xe895 '正在同步' '正在写入并验证文件，请稍候。'
 }else{
  $script:ctx=[hashtable]::Synchronized(@{Upload=$send;Signal=[Threading.ManualResetEvent]::new($false);Phase='Scan';Apply=$false;Cancel=$false})
  $script:worker=[PowerShell]::Create()
  $null=$worker.AddScript({param($path,$p)
   try{
    if(!(Get-Command git -ErrorAction SilentlyContinue)){throw '未找到 Git，请先安装 Git for Windows。'}
    & $path -Panel $p
   }catch{$p.Failure=$_.Exception.Message}
  }).AddArgument($sync).AddArgument($ctx)
  $script:job=$worker.BeginInvoke()
  $timer.Start()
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
  $down.IsEnabled=$up.IsEnabled=$go.IsEnabled=$back.IsEnabled=$true
  $back.Content='关闭';$go.Content='重新检查';$stats.Text=''
  if($ctx.Failure){Show-Info 0xe783 '同步未完成' ($ctx.Failure+"  请检查网络、GitHub 登录状态或稍后重试。")}
  elseif($ctx.Cancel){Show-Info 0xe711 '已取消' '未写入技能文件。'}
  elseif($ctx.Apply){
   $last.Text='上次同步   '+(Get-Date -Format 'yyyy-MM-dd HH:mm')
   $done=if($send){'已上传到 GitHub'}else{'已恢复到本机，并启用每小时下载'}
   Show-Info 0xe73e '同步完成' "$($ctx.Rows.Count) 个文件$done。"
  }else{Show-Info 0xe73e '没有待上传的文件' '本地新增和改动已全部同步。'}
 }elseif($ctx.Phase -eq 'Ready' -and !$ctx.Cancel){
  $ctx.Phase='Confirm'
  $progress.Visibility='Hidden'
  $rows=@($ctx.Rows)
  $newCount=@($rows | Where-Object Kind -eq '新增').Count
  $stats.Text="新增  $newCount      修改  $($rows.Count-$newCount)"
  if($rows.Count){
   $empty.Visibility='Collapsed';$files.ItemsSource=$rows;$files.Visibility='Visible'
   $go.Content=if($send){'上传到 GitHub'}else{'恢复到本机'}
  }elseif($send){$ctx.Signal.Set() | Out-Null;return}
  else{Show-Info 0xe73e '本机文件已是最新' '无需下载。可启用或重新配置每小时自动下载。';$go.Content='启用自动下载'}
  $go.IsEnabled=$true
 }
})
if($Preview){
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

$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
 Add-Type -AssemblyName System.Drawing
 $bitmap=[Drawing.Bitmap]::new(64,64)
 $g=[Drawing.Graphics]::FromImage($bitmap)
 $g.SmoothingMode='AntiAlias'
 $brush=[Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(17,40,58))
 foreach($x in 1,39){foreach($y in 1,39){$g.FillEllipse($brush,$x,$y,24,24)}}
 $g.FillRectangle($brush,13,1,38,62)
 $g.FillRectangle($brush,1,13,62,38)
 $pen=[Drawing.Pen]::new([Drawing.Color]::FromArgb(111,230,203),4.5)
 $pen.StartCap=$pen.EndCap='Round'
 $g.DrawLine($pen,14,23,49,23)
 $g.DrawLine($pen,40,14,49,23)
 $g.DrawLine($pen,40,32,49,23)
 $g.DrawLine($pen,49,41,14,41)
 $g.DrawLine($pen,23,32,14,41)
 $g.DrawLine($pen,23,50,14,41)
 $icon=[Drawing.Icon]::FromHandle($bitmap.GetHicon())
 $stream=[IO.File]::Create((Join-Path $PSScriptRoot 'Sync.ico'))
 try {$icon.Save($stream)}finally{$stream.Dispose();$icon.Dispose();$pen.Dispose();$brush.Dispose();$g.Dispose();$bitmap.Dispose()}
 & "$env:SystemRoot\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /codepage:65001 /optimize+ /win32icon:Sync.ico /out:CodexSkillSync.exe /resource:Window.ps1,Window.ps1 /resource:Sync.ps1,Sync.ps1 /resource:Restore.cmd,Restore.cmd Launcher.cs
 if($LASTEXITCODE){throw 'Build failed'}
} finally {Pop-Location}

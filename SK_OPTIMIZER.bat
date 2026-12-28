<# : SK OPTIMIZER - ligne magique, ne pas modifier
@echo off
chcp 65001 >nul
title SK OPTIMIZER
set "SK_SELF=%~f0"
fltmc >nul 2>&1
if errorlevel 1 (
    if /i "%~1"=="elev" (
        echo.
        echo    Impossible d'obtenir les droits administrateur.
        echo    Fais clic droit sur le fichier puis "Executer en tant qu'administrateur".
        echo.
        pause
        exit /b
    )
    echo.
    echo    Demande des droits administrateur...
    powershell -NoProfile -Command "Start-Process -FilePath $env:SK_SELF -ArgumentList 'elev' -Verb RunAs" >nul 2>&1
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:SK_SELF, [Text.Encoding]::UTF8))"
if errorlevel 1 pause
exit /b
#>

#######################################################
#  SK OPTIMIZER
#
#  TODO (un jour peut etre) :
#   - faire un mode auto qui fait tout tout seul
#   - ptet rajouter des themes
#   - refaire les couleurs plus bas cest le bordel
#######################################################
# note: la partie batch tout en haut (entre <# : et #>) sert juste
# a relancer le fichier en powershell avec les droits admin.
# jai galéré a trouver ce truc mais ca marche nickel

$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false } catch {}
try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
try { [Console]::TreatControlCAsInput = $true } catch {}

# version du programme + ou aller verifier les maj (voir Show-Update plus bas)
$SKVersion = '1.2.0'
$SKRepo    = 'lunaa-bat/SK-Optimizer'
$SKUpdate  = $null

# bon la cest du C# direct dans powershell pour parler a windows
# (cpu, ram, taille fenetre, police console...). trouvé a moitié sur
# stackoverflow jvais pas mentir, mais au moins cest rapide
if (-not ('SKNative' -as [type])) {
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class SKNative {
    [DllImport("kernel32.dll")] static extern IntPtr GetStdHandle(int n);
    [DllImport("kernel32.dll")] static extern bool GetConsoleMode(IntPtr h, out uint m);
    [DllImport("kernel32.dll")] static extern bool SetConsoleMode(IntPtr h, uint m);
    [DllImport("kernel32.dll")] static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("psapi.dll")] public static extern int EmptyWorkingSet(IntPtr h);
    [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);
    [StructLayout(LayoutKind.Sequential)]
    public class MemStat {
        public uint Length; public uint Load; public ulong Total; public ulong Avail;
        public ulong TotalPage; public ulong AvailPage; public ulong TotalVirt; public ulong AvailVirt; public ulong AvailExt;
        public MemStat() { Length = (uint)Marshal.SizeOf(typeof(MemStat)); }
    }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx([In, Out] MemStat m);
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct FontInfo {
        public int cbSize; public int nFont; public short sizeX; public short sizeY; public int family; public int weight;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string face;
    }
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern bool SetCurrentConsoleFontEx(IntPtr h, bool max, ref FontInfo fi);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int L; public int T; public int R; public int B; }
    [DllImport("user32.dll")] static extern bool SystemParametersInfo(int a, int b, ref Rect r, int c);
    public static int WorkHeight() { Rect r = new Rect(); SystemParametersInfo(0x30, 0, ref r, 0); return r.B - r.T; }
    public static bool SetFont(string face, short size) {
        FontInfo f = new FontInfo(); f.cbSize = Marshal.SizeOf(typeof(FontInfo)); f.sizeX = 0; f.sizeY = size; f.family = 54; f.weight = 400; f.face = face;
        return SetCurrentConsoleFontEx(GetStdHandle(-11), false, ref f);
    }
    public static void Maximize() { IntPtr w = GetConsoleWindow(); if (w != IntPtr.Zero) ShowWindow(w, 3); }
    public static void SetupConsole() {
        uint m;
        IntPtr o = GetStdHandle(-11);
        if (GetConsoleMode(o, out m)) SetConsoleMode(o, m | 0x0004);
        IntPtr i = GetStdHandle(-10);
        if (GetConsoleMode(i, out m)) SetConsoleMode(i, (m & ~0x0040u) | 0x0080u);
    }
    static long lastIdle, lastTotal;
    public static double CpuLoad() {
        long idle, kernel, user;
        if (!GetSystemTimes(out idle, out kernel, out user)) return 0;
        long total = kernel + user;
        long di = idle - lastIdle, dt = total - lastTotal;
        lastIdle = idle; lastTotal = total;
        if (dt <= 0) return 0;
        double p = 100.0 * (dt - di) / dt;
        return p < 0 ? 0 : (p > 100 ? 100 : p);
    }
    public static double[] Mem() {
        MemStat s = new MemStat();
        if (!GlobalMemoryStatusEx(s)) return new double[] { 0, 0 };
        return new double[] { s.Total / 1073741824.0, (s.Total - s.Avail) / 1073741824.0 };
    }
}
'@
}
try { [SKNative]::SetupConsole() } catch {}
try { [void][SKNative]::CpuLoad() } catch {}

# si on est dans le vieux cmd (pas windows terminal) on force consolas
# et on met en plein ecran, sinon les fonds animes rendent degueu
if (-not $env:WT_SESSION) {
    $fs0 = 18
    try { $wa = [SKNative]::WorkHeight(); if ($wa -gt 300) { $fs0 = [Math]::Max(14, [Math]::Min(24, [int][Math]::Floor(($wa - 40) / 48))) } } catch {}
    try { [void][SKNative]::SetFont('Consolas', [int16]$fs0) } catch {}
    Start-Sleep -Milliseconds 60
    $lw0 = [Console]::LargestWindowWidth; $lh0 = [Console]::LargestWindowHeight
    if ($lw0 -gt 20 -and $lh0 -gt 10) {
        try { [Console]::SetBufferSize([Math]::Max($lw0, [Console]::BufferWidth), [Math]::Max($lh0, [Console]::BufferHeight)) } catch {}
        try { [Console]::SetWindowSize($lw0, $lh0) } catch { try { [Console]::SetWindowSize($lw0 - 2, $lh0 - 1) } catch {} }
        try { [Console]::SetBufferSize([Console]::WindowWidth, [Console]::WindowHeight) } catch {}
    }
    try { [SKNative]::Maximize() } catch {}
    Start-Sleep -Milliseconds 120
}

# ===== les couleurs =====
# cest du RGB en ansi, faut un terminal qui gere (cmd recent ok)
$E = [char]27
$R = "$E[0m"
function RGB([int]$r, [int]$g, [int]$b) { "$E[38;2;$r;$g;$($b)m" }
$C = @{
    W  = (RGB 236 238 250); D  = (RGB 112 116 140); DD = (RGB 58 60 76)
    Ok = (RGB 70 255 150);  Wa = (RGB 255 205 60);  Er = (RGB 255 80 95)
    Bold = "$E[1m"; Blk = (RGB 10 10 18)
}
$White = RGB 255 255 255
$Spin = @('▀', '▐', '▄', '▌')
$Ramp = for ($i = 0; $i -lt 40; $i++) {
    $t = $i / 39
    if ($t -lt 0.5) { $u = $t * 2; RGB ([int](60 + 195 * $u)) ([int](255 - 35 * $u)) ([int](120 - 120 * $u)) }
    else { $u = ($t - 0.5) * 2; RGB 255 ([int](220 - 160 * $u)) ([int](60 * $u)) }
}

$Themes = [ordered]@{
    'NÉON'        = @(@(0, 255, 255), @(60, 140, 255), @(170, 70, 255), @(255, 40, 210))
    'FEU'         = @(@(255, 235, 60), @(255, 150, 0), @(255, 60, 0), @(220, 0, 70))
    'MATRIX'      = @(@(200, 255, 200), @(0, 255, 100), @(0, 160, 60), @(80, 255, 170))
    'OCÉAN'       = @(@(0, 255, 220), @(0, 170, 255), @(30, 90, 255), @(0, 215, 255))
    'SAKURA'      = @(@(255, 210, 235), @(255, 120, 190), @(225, 60, 160), @(255, 170, 215))
    'SYNTHWAVE'   = @(@(255, 0, 160), @(255, 110, 60), @(255, 215, 0), @(150, 40, 255))
    'GLACE'       = @(@(255, 255, 255), @(170, 230, 255), @(80, 160, 255), @(210, 245, 255))
    'OR'          = @(@(255, 245, 170), @(255, 205, 50), @(215, 140, 0), @(255, 225, 100))
    'TOXIQUE'     = @(@(220, 255, 0), @(60, 255, 60), @(0, 200, 120), @(150, 255, 0))
    'ARC-EN-CIEL' = @(@(255, 50, 50), @(255, 220, 0), @(50, 255, 80), @(0, 230, 255), @(60, 90, 255), @(230, 50, 255))
}

function New-Theme([string]$name) {
    $st = $Themes[$name]; $m = $st.Count; $n = 64
    $fg = New-Object string[] $n; $dk = New-Object string[] $n; $bg = New-Object string[] $n
    for ($i = 0; $i -lt $n; $i++) {
        $p = $i * $m / $n
        $a = [int][Math]::Floor($p); $t = $p - $a; $a = $a % $m; $b = ($a + 1) % $m
        $t = $t * $t * (3 - 2 * $t)
        $r = [int]($st[$a][0] + ($st[$b][0] - $st[$a][0]) * $t)
        $g = [int]($st[$a][1] + ($st[$b][1] - $st[$a][1]) * $t)
        $bl = [int]($st[$a][2] + ($st[$b][2] - $st[$a][2]) * $t)
        $fg[$i] = "$E[38;2;$r;$g;$($bl)m"
        $bg[$i] = "$E[48;2;$r;$g;$($bl)m"
        $dk[$i] = "$E[38;2;$([int]($r * 0.32));$([int]($g * 0.32));$([int]($bl * 0.32))m"
    }
    @{ Name = $name; Fg = $fg; Dk = $dk; Bg = $bg; A1 = $fg[0]; A2 = $fg[16]; A3 = $fg[32]; A4 = $fg[48] }
}

$CfgDir = Join-Path $env:APPDATA 'SK-Optimizer'
$CfgFile = Join-Path $CfgDir 'theme.txt'
$S = @{ Theme = 'NÉON'; Sel = 0; Phase = 0; Tick = 0; Cpu = 0; PRow = -1; TL = 0; TPad = ''; TBW = 80; LastPct = -1 }
try {
    if (Test-Path -LiteralPath $CfgFile) {
        $tn = ([string](Get-Content -LiteralPath $CfgFile -Raw -Encoding UTF8)).Trim()
        if ($Themes.Contains($tn)) { $S.Theme = $tn }
    }
} catch {}
$T = New-Theme $S.Theme
function Save-Theme {
    try {
        if (-not (Test-Path -LiteralPath $CfgDir)) { New-Item -ItemType Directory -Path $CfgDir -Force | Out-Null }
        Set-Content -LiteralPath $CfgFile -Value $S.Theme -Encoding UTF8
    } catch {}
}
function Apply-Theme([string]$name) {
    $n = New-Theme $name
    foreach ($k in @($n.Keys)) { $T[$k] = $n[$k] }
    $S.Theme = $name
}
function Set-Theme([string]$name) { Apply-Theme $name; Save-Theme }

# Fonctions partagees (aussi injectees dans chaque etape en arriere-plan)
$Prelude = @'
$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference = 'SilentlyContinue'
function Reg([string]$Path, [string]$Name, $Value, [string]$Type = 'DWord') {
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}
function UnReg([string]$Path, [string]$Name) { Remove-ItemProperty -LiteralPath $Path -Name $Name -Force -ErrorAction SilentlyContinue }
function FreeMB { try { [Math]::Round((New-Object System.IO.DriveInfo 'C').AvailableFreeSpace / 1MB) } catch { 0 } }
function Fmt([double]$mb) { if ($mb -lt 0) { $mb = 0 }; if ($mb -ge 1024) { '{0:0.0} Go' -f ($mb / 1024) } else { '{0:0} Mo' -f $mb } }
function Wipe([string]$p) {
    if (-not $p -or $p.Length -lt 8 -or -not (Test-Path -LiteralPath $p)) { return }
    Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}
'@
. ([scriptblock]::Create($Prelude))

# ------------------------------------------------------------------
#  Outils texte et barres
# ------------------------------------------------------------------
$AnsiRx = New-Object System.Text.RegularExpressions.Regex ([string]$E + '\[[0-9;?]*[A-Za-z]')
function VLen([string]$s) { $AnsiRx.Replace($s, '').Length }
function PadV([string]$s, [int]$w) { $l = VLen $s; if ($l -lt $w) { $s + (' ' * ($w - $l)) } else { $s } }
function Cut([string]$s, [int]$w) { if ($w -lt 1) { return '' }; if ($s.Length -gt $w) { $s.Substring(0, $w - 1) + '…' } else { $s } }
function Half([int]$x) { [int][Math]::Floor($x / 2) }
function Grad([string]$text, [int]$off = 0, [int]$spread = 3) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $text.Length; $i++) {
        $ch = $text[$i]
        if ($ch -ne ' ') { [void]$sb.Append($T.Fg[($i * $spread + $off) % 64]) }
        [void]$sb.Append($ch)
    }
    [void]$sb.Append($R)
    $sb.ToString()
}
function PctCol([double]$p) { if ($p -lt 60) { $C.Ok } elseif ($p -lt 85) { $C.Wa } else { $C.Er } }
function Bar([double]$pct, [int]$len, [string]$mode = 'ramp') {
    if ($pct -lt 0) { $pct = 0 }; if ($pct -gt 100) { $pct = 100 }
    $fill = [int][Math]::Round($pct / 100 * $len)
    $den = [Math]::Max(1, $len - 1)
    $sb = New-Object System.Text.StringBuilder
    for ($j = 0; $j -lt $len; $j++) {
        if ($j -lt $fill) {
            if ($mode -eq 'theme') { [void]$sb.Append($T.Fg[[int][Math]::Floor($j * 63 / $den)]) }
            else { [void]$sb.Append($Ramp[[int][Math]::Floor($j * 39 / $den)]) }
            [void]$sb.Append('█')
        } else { [void]$sb.Append($C.DD); [void]$sb.Append('░') }
    }
    [void]$sb.Append($R)
    $sb.ToString()
}

# --- le logo SK (dessiné pixel par pixel, avec une ombre 3D et un
#     reflet qui passe dessus). jsuis grave fier de ce truc jvais pas mentir ---
$BigS = @('..#######.', '.#########', '###.......', '###.......', '.#######..', '..#######.', '.......###', '.......###', '#########.', '.#######..')
$BigK = @('###....###', '###...###.', '###..###..', '###.###...', '######....', '######....', '###.###...', '###..###..', '###...###.', '###....###')
$SmS  = @('.#######', '###.....', '###.....', '.######.', '.....###', '.....###', '#######.')
$SmK  = @('###..###', '###.###.', '######..', '#####...', '######..', '###.###.', '###..###')

function Build-Banner([string[]]$a, [string[]]$b, [string]$id) {
    $bmp = for ($i = 0; $i -lt $a.Count; $i++) { $a[$i] + '..' + $b[$i] }
    $h = $bmp.Count; $w = $bmp[0].Length
    $rows = New-Object System.Collections.Generic.List[object]
    for ($y = 0; $y -le $h; $y++) {
        $n = ($w + 1) * 2
        $kinds = New-Object int[] $n; $bases = New-Object int[] $n
        for ($x = 0; $x -le $w; $x++) {
            $main = ($y -lt $h) -and ($x -lt $w) -and ($bmp[$y][$x] -eq '#')
            $shad = ($y -ge 1) -and ($x -ge 1) -and ($bmp[$y - 1][$x - 1] -eq '#')
            $k = 0; if ($main) { $k = 2 } elseif ($shad) { $k = 1 }
            $bs = ($x * 2 + $y * 3) % 64
            $kinds[$x * 2] = $k; $kinds[$x * 2 + 1] = $k; $bases[$x * 2] = $bs; $bases[$x * 2 + 1] = $bs
        }
        $rows.Add(@{ K = $kinds; B = $bases })
    }
    @{ Rows = $rows; W = ($w + 1) * 2; H = $h + 1; Id = $id }
}
$BanBig = Build-Banner $BigS $BigK 'B'
$BanSmall = Build-Banner $SmS $SmK 'S'
$BanCache = @{}

function Banner-Line($ban, [int]$y, [int]$phase, [int]$reveal = -1) {
    $p = $phase % 128
    $key = ''
    if ($reveal -lt 0) {
        $key = $T.Name + '|' + $ban.Id + '|' + $y + '|' + $p
        $hit = $BanCache[$key]; if ($hit) { return $hit }
    }
    $row = $ban.Rows[$y]; $kk = $row.K; $bb = $row.B
    $sweep = ($p - 22) * 2
    $sb = New-Object System.Text.StringBuilder
    $last = ''
    for ($x = 0; $x -lt $kk.Length; $x++) {
        $k = $kk[$x]
        if ($k -eq 0 -or ($reveal -ge 0 -and $x -ge $reveal)) { [void]$sb.Append(' '); continue }
        $i = ($bb[$x] + 6400 - $phase) % 64
        if ($k -eq 2) {
            $d = $x + $y * 2 - $sweep
            if ($d -ge 0 -and $d -le 2) { $col = $White } else { $col = $T.Fg[$i] }
        } else { $col = $T.Dk[$i] }
        if ($col -ne $last) { [void]$sb.Append($col); $last = $col }
        [void]$sb.Append('█')
    }
    [void]$sb.Append($R)
    $res = $sb.ToString()
    if ($key) { $BanCache[$key] = $res }
    $res
}

$SubText = '─────  P C   O P T I M I Z E R   ·   B Y   S K  ─────'
function Sub-Line([int]$phase) {
    $key = $T.Name + '|sub|' + ($phase % 64)
    $hit = $BanCache[$key]; if ($hit) { return $hit }
    $hit = Grad $SubText (6400 - ($phase % 6400)) 2
    $BanCache[$key] = $hit
    $hit
}

# ------------------------------------------------------------------
#  Infos systeme
# ------------------------------------------------------------------
function Start-SysInfo {
    $ps = [powershell]::Create()
    [void]$ps.AddScript({
        $o = Get-CimInstance Win32_OperatingSystem
        $c = Get-CimInstance Win32_Processor | Select-Object -First 1
        $g = @(Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Basic|Virtual|Remote|Parsec|Mirror|Citrix|Meta|DisplayLink' } | ForEach-Object { ([string]$_.Name).Trim() })
        $cn = ([string]$c.Name -replace '\(R\)|\(TM\)|®|™', '' -replace '\s+CPU\s+@.*$', '' -replace '\s+', ' ').Trim()
        [pscustomobject]@{
            OS = ([string]$o.Caption -replace '^Microsoft\s+', '').Trim()
            Build = $o.BuildNumber; Boot = $o.LastBootUpTime
            CPU = $cn; Cores = $c.NumberOfCores; Threads = $c.NumberOfLogicalProcessors
            GPU = ($g -join ' + ')
        }
    }.ToString())
    @{ PS = $ps; H = $ps.BeginInvoke() }
}
function Uptime {
    if (-not $Info.Boot) { return '' }
    $sp = (Get-Date) - $Info.Boot
    if ($sp.TotalDays -ge 1) { '{0} j {1} h' -f [int][Math]::Floor($sp.TotalDays), $sp.Hours } else { '{0} h {1:00}' -f $sp.Hours, $sp.Minutes }
}
function Lbl([string]$lab) { '  ' + $T.A1 + $C.Bold + $lab.PadRight(8) + $R + ' ' }
function Line-Os {
    $txt = [string]$Info.OS + ' · build ' + $Info.Build
    $u = Uptime; if ($u) { $txt += ' · allumé depuis ' + $u }
    (Lbl 'OS') + $C.W + (Cut $txt ($S.IW - 12)) + $R
}
function Line-CpuName { (Lbl 'CPU') + $C.W + (Cut ([string]$Info.CPU + ' · ' + $Info.Cores + ' cœurs / ' + $Info.Threads + ' threads') ($S.IW - 12)) + $R }
function Line-Gpu { (Lbl 'GPU') + $C.W + (Cut ([string]$Info.GPU) ($S.IW - 12)) + $R }
function Line-Cpu([double]$p) { (Lbl 'CHARGE') + (Bar $p $S.BarLen) + '  ' + (PctCol $p) + $C.Bold + ('{0,3:0} %' -f $p) + $R + $C.D + '  processeur' + $R }
function Line-Ram {
    $m = @(0, 0); try { $m = [SKNative]::Mem() } catch {}
    $p = 0; if ($m[0] -gt 0) { $p = $m[1] / $m[0] * 100 }
    (Lbl 'RAM') + (Bar $p $S.BarLen) + '  ' + $C.W + ('{0:0.0} / {1:0.0} Go' -f $m[1], $m[0]) + '  ' + (PctCol $p) + $C.Bold + ('{0:0} %' -f $p) + $R
}
function Line-Disk {
    $free = 0; $tot = 0
    try { $d = New-Object System.IO.DriveInfo 'C'; $tot = $d.TotalSize / 1GB; $free = $d.AvailableFreeSpace / 1GB } catch {}
    $p = 0; if ($tot -gt 0) { $p = ($tot - $free) / $tot * 100 }
    (Lbl 'DISQUE') + (Bar $p $S.BarLen) + '  ' + $C.W + ('{0:0} Go libres sur {1:0} Go' -f $free, $tot) + $R + $C.D + ' (C:)' + $R
}

# ------------------------------------------------------------------
#  Intro animee
# ------------------------------------------------------------------
function Show-Intro {
    [Console]::Clear(); [Console]::Write("$E[?25l")
    $job = Start-SysInfo
    $ww = [Console]::WindowWidth; $wh = [Console]::WindowHeight
    $S.WW = $ww; $S.WH = $wh
    if ($wh -ge 35) { $ban = $BanBig } else { $ban = $BanSmall }
    $S.Scn = Get-Scene $S.Theme ($ww - 1) $wh
    $msgW = 44
    $barW = [Math]::Max(10, [Math]::Min(46, $ww - 20))
    $bx = Half ($ww - $ban.W); if ($bx -lt 0) { $bx = 0 }
    $sx = Half ($ww - $SubText.Length); if ($sx -lt 0) { $sx = 0 }
    $px = Half ($ww - $barW - 7); if ($px -lt 0) { $px = 0 }
    $mx2 = Half ($ww - $msgW); if ($mx2 -lt 0) { $mx2 = 0 }
    $items = New-Object System.Collections.Generic.List[object]
    for ($y = 0; $y -lt $ban.H; $y++) { $items.Add(@{ Row = $y; X = $bx; W = $ban.W; Txt = (' ' * $ban.W) }) }
    $items.Add(@{ Row = $ban.H + 1; X = $sx; W = $SubText.Length; Txt = (' ' * $SubText.Length) })
    $items.Add(@{ Row = $ban.H + 3; X = $px; W = $barW + 7; Txt = (' ' * ($barW + 7)) })
    $items.Add(@{ Row = $ban.H + 5; X = $mx2; W = $msgW; Txt = (' ' * $msgW) })
    $S.N = $ban.H + 6
    Compose $items
    $top = $S.Top
    $msgs = @('Démarrage du moteur', 'Analyse du processeur', 'Analyse de la carte graphique', 'Lecture de la mémoire', 'Calibrage des couleurs', 'Prêt')
    $sw = [Diagnostics.Stopwatch]::StartNew(); $f = 0
    while ($true) {
        $ms = $sw.ElapsedMilliseconds
        $done = $job.H.IsCompleted
        $pct = [Math]::Min(100, $ms / 16.0)
        if (-not $done -and $pct -gt 90) { $pct = 90 }
        if ($ms -gt 20000) { $done = $true; $pct = 100 }
        $rv = $f * 3; if ($rv -ge $ban.W) { $rv = -1 }
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append((Scene-Tick $f))
        for ($y = 0; $y -lt $ban.H; $y++) {
            [void]$sb.Append("$E[$($top + $y + 1);$($bx + 1)H")
            [void]$sb.Append((Banner-Line $ban $y $f $rv))
        }
        [void]$sb.Append("$E[$($top + $ban.H + 2);$($sx + 1)H" + (Sub-Line $f))
        [void]$sb.Append("$E[$($top + $ban.H + 4);$($px + 1)H" + (Bar $pct $barW 'theme') + $C.W + $C.Bold + ('{0,5:0} %' -f $pct) + $R)
        $msg = $msgs[[Math]::Min($msgs.Count - 1, [int][Math]::Floor($pct / 100 * ($msgs.Count - 1)))]
        $lp = Half ($msgW - $msg.Length - 6); if ($lp -lt 0) { $lp = 0 }
        $mt = (' ' * $lp) + $T.Fg[($f * 5) % 64] + $Spin[$f % 4] + $R + '  ' + $C.D + $msg + '...' + $R
        [void]$sb.Append("$E[$($top + $ban.H + 6);$($mx2 + 1)H" + (PadV $mt $msgW))
        [Console]::Write($sb.ToString())
        if ($done -and $pct -ge 100) { break }
        Start-Sleep -Milliseconds 25; $f++
    }
    Start-Sleep -Milliseconds 250
    $info = $null
    if ($job.H.IsCompleted) {
        try { $info = @($job.PS.EndInvoke($job.H))[0] } catch {}
        try { $job.PS.Dispose() } catch {}
    }
    if (-not $info) { $info = [pscustomobject]@{ OS = 'Windows'; Build = '?'; Boot = $null; CPU = '?'; Cores = '?'; Threads = '?'; GPU = '?' } }
    $info
}
# --- le menu principal (celui quon voit au lancement) ---
$Menu = @(
    @{ K = '1'; L = 'Optimisation COMPLÈTE'; Star = $true; D = 'Tout en un : point de restauration, nettoyage, boost FPS, RAM et réseau.' }
    @{ K = 'A'; L = 'ANALYSE PC (virus, pannes)'; Star = $true; D = 'Virus, trojans, RAT, fichiers Windows abîmés, disques, RAM, pilotes. Avec rapport.' }
    @{ K = '2'; L = 'Boost FPS / Gaming'; D = 'Plan Performances, Mode Jeu, GPU, priorités, souris sans accélération.' }
    @{ K = '3'; L = 'Libérer la RAM'; D = 'Vide la mémoire inutilisée des programmes ouverts.' }
    @{ K = '4'; L = 'Nettoyage des fichiers'; D = 'Temp, cache Windows Update, corbeille, rapports d''erreurs. Affiche l''espace gagné.' }
    @{ K = '5'; L = 'Optimiser le réseau'; D = 'DNS, réglages TCP, Nagle désactivé : moins de latence en jeu.' }
    @{ K = '6'; L = 'Point de restauration'; D = 'Sauvegarde de sécurité de Windows, pour revenir en arrière si besoin.' }
    @{ K = '7'; L = 'Réparer Windows'; D = 'DISM + SFC : répare les fichiers système abîmés (10 à 30 min).' }
    @{ K = '8'; L = 'Applis au démarrage'; D = 'Liste ce qui se lance avec Windows et ouvre le Gestionnaire des tâches.' }
    @{ K = 'H'; L = 'Analyse hors ligne'; D = 'Anti-rootkit : Defender analyse le PC au redémarrage, avant Windows.' }
    @{ K = '9'; L = 'Confidentialité'; D = 'Coupe la télémétrie, l''ID publicitaire et les suggestions de Windows.' }
    @{ K = 'D'; L = 'DNS rapides'; D = 'Teste Cloudflare, Google et Quad9, puis applique le plus rapide.' }
    @{ K = 'P'; L = 'Test de ping'; D = 'Mesure ta latence en direct (box, Cloudflare, Google, Quad9).' }
    @{ K = 'B'; L = 'Disque avancé'; D = 'TRIM ou défragmentation, nettoyage des composants, hibernation coupée.' }
    @{ K = 'J'; L = 'Booster un jeu lancé'; D = 'Priorité haute + carte graphique performante pour un jeu ouvert.' }
    @{ K = 'T'; L = 'Changer de thème'; D = '10 thèmes, chacun avec son fond animé. Aperçu en direct avant de valider.' }
    @{ K = 'R'; L = 'Annuler les optimisations'; D = 'Remet les réglages Windows par défaut.' }
    @{ K = '0'; L = 'Quitter'; D = 'Ferme SK OPTIMIZER.' }
)

function CI([int]$i) { (6400 + $i * 3 - $S.Phase) % 64 }
function VRow([int]$i) { $v = $S.Top + $i + 1; if ($v -gt $S.WH) { return -1 }; $v }
function Row([string]$content, [int]$ci) {
    $bc = $T.Fg[$ci]
    $bc + '║' + $R + (PadV $content $S.IW) + $bc + '║' + $R
}
function Border([string]$kind, [string]$title, [string]$right, [int]$ci) {
    $bc = $T.Fg[$ci]
    switch ($kind) { 'top' { $lc = '╔'; $rc = '╗' } 'mid' { $lc = '╠'; $rc = '╣' } default { $lc = '╚'; $rc = '╝' } }
    $t1 = ''; $t1len = 0
    if ($title) { $t1 = ' ' + $T.A1 + '♦ ' + $C.W + $C.Bold + $title + $R + ' '; $t1len = $title.Length + 4 }
    $t2 = ''; $t2len = 0
    if ($right) { $t2 = ' ' + $right + ' '; $t2len = (VLen $right) + 2 }
    $fill = $S.IW - 4 - $t1len - $t2len; if ($fill -lt 0) { $fill = 0 }
    $bc + $lc + '══' + $t1 + $bc + ('═' * $fill) + $t2 + $bc + '══' + $rc + $R
}
function Right-Text([string]$id) {
    if ($id -eq 'live') {
        if ($S.Tick % 2 -eq 0) { $dot = $C.Ok } else { $dot = $C.DD }
        return $dot + '● ' + $C.W + 'EN DIRECT' + $R
    }
    if ($id -eq 'foot') {
        if ($SKUpdate) {
            return $C.Wa + $C.Bold + ([char]0x2191) + ' v' + $SKUpdate + ' dispo · [M]' + $R + $C.D + '  ·  ' + $R + $T.A1 + $C.Bold + 'by SK' + $R
        }
        return $C.D + 'Thème : ' + (Grad $T.Name 0 4) + $C.D + '  ·  ↑↓←→ + Entrée  ·  ' + $R + $T.A1 + $C.Bold + 'by SK' + $R
    }
    if ($id -eq 'tools') {
        return $C.D + '[' + $T.A1 + $C.Bold + '+' + $R + $C.D + '] Plus d''outils' + $R
    }
    ''
}
function Menu-Cell([int]$idx, [bool]$sel) {
    $it = $Menu[$idx]; $cw = $S.CW
    $lab = Cut $it.L ($cw - 9)
    if ($sel) {
        $txt = '►[' + $it.K + ']  ' + $lab
        if ($it.Star) { $txt += ' ♦' }
        $txt = $txt.PadRight($cw); if ($txt.Length -gt $cw) { $txt = $txt.Substring(0, $cw) }
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append($C.Bold + $C.Blk)
        for ($i = 0; $i -lt $txt.Length; $i++) { [void]$sb.Append($T.Bg[($i * 2 + 6400 - $S.Phase) % 64]); [void]$sb.Append($txt[$i]) }
        [void]$sb.Append($R)
        return $sb.ToString()
    }
    $kc = $T.Fg[($idx * 4) % 64]
    if ($it.K -eq 'R' -or $it.K -eq '0') { $kc = $C.Er }
    $out = ' ' + $C.D + '[' + $kc + $C.Bold + $it.K + $R + $C.D + ']' + $R + '  ' + $C.W + $lab + $R
    if ($it.Star) { $out += ' ' + $C.Wa + '♦' + $R }
    PadV $out $cw
}
function Line-Desc { '  ' + $T.A1 + '► ' + $R + $C.W + (Cut $Menu[$S.Sel].D ($S.IW - 6)) + $R }
function Cell-At([int]$idx) {
    $vr = VRow ($S.RMenu + ($idx % 9)); if ($vr -lt 1) { return '' }
    $col = $S.MX + 4; if ($idx -ge 9) { $col += $S.CW + 2 }
    "$E[$vr;$($col)H" + (Menu-Cell $idx ($idx -eq $S.Sel))
}
function Redraw-Sel([int]$old) {
    $out = (Cell-At $old) + (Cell-At $S.Sel)
    $vr = VRow $S.RDesc
    if ($vr -ge 1) { $out += "$E[$vr;$($S.MX + 1)H" + (Row (Line-Desc) (CI $S.RDesc)) }
    [Console]::Write($out)
}
function AddB($items, [string]$kind, [string]$title, [string]$right) {
    $i = $S.NI; $S.NI = $i + 1
    $S.Frame.Add(@{ I = $i; B = $true; K = $kind; T = $title; Rt = $right })
    $items.Add(@{ Row = $i; X = $S.MX; W = $S.BW; Txt = (Border $kind $title (Right-Text $right) (CI $i)) })
}
function AddR($items, [string]$content) {
    $i = $S.NI; $S.NI = $i + 1
    $S.Frame.Add(@{ I = $i; B = $false })
    $items.Add(@{ Row = $i; X = $S.MX; W = $S.BW; Txt = (Row $content (CI $i)) })
}
function Add-Banner($items, [bool]$big) {
    $S.NI = 0; if ($big) { $S.NI = 1 }
    $S.RBan = $S.NI
    for ($y = 0; $y -lt $S.Ban.H; $y++) { $items.Add(@{ Row = $S.NI; X = $S.BX; W = $S.Ban.W; Txt = (Banner-Line $S.Ban $y $S.Phase) }); $S.NI = $S.NI + 1 }
    $S.RSub = $S.NI; $items.Add(@{ Row = $S.NI; X = $S.SX; W = $SubText.Length; Txt = (Sub-Line $S.Phase) }); $S.NI = $S.NI + 1
    if ($big) { $S.NI = $S.NI + 1 }
}

function Draw-Main {
    [Console]::Clear(); [Console]::Write("$E[?25l")
    $ww = [Console]::WindowWidth; $wh = [Console]::WindowHeight
    $S.WW = $ww; $S.WH = $wh
    $big = $wh -ge 35
    if ($big) { $S.Ban = $BanBig } else { $S.Ban = $BanSmall }
    $bw = [Math]::Min($ww - 4, 92); if ($bw -lt 60) { $bw = [Math]::Max(40, $ww - 3) }
    $S.BW = $bw; $S.IW = $bw - 2
    $S.MX = Half ($ww - $bw); if ($S.MX -lt 0) { $S.MX = 0 }
    $S.CW = Half ($S.IW - 4)
    $S.BarLen = [Math]::Max(8, [Math]::Min(34, $S.IW - 44))
    $S.BX = Half ($ww - $S.Ban.W); if ($S.BX -lt 0) { $S.BX = 0 }
    $S.SX = Half ($ww - $SubText.Length); if ($S.SX -lt 0) { $S.SX = 0 }
    $S.Scn = Get-Scene $S.Theme ($ww - 1) $wh
    try { $S.Cpu = [SKNative]::CpuLoad() } catch {}
    $items = New-Object System.Collections.Generic.List[object]
    $S.Frame = New-Object System.Collections.Generic.List[object]
    Add-Banner $items $big
    AddB $items 'top' 'SYSTÈME' 'live'
    AddR $items (Line-Os)
    AddR $items (Line-CpuName)
    AddR $items (Line-Gpu)
    $S.RCpu = $S.NI; AddR $items (Line-Cpu $S.Cpu)
    $S.RRam = $S.NI; AddR $items (Line-Ram)
    AddR $items (Line-Disk)
    AddB $items 'mid' 'MENU' ''
    $S.RMenu = $S.NI
    for ($mr = 0; $mr -lt 9; $mr++) { AddR $items ('  ' + (Menu-Cell $mr ($S.Sel -eq $mr)) + '  ' + (Menu-Cell ($mr + 9) ($S.Sel -eq ($mr + 9)))) }
    AddB $items 'mid' '' 'tools'
    $S.RDesc = $S.NI; AddR $items (Line-Desc)
    AddB $items 'bot' '' 'foot'
    $S.N = $S.NI
    Compose $items
}

function Anim-Base([bool]$live) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append((Scene-Tick $S.Phase))
    for ($y = 0; $y -lt $S.Ban.H; $y++) {
        $vr = VRow ($S.RBan + $y)
        if ($vr -ge 1) { [void]$sb.Append("$E[$vr;$($S.BX + 1)H"); [void]$sb.Append((Banner-Line $S.Ban $y $S.Phase)) }
    }
    $vr = VRow $S.RSub
    if ($vr -ge 1) { [void]$sb.Append("$E[$vr;$($S.SX + 1)H"); [void]$sb.Append((Sub-Line $S.Phase)) }
    if ($live -or ($S.Phase % 3 -eq 0)) {
        foreach ($fl in $S.Frame) {
            $vr = VRow $fl.I
            if ($vr -lt 1) { continue }
            $ci = CI $fl.I
            $cu = "$E[$vr;$($S.MX + 1)H"
            if ($fl.B) { [void]$sb.Append($cu + (Border $fl.K $fl.T (Right-Text $fl.Rt) $ci)) }
            elseif ($live -and $fl.I -eq $S.RCpu) { [void]$sb.Append($cu + (Row (Line-Cpu $S.Cpu) $ci)) }
            elseif ($live -and $fl.I -eq $S.RRam) { [void]$sb.Append($cu + (Row (Line-Ram) $ci)) }
            else { [void]$sb.Append($cu + $T.Fg[$ci] + '║' + "$E[$vr;$($S.MX + $S.BW)H" + '║' + $R) }
        }
    }
    $sb.ToString()
}

function Wait-Menu {
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $lastSec = 0
    while ($true) {
        if ([Console]::WindowWidth -ne $S.WW -or [Console]::WindowHeight -ne $S.WH) { return '__redraw' }
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true)
            if (($k.Modifiers -band [ConsoleModifiers]::Control) -and [string]$k.Key -eq 'C') { return '0' }
            $old = $S.Sel
            switch ([string]$k.Key) {
                'UpArrow'    { if ($S.Sel % 9 -gt 0) { $S.Sel = $S.Sel - 1 } else { $S.Sel = $S.Sel + 8 } }
                'DownArrow'  { if ($S.Sel % 9 -lt 8) { $S.Sel = $S.Sel + 1 } else { $S.Sel = $S.Sel - 8 } }
                'LeftArrow'  { $S.Sel = ($S.Sel + 9) % 18 }
                'RightArrow' { $S.Sel = ($S.Sel + 9) % 18 }
                'Tab'        { $S.Sel = ($S.Sel + 1) % 18 }
                'Enter'      { return $Menu[$S.Sel].K }
                'Escape'     { return '0' }
                default {
                    $ch = [string]$k.KeyChar
                    if ($ch -eq 'm' -or $ch -eq 'M') { return 'M' }
                    if ($ch -eq '+') { return '+' }
                    for ($m = 0; $m -lt $Menu.Count; $m++) {
                        if ($ch -and $Menu[$m].K -eq $ch) { $S.Sel = $m; return $Menu[$m].K }
                    }
                }
            }
            if ($old -ne $S.Sel) { Redraw-Sel $old }
        }
        $S.Phase = ($S.Phase + 1) % 6400
        $sec = [int][Math]::Floor($sw.ElapsedMilliseconds / 1000)
        $live = $sec -ne $lastSec
        if ($live) { $lastSec = $sec; $S.Tick = $S.Tick + 1; try { $S.Cpu = [SKNative]::CpuLoad() } catch {} }
        [Console]::Write((Anim-Base $live) + (Cell-At $S.Sel))
        Start-Sleep -Milliseconds 45
    }
}

# ------------------------------------------------------------------
#  Ecran des taches (etapes animees + barre de progression)
# ------------------------------------------------------------------
function TL([string]$txt) { [Console]::Write($txt + "$E[K`n"); $S.TL = $S.TL + 1 }
function Put-At([int]$abs, [string]$txt) {
    $shift = $S.TL - [Console]::CursorTop
    $vr = $abs - $shift - [Console]::WindowTop + 1
    if ($vr -ge 1 -and $vr -le [Console]::WindowHeight) { [Console]::Write("${E}7$E[$vr;1H" + $txt + "$E[K${E}8") }
}
function Task-Header([string]$title, [switch]$NoBar) {
    [Console]::Clear(); [Console]::Write("$E[?25l")
    $ww = [Console]::WindowWidth
    $bw = [Math]::Min($ww - 4, 92); if ($bw -lt 40) { $bw = [Math]::Max(30, $ww - 2) }
    $S.TBW = $bw; $S.TPad = ' ' * [Math]::Max(0, (Half ($ww - $bw))); $S.TL = 0; $S.LastPct = -1
    $S.PBL = [Math]::Max(10, [Math]::Min(44, $bw - 32))
    TL ''
    TL ($S.TPad + '  ' + (Grad 'S K   O P T I M I Z E R' 0 3) + $C.D + '   ·   ' + $R + $C.W + $C.Bold + $title + $R)
    TL ($S.TPad + (Grad ('═' * $bw) 0 1))
    if ($NoBar) { $S.PRow = -1 }
    else {
        $S.PRow = $S.TL
        TL ($S.TPad + '  ' + (Bar 0 $S.PBL 'theme') + '  ' + $C.W + $C.Bold + '  0 %' + $R)
        TL ($S.TPad + (Grad ('─' * $bw) 32 1))
    }
    TL ''
}
function Set-Progress([double]$pct, [int]$i, [int]$n) {
    if ($S.PRow -lt 0) { return }
    if ($pct -gt 100) { $pct = 100 }
    $line = $S.TPad + '  ' + (Bar $pct $S.PBL 'theme') + '  ' + $C.W + $C.Bold + ('{0,3:0} %' -f $pct) + $R + $C.D + ('    étape {0} sur {1}' -f $i, $n) + $R
    Put-At $S.PRow $line
    $ip = [int][Math]::Floor($pct)
    if ($ip -ne $S.LastPct) { $S.LastPct = $ip; try { $Host.UI.RawUI.WindowTitle = ('SK OPTIMIZER  -  {0} %' -f $ip) } catch {} }
}
function Invoke-Step($st, [int]$i, [int]$n) {
    $ps = [powershell]::Create()
    $scan = [bool]$st.Scan; $skip = $false; $fail = ''
    if ($scan) { $S.Live.Msg = ''; $S.Live.Proc = $null; [void]$ps.AddScript("param(`$Live)`n" + $Prelude + "`n" + $ScanLib + "`n" + $st.S.ToString()).AddArgument($S.Live) }
    else { [void]$ps.AddScript($Prelude + "`n" + $st.S.ToString()) }
    $h = $ps.BeginInvoke()
    $sw = [Diagnostics.Stopwatch]::StartNew(); $f = 0
    $num = $C.D + ('{0:00}/{1:00}' -f $i, $n) + $R
    $lw = [Math]::Max(12, $S.TBW - 48)
    $lbl = (Cut $st.L $lw).PadRight($lw)
    while (-not $h.IsCompleted -or $sw.ElapsedMilliseconds -lt 220) {
        $sp = $T.Fg[($f * 6) % 64] + $Spin[$f % 4] + $R
        $el = $C.D + ('{0,7:0.0} s' -f $sw.Elapsed.TotalSeconds) + $R
        if ($scan) {
            $el += '  ' + $C.D + (Cut ([string]$S.Live.Msg) 22) + $R
            while ([Console]::KeyAvailable) { if ([string]([Console]::ReadKey($true)).Key -eq 'Escape') { $skip = $true } }
        }
        [Console]::Write("`r" + $S.TPad + '  ' + $sp + '  ' + $num + '  ' + (Grad $lbl (6400 - (($f * 3) % 6400)) 2) + $el + "$E[K")
        if ($skip) {
            if ($st.Av) { try { Start-Process -FilePath "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" -ArgumentList '-Scan -Cancel' -WindowStyle Hidden -Wait } catch {} }
            try { if ($S.Live.Proc) { $S.Live.Proc.Kill() } } catch {}
            $bs = $ps.BeginStop($null, $null); [void]$bs.AsyncWaitHandle.WaitOne(4000)
            break
        }
        Set-Progress ((($i - 1) + [Math]::Min(0.92, $sw.Elapsed.TotalSeconds / 3.0)) / $n * 100) $i $n
        Start-Sleep -Milliseconds 60; $f++
    }
    $out = $null
    if (-not $skip) {
        try { $out = $ps.EndInvoke($h) } catch { $fail = [string]$_.Exception.GetBaseException().Message }
        try { $ps.Dispose() } catch {}
    }
    $note = ''
    if ($out) { foreach ($o in $out) { $str = [string]$o; if ($str.StartsWith('§')) { $note = $str.Substring(1) } } }
    $el = $C.D + ('{0,7:0.0} s' -f $sw.Elapsed.TotalSeconds) + $R
    $mark = $C.Ok + $C.Bold + '√'
    if ($scan) {
        $sv = 0
        # chaque etape finit par une note : pas de note = elle a plante
        if (-not $skip -and -not $fail -and -not $note) { $fail = 'Arrêt inattendu de l''étape' }
        foreach ($o in $out) { if ($o.SKFail) { $fail = $o.SKFail } elseif ($o.SKHit) { $o | Add-Member -NotePropertyName Cat -NotePropertyValue $st.L -Force; $S.Hits.Add($o); if ($o.Sev -gt $sv) { $sv = $o.Sev } } }
        if ($skip -or $fail) {
            $S.Missed = $S.Missed + 1; $note = 'passée'; if ($fail) { $note = 'échec' }; $sv = 2
            $S.Hits.Add([pscustomobject]@{ SKHit = $true; Sev = 1; T = 'Étape non terminée'; D = $fail; Tip = 'Relance l''analyse pour un résultat complet.'; Cat = $st.L })
        }
        if ($sv -eq 3) { $mark = $C.Er + $C.Bold + '×' } elseif ($sv -eq 2) { $mark = $C.Wa + $C.Bold + '!' }
    }
    $nt = ''; if ($note) { $nt = '  ' + $T.A2 + (Cut $note 24) + $R }
    [Console]::Write("`r" + $S.TPad + '  ' + $mark + $R + '  ' + $num + '  ' + $C.W + $lbl + $R + $el + $nt + "$E[K`n")
    $S.TL = $S.TL + 1
}
function Run-Task([string]$title, $steps) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $f0 = FreeMB; $r0 = 0; try { $r0 = [SKNative]::Mem()[1] } catch {}
    Task-Header $title
    $steps = @($steps); $n = $steps.Count
    for ($i = 0; $i -lt $n; $i++) { Invoke-Step $steps[$i] ($i + 1) $n }
    Set-Progress 100 $n $n
    $r1 = $r0; try { $r1 = [SKNative]::Mem()[1] } catch {}
    @{ Time = $sw.Elapsed.TotalSeconds; Freed = (FreeMB) - $f0; Ram = ($r0 - $r1) * 1024 }
}
function Wait-Return([switch]$Reboot) {
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    if ($Reboot) { $txt = '[Entrée] retour au menu      [R] redémarrer maintenant' } else { $txt = 'Appuie sur une touche pour revenir au menu' }
    $f = 0
    while (-not [Console]::KeyAvailable) {
        [Console]::Write("`r" + $S.TPad + '  ' + $T.Fg[($f * 6) % 64] + $Spin[$f % 4] + $R + '  ' + (Grad $txt (6400 - (($f * 2) % 6400)) 2) + "$E[K")
        Start-Sleep -Milliseconds 60; $f++
    }
    $k = [Console]::ReadKey($true)
    if ($Reboot -and [string]$k.Key -eq 'R') {
        [Console]::Write("`r" + $S.TPad + '  ' + $C.Wa + 'Redémarrer maintenant ? Enregistre ton travail avant.   ' + $C.W + $C.Bold + '[O] oui   [N] non' + $R + "$E[K")
        $k2 = [Console]::ReadKey($true)
        if ([string]$k2.KeyChar -eq 'o') {
            [Console]::Write("`r" + $S.TPad + '  ' + $C.Ok + 'Redémarrage dans 5 secondes...' + $R + "$E[K")
            shutdown.exe /r /t 5 2>&1 | Out-Null
            Start-Sleep -Seconds 6
            exit
        }
    }
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
}
function Do-Task([string]$Title, $Steps, [switch]$Space, [switch]$Ram, [switch]$Reboot, [string[]]$Extra) {
    $res = Run-Task $Title $Steps
    TL ''
    TL ($S.TPad + (Grad ('═' * $S.TBW) 0 1))
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ TERMINÉ' + $R + $C.D + ('  en {0:0.0} s' -f $res.Time) + $R)
    $parts = @()
    if ($Space) { $parts += $C.D + 'Espace disque libéré : ' + $C.W + $C.Bold + (Fmt $res.Freed) + $R }
    if ($Ram) { $parts += $C.D + 'RAM libérée : ' + $C.W + $C.Bold + (Fmt $res.Ram) + $R }
    if ($parts.Count -gt 0) { TL ($S.TPad + '  ' + ($parts -join ($C.D + '   ·   ' + $R))) }
    foreach ($x in $Extra) { if ($x) { TL ($S.TPad + '  ' + $x) } }
    if ($Reboot) { TL ($S.TPad + '  ' + $C.Wa + '♦ Redémarre ton PC pour appliquer tous les réglages.' + $R) }
    TL ''
    Wait-Return -Reboot:$Reboot
}

# ===== les etapes doptimisation =====
# chaque etape tourne dans son coin (en arriere plan) pour que la barre
# de progression bouge pendant ce temps. sinon ca freeze et cest moche.
# TODO: ptet laisser lutilisateur choisir quelles etapes il veut
$StRestore = @(
    @{ L = 'Point de restauration'; S = {
        Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0
        Enable-ComputerRestore -Drive 'C:\'
        Checkpoint-Computer -Description 'SK OPTIMIZER' -RestorePointType MODIFY_SETTINGS
        if ($?) { '§sauvegarde créée' } else { '§impossible (protection désactivée)' }
    } }
)
$StClean = @(
    @{ L = 'Fichiers temporaires'; S = { $b = FreeMB; Wipe $env:TEMP; Wipe "$env:SystemRoot\Temp"; '§' + (Fmt ((FreeMB) - $b)) } }
    @{ L = 'Cache Windows Update'; S = {
        $b = FreeMB
        Stop-Service wuauserv, bits -Force
        Wipe "$env:SystemRoot\SoftwareDistribution\Download"
        Delete-DeliveryOptimizationCache -Force
        Start-Service bits, wuauserv
        '§' + (Fmt ((FreeMB) - $b))
    } }
    @{ L = 'Miniatures, dumps et rapports d''erreurs'; S = {
        $b = FreeMB
        Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Explorer" -Filter 'thumbcache_*.db' -Force | Remove-Item -Force
        Wipe "$env:LOCALAPPDATA\CrashDumps"
        Wipe "$env:LOCALAPPDATA\Microsoft\Windows\WER"
        Wipe "$env:ProgramData\Microsoft\Windows\WER\ReportArchive"
        Wipe "$env:ProgramData\Microsoft\Windows\WER\ReportQueue"
        Wipe "$env:LOCALAPPDATA\Roblox\logs"
        '§' + (Fmt ((FreeMB) - $b))
    } }
    @{ L = 'Corbeille'; S = { $b = FreeMB; Clear-RecycleBin -Force; '§' + (Fmt ((FreeMB) - $b)) } }
    @{ L = 'Cache DNS'; S = { Clear-DnsClientCache; ipconfig /flushdns 2>&1 | Out-Null; '§vidé' } }
)
$StGaming = @(
    @{ L = 'Plan d''alimentation SK Performance'; S = {
        $g = '99999999-9999-9999-9999-999999999999'
        $list = powercfg /list 2>&1 | Out-String
        if ($list -notmatch $g) { powercfg -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 $g 2>&1 | Out-Null }
        powercfg -changename $g 'SK Performance' 'Plan cree par SK OPTIMIZER' 2>&1 | Out-Null
        powercfg /setactive $g 2>&1 | Out-Null
        $act = powercfg /getactivescheme 2>&1 | Out-String
        if ($act -match $g) { $msg = '§SK Performance actif' }
        else {
            powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c 2>&1 | Out-Null
            $act = powercfg /getactivescheme 2>&1 | Out-String
            if ($act -match '8c5e7fda') { $msg = '§Performances élevées' } else { $msg = '§non dispo sur ce PC' }
        }
        powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0 2>&1 | Out-Null
        powercfg /setactive SCHEME_CURRENT 2>&1 | Out-Null
        $msg
    } }
    @{ L = 'Mode Jeu activé, Game DVR coupé'; S = {
        Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1
        Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1
        Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
    } }
    @{ L = 'Planification GPU accélérée'; S = { Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 2; '§actif au redémarrage' } }
    @{ L = 'Priorité CPU / GPU aux jeux'; S = {
        $p = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        Reg $p 'SystemResponsiveness' 10
        Reg "$p\Tasks\Games" 'GPU Priority' 8
        Reg "$p\Tasks\Games" 'Priority' 6
        Reg "$p\Tasks\Games" 'Scheduling Category' 'High' 'String'
        Reg "$p\Tasks\Games" 'SFIO Priority' 'High' 'String'
    } }
    @{ L = 'Applis en arrière-plan coupées'; S = { Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1 } }
    @{ L = 'Effets visuels allégés'; S = {
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0
        Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String'
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0
        Reg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '0' 'String'
    } }
    @{ L = 'Souris : accélération désactivée'; S = {
        Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'
        Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'
        Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'
        '§visée 1:1'
    } }
)
$StRam = @(
    @{ L = 'Libération de la mémoire inutilisée'; S = {
        $b = [SKNative]::Mem()[1]
        Get-Process | ForEach-Object { try { [void][SKNative]::EmptyWorkingSet($_.Handle) } catch {} }
        Start-Sleep -Milliseconds 400
        $a = [SKNative]::Mem()[1]
        '§' + (Fmt (($b - $a) * 1024)) + ' libérés'
    } }
)
$StNet = @(
    @{ L = 'Cache DNS vidé et ré-enregistré'; S = { Clear-DnsClientCache; ipconfig /flushdns 2>&1 | Out-Null; ipconfig /registerdns 2>&1 | Out-Null } }
    @{ L = 'Réglages TCP (autotuning, RSS)'; S = {
        netsh int tcp set global autotuninglevel=normal 2>&1 | Out-Null
        netsh int tcp set global rss=enabled 2>&1 | Out-Null
        netsh int tcp set global timestamps=disabled 2>&1 | Out-Null
    } }
    @{ L = 'Bridage réseau multimédia supprimé'; S = { Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1 } }
    @{ L = 'Algorithme de Nagle désactivé'; S = {
        $n = 0
        Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' | ForEach-Object {
            Reg $_.PSPath 'TcpAckFrequency' 1; Reg $_.PSPath 'TCPNoDelay' 1; $n++
        }
        '§' + $n + ' cartes réseau'
    } }
)
$StPrivacy = @(
    @{ L = 'Services de télémétrie arrêtés'; S = {
        foreach ($s in 'DiagTrack', 'dmwappushservice') { Stop-Service $s -Force; Set-Service $s -StartupType Disabled }
    } }
    @{ L = 'Collecte de données au minimum'; S = {
        Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
    } }
    @{ L = 'Pubs et suggestions coupées'; S = {
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
        $c = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        foreach ($v in 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled') { Reg $c $v 0 }
    } }
)
$StRepair = @(
    @{ L = 'DISM : réparation de l''image Windows'; S = {
        DISM /Online /Cleanup-Image /RestoreHealth 2>&1 | Out-Null
        if ($LASTEXITCODE -eq 0) { '§image saine' } else { '§code ' + $LASTEXITCODE }
    } }
    @{ L = 'SFC : vérification des fichiers'; S = {
        $o = (sfc /scannow 2>&1 | Out-String) -replace "`0", ''
        if ($o -match 'pas pu|unable to fix') { '§fichiers non réparables' }
        elseif ($o -match 'aucune violation|did not find') { '§aucun problème' }
        elseif ($o -match 'r.par|repaired') { '§fichiers réparés' }
        else { '§terminé' }
    } }
)
$StDisk = @(
    @{ L = 'Optimisation du disque C: (TRIM/défrag)'; S = { Optimize-Volume -DriveLetter C; '§terminé' } }
    @{ L = 'Nettoyage des composants Windows'; S = { $b = FreeMB; Dism /Online /Cleanup-Image /StartComponentCleanup 2>&1 | Out-Null; '§' + (Fmt ((FreeMB) - $b)) } }
    @{ L = 'Hibernation désactivée'; S = { $b = FreeMB; powercfg -h off 2>&1 | Out-Null; '§' + (Fmt ((FreeMB) - $b)) } }
)
$StUndo = @(
    @{ L = 'Plan d''alimentation Équilibré'; S = {
        powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e 2>&1 | Out-Null
        powercfg -delete 99999999-9999-9999-9999-999999999999 2>&1 | Out-Null
    } }
    @{ L = 'Effets visuels, Game DVR, arrière-plan'; S = {
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 1
        Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1' 'String'
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 1
        Reg 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '400' 'String'
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 0
        Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 1
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 1
    } }
    @{ L = 'Priorités système par défaut'; S = {
        $p = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
        Reg $p 'SystemResponsiveness' 20
        Reg $p 'NetworkThrottlingIndex' 10
        Reg "$p\Tasks\Games" 'GPU Priority' 8
        Reg "$p\Tasks\Games" 'Priority' 2
        Reg "$p\Tasks\Games" 'Scheduling Category' 'Medium' 'String'
        Reg "$p\Tasks\Games" 'SFIO Priority' 'Normal' 'String'
        UnReg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    } }
    @{ L = 'Souris : accélération par défaut'; S = {
        Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '1' 'String'
        Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '6' 'String'
        Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '10' 'String'
    } }
    @{ L = 'Réseau : Nagle et DNS automatiques'; S = {
        Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces' | ForEach-Object { UnReg $_.PSPath 'TcpAckFrequency'; UnReg $_.PSPath 'TCPNoDelay' }
        Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | ForEach-Object { Set-DnsClientServerAddress -InterfaceIndex $_.ifIndex -ResetServerAddresses }
        Clear-DnsClientCache
    } }
    @{ L = 'Hibernation et télémétrie réactivées'; S = {
        powercfg -h on 2>&1 | Out-Null
        Set-Service DiagTrack -StartupType Automatic; Start-Service DiagTrack
        Set-Service dmwappushservice -StartupType Manual
        UnReg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry'
        Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 1
    } }
)

# ------------------------------------------------------------------
#  Test de ping en direct
# ------------------------------------------------------------------
$MsCols = @((RGB 60 255 140), (RGB 170 255 60), (RGB 255 215 0), (RGB 255 140 0), (RGB 255 60 70))
function Ms-Col([double]$ms) {
    if ($ms -lt 0) { return $C.Er }
    $th = @(20, 45, 80, 130)
    for ($i = 0; $i -lt 4; $i++) { if ($ms -lt $th[$i]) { return $MsCols[$i] } }
    $MsCols[4]
}
function Ping-Stats($v) {
    $ok = @($v | Where-Object { $_ -ge 0 })
    $loss = 0; if ($v.Count -gt 0) { $loss = ($v.Count - $ok.Count) / $v.Count * 100 }
    if ($ok.Count -eq 0) { return @{ Avg = -1; Min = -1; Max = -1; Jit = 0; Loss = $loss } }
    $m = $ok | Measure-Object -Average -Minimum -Maximum
    $j = 0; for ($i = 1; $i -lt $ok.Count; $i++) { $j += [Math]::Abs($ok[$i] - $ok[$i - 1]) }
    if ($ok.Count -gt 1) { $j = $j / ($ok.Count - 1) }
    @{ Avg = $m.Average; Min = $m.Minimum; Max = $m.Maximum; Jit = $j; Loss = $loss }
}
function Draw-PingTarget($tgt, [int]$row, [int]$rounds) {
    $st = Ping-Stats $tgt.V
    $last = -1; if ($tgt.V.Count -gt 0) { $last = $tgt.V[$tgt.V.Count - 1] }
    if ($last -ge 0) { $ls = (Ms-Col $last) + $C.Bold + ('{0} ms' -f $last) } else { $ls = $C.Er + 'perdu' }
    $l1 = $S.TPad + '  ' + $T.A1 + '♦ ' + $C.W + $C.Bold + $tgt.N.PadRight(20) + $R + $C.D + ([string]$tgt.H).PadRight(18) + 'dernier : ' + $R + $ls + $R
    $cells = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $rounds; $i++) {
        if ($i -lt $tgt.V.Count) {
            $v = $tgt.V[$i]
            if ($v -ge 0) { [void]$cells.Append((Ms-Col $v) + '█') } else { [void]$cells.Append($C.Er + '×') }
        } else { [void]$cells.Append($C.DD + '░') }
    }
    if ($st.Avg -ge 0) {
        $stats = (Ms-Col $st.Avg) + $C.Bold + ('{0,4:0} ms' -f $st.Avg) + $R + $C.D + ('  ·  min {0:0}  max {1:0}  ·  gigue {2:0}  ·  perte ' -f $st.Min, $st.Max, $st.Jit) + $R
    } elseif ($tgt.G) { $stats = $C.D + 'ne répond pas au ping (normal sur certaines box)  ·  perte ' + $R }
    else { $stats = $C.Er + 'pas de réponse' + $C.D + '  ·  perte ' + $R }
    if ($st.Loss -gt 0) { $lc = $C.Er } else { $lc = $C.Ok }
    $stats += $lc + ('{0:0} %' -f $st.Loss) + $R
    Put-At $row $l1
    Put-At ($row + 1) ($S.TPad + '    ' + $cells.ToString() + $R + '   ' + $stats)
}
function Show-Ping {
    Task-Header 'TEST DE PING EN DIRECT'
    $tg = New-Object System.Collections.Generic.List[object]
    $gw = $null
    try { $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop | Sort-Object RouteMetric | Select-Object -First 1).NextHop } catch {}
    if ($gw -and $gw -ne '0.0.0.0') { $tg.Add(@{ N = 'Ta box / routeur'; H = $gw; G = $true; V = (New-Object System.Collections.Generic.List[int]) }) }
    foreach ($p in @(@('Cloudflare', '1.1.1.1'), @('Google', '8.8.8.8'), @('Quad9', '9.9.9.9'))) {
        $tg.Add(@{ N = $p[0]; H = $p[1]; G = $false; V = (New-Object System.Collections.Generic.List[int]) })
    }
    $rounds = 20
    $row0 = $S.TL
    foreach ($tgt in $tg) { TL ''; TL ''; TL '' }
    $vrow = $S.TL; TL ''; TL ''; TL ''
    for ($k = 0; $k -lt $tg.Count; $k++) { Draw-PingTarget $tg[$k] ($row0 + $k * 3) $rounds }
    $pinger = New-Object System.Net.NetworkInformation.Ping
    for ($rr = 0; $rr -lt $rounds; $rr++) {
        for ($k = 0; $k -lt $tg.Count; $k++) {
            $tgt = $tg[$k]; $ms = -1
            $dead = ($tgt.V.Count -ge 3) -and (@($tgt.V | Where-Object { $_ -ge 0 }).Count -eq 0)
            if (-not $dead) {
                try { $rep = $pinger.Send([string]$tgt.H, 800); if ([string]$rep.Status -eq 'Success') { $ms = [int]$rep.RoundtripTime } } catch {}
            }
            $tgt.V.Add($ms)
            Draw-PingTarget $tgt ($row0 + $k * 3) $rounds
        }
        Set-Progress (($rr + 1) / $rounds * 100) ($rr + 1) $rounds
        Start-Sleep -Milliseconds 120
    }
    $best = -1; $lossSum = 0; $nPub = 0
    foreach ($tgt in $tg) {
        if ($tgt.G) { continue }
        $st = Ping-Stats $tgt.V; $nPub++; $lossSum += $st.Loss
        if ($st.Avg -ge 0 -and ($best -lt 0 -or $st.Avg -lt $best)) { $best = $st.Avg }
    }
    $lossAvg = $lossSum / [Math]::Max(1, $nPub)
    if ($best -lt 0) { $q = 'AUCUNE CONNEXION'; $qc = $C.Er }
    elseif ($best -lt 30) { $q = 'EXCELLENTE'; $qc = $MsCols[0] }
    elseif ($best -lt 60) { $q = 'BONNE'; $qc = $MsCols[1] }
    elseif ($best -lt 100) { $q = 'MOYENNE'; $qc = $MsCols[2] }
    else { $q = 'MAUVAISE'; $qc = $MsCols[4] }
    $extra = ''; if ($best -ge 0) { $extra = '   (meilleur ping : {0:0} ms)' -f $best }
    Put-At $vrow ($S.TPad + '  ' + $C.W + 'Ta connexion : ' + $qc + $C.Bold + $q + $R + $C.D + $extra + $R)
    $tip = $C.Ok + '√ Rien d''anormal côté connexion.'
    foreach ($tgt in $tg) {
        if ($tgt.G) { $gs = Ping-Stats $tgt.V; if ($gs.Avg -gt 8 -or $gs.Jit -gt 6) { $tip = $C.Wa + '! Liaison PC → box lente : passe en câble Ethernet ou rapproche-toi du Wi-Fi.' } }
    }
    if ($lossAvg -gt 0) { $tip = $C.Er + '! Paquets perdus : redémarre ta box et coupe les téléchargements en jeu.' }
    Put-At ($vrow + 1) ($S.TPad + '  ' + $tip + $R)
    Wait-Return
}

# ------------------------------------------------------------------
#  DNS rapides (test de vitesse + application)
# ------------------------------------------------------------------
function Dns-Line($d, [double]$bestMs, [bool]$isBest, [bool]$testing, [int]$f = 0) {
    $name = $T.A1 + '♦ ' + $C.W + $C.Bold + ([string]$d.N).PadRight(16) + $R + $C.D + ([string]$d.A[0]).PadRight(17) + $R
    if ($testing) { return $S.TPad + '  ' + $name + $T.Fg[($f * 8) % 64] + $Spin[$f % 4] + $R + $C.D + '  test en cours...' + $R }
    if ($d.Ms -lt 0) { return $S.TPad + '  ' + $name + $C.Er + 'pas de réponse' + $R }
    $len = 18; $fill = $len
    if ($bestMs -gt 0 -and $d.Ms -gt 0) { $fill = [int][Math]::Round($len * $bestMs / $d.Ms) }
    $col = Ms-Col ($d.Ms / 2)
    $bar = $col + ('█' * $fill) + $C.DD + ('░' * ($len - $fill)) + $R
    $tag = ''; if ($isBest) { $tag = '   ' + $C.Ok + $C.Bold + '◄ le plus rapide' + $R }
    $S.TPad + '  ' + $name + $bar + '  ' + $col + $C.Bold + ('{0,5:0} ms' -f $d.Ms) + $R + $tag
}
function Show-Dns {
    Task-Header 'DNS RAPIDES'
    $list = New-Object System.Collections.Generic.List[object]
    $list.Add(@{ N = 'Cloudflare'; A = @('1.1.1.1', '1.0.0.1'); Ms = -1 })
    $list.Add(@{ N = 'Google'; A = @('8.8.8.8', '8.8.4.4'); Ms = -1 })
    $list.Add(@{ N = 'Quad9'; A = @('9.9.9.9', '149.112.112.112'); Ms = -1 })
    $cur = $null
    try {
        $cur = @(Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses.Count -gt 0 -and $_.InterfaceAlias -notmatch 'Loopback|vEthernet|VirtualBox|VMware|Bluetooth' })[0].ServerAddresses[0]
    } catch {}
    $known = @('1.1.1.1', '1.0.0.1', '8.8.8.8', '8.8.4.4', '9.9.9.9', '149.112.112.112')
    if ($cur -and ($known -notcontains $cur)) { $list.Add(@{ N = 'Actuel (box)'; A = @($cur); Ms = -1 }) }
    TL ($S.TPad + '  ' + $C.D + 'Temps de réponse de chaque serveur DNS (le plus bas est le mieux) :' + $R)
    TL ''
    $row0 = $S.TL
    foreach ($d in $list) { TL '' }
    TL ''
    $doms = @('roblox.com', 'google.com', 'discord.com', 'youtube.com')
    try { Resolve-DnsName -Name 'example.com' -Server '1.1.1.1' -DnsOnly -QuickTimeout -ErrorAction Stop | Out-Null } catch {}
    $total = $list.Count * $doms.Count; $done = 0; $f = 0
    for ($k = 0; $k -lt $list.Count; $k++) {
        $d = $list[$k]; $times = New-Object System.Collections.Generic.List[double]
        foreach ($dom in $doms) {
            Put-At ($row0 + $k) (Dns-Line $d -1 $false $true $f); $f++
            $sw = [Diagnostics.Stopwatch]::StartNew(); $ok = $true
            try { Resolve-DnsName -Name $dom -Server $d.A[0] -Type A -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop | Out-Null } catch { $ok = $false }
            $sw.Stop(); if ($ok) { $times.Add($sw.Elapsed.TotalMilliseconds) }
            $done++; Set-Progress ($done / $total * 100) $done $total
        }
        if ($times.Count -gt 0) {
            $arr = $times.ToArray(); [Array]::Sort($arr)
            $take = [Math]::Min(3, $arr.Length); $sum = 0
            for ($q = 0; $q -lt $take; $q++) { $sum += $arr[$q] }
            $d.Ms = $sum / $take
        }
        Put-At ($row0 + $k) (Dns-Line $d -1 $false $false)
    }
    $best = $null
    foreach ($d in $list) { if ($d.Ms -ge 0 -and ($null -eq $best -or $d.Ms -lt $best.Ms)) { $best = $d } }
    $bestMs = -1; if ($best) { $bestMs = $best.Ms }
    for ($k = 0; $k -lt $list.Count; $k++) { Put-At ($row0 + $k) (Dns-Line $list[$k] $bestMs ([object]::ReferenceEquals($list[$k], $best)) $false) }
    $opt = $C.D + '[' + $T.A1 + $C.Bold + '1' + $R + $C.D + '] ' + $C.W + 'Cloudflare   ' + $C.D + '[' + $T.A1 + $C.Bold + '2' + $R + $C.D + '] ' + $C.W + 'Google   ' + $C.D + '[' + $T.A1 + $C.Bold + '3' + $R + $C.D + '] ' + $C.W + 'Quad9   ' + $C.D + '[' + $T.A1 + $C.Bold + '4' + $R + $C.D + '] ' + $C.W + 'Automatique   ' + $C.D + '[' + $C.Er + $C.Bold + '0' + $R + $C.D + '] ' + $C.W + 'Retour' + $R
    TL ($S.TPad + '  ' + $opt)
    TL ''
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $ch = ''
    while ($ch -notin @('1', '2', '3', '4', '0')) {
        $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar
        if ([string]$k.Key -eq 'Escape') { $ch = '0' }
    }
    if ($ch -eq '0') { return }
    $addrs = $null; $nm = 'Automatique'
    if ($ch -ne '4') { $sel = $list[[int]$ch - 1]; $addrs = $sel.A; $nm = $sel.N }
    $ads = @(Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Hyper-V|VirtualBox|VMware|TAP|WireGuard|Tailscale|Loopback' })
    foreach ($a in $ads) {
        if ($addrs) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $addrs }
        else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses }
    }
    Clear-DnsClientCache
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ DNS ' + $nm + ' appliqué' + $R + $C.D + ' sur : ' + $C.W + (Cut (($ads | ForEach-Object { $_.Name }) -join ', ') 50) + $R)
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  Applis au demarrage
# ------------------------------------------------------------------
function Show-Startup {
    Task-Header 'APPLIS AU DÉMARRAGE' -NoBar
    $items = @(Get-CimInstance Win32_StartupCommand | Sort-Object Name)
    $appr = @{}
    $base = 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\'
    foreach ($k in @("HKCU:\$($base)Run", "HKCU:\$($base)StartupFolder", "HKLM:\$($base)Run", "HKLM:\$($base)Run32", "HKLM:\$($base)StartupFolder")) {
        $p = Get-ItemProperty -LiteralPath $k -ErrorAction SilentlyContinue
        if ($p) { foreach ($prop in $p.PSObject.Properties) { if ($prop.Value -is [byte[]]) { $appr[$prop.Name] = (($prop.Value[0] -band 1) -eq 0) } } }
    }
    $on = 0
    if ($items.Count -eq 0) { TL ($S.TPad + '  ' + $C.D + 'Aucune appli trouvée.' + $R) }
    foreach ($it in ($items | Select-Object -First 22)) {
        $en = $true
        if ($appr.ContainsKey($it.Name)) { $en = $appr[$it.Name] } elseif ($appr.ContainsKey($it.Name + '.lnk')) { $en = $appr[$it.Name + '.lnk'] }
        if ($en) { $on++; $dot = $C.Ok + '●'; $state = $C.Ok + 'activée   ' } else { $dot = $C.DD + '○'; $state = $C.D + 'désactivée' }
        TL ($S.TPad + '  ' + $dot + $R + '  ' + $C.W + (Cut ([string]$it.Name) 40).PadRight(42) + $R + $state + $R + $C.D + '   ' + (Cut ([string]$it.User) 22) + $R)
    }
    TL ''
    TL ($S.TPad + '  ' + $T.A1 + $C.Bold + $on + $R + $C.W + ' applis se lancent avec Windows. Moins il y en a, plus le PC démarre vite.' + $R)
    TL ($S.TPad + '  ' + $C.D + 'Le Gestionnaire des tâches s''ouvre : onglet Démarrage, clic droit sur une appli, Désactiver.' + $R)
    TL ''
    Start-Process taskmgr.exe -ArgumentList '/0 /startup'
    Wait-Return
}

# ------------------------------------------------------------------
#  Booster un jeu lance
# ------------------------------------------------------------------
function Prio-Fr([string]$p) {
    switch ($p) { 'Normal' { 'Normale' } 'High' { 'Haute' } 'AboveNormal' { 'Au-dessus' } 'BelowNormal' { 'En dessous' } 'Idle' { 'Basse' } 'RealTime' { 'Temps réel' } default { '?' } }
}
function Show-Game {
    Task-Header 'BOOSTER UN JEU LANCÉ' -NoBar
    $games = 'Roblox|Fortnite|VALORANT|cs2|csgo|GTA5|GTAV|javaw|Minecraft|r5apex|League of Legends|RainbowSix|RocketLeague|Overwatch|eldenring|FC2\d|FIFA|Palworld|cod|Warzone|destiny2|Brawlhalla|Genshin|ZenlessZoneZero|StarRail|Terraria|RustClient|DayZ|TslGame|EscapeFromTarkov|dota2|Cyberpunk2077|bf\d|Marvel|Apex'
    $skip = '^(explorer|ApplicationFrameHost|TextInputHost|SystemSettings|powershell|pwsh|cmd|WindowsTerminal|OpenConsole|conhost|Taskmgr|ShellExperienceHost|SearchHost|StartMenuExperienceHost|LockApp|Widgets|SecurityHealthSystray|Claude)$'
    $procs = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -notmatch $skip } |
        Sort-Object @{ Expression = { [int]($_.ProcessName -match $games) }; Descending = $true }, @{ Expression = 'WorkingSet64'; Descending = $true } |
        Select-Object -First 9)
    if ($procs.Count -eq 0) {
        TL ($S.TPad + '  ' + $C.Wa + 'Aucun programme ouvert trouvé. Lance ton jeu, puis reviens ici.' + $R)
        TL ''
        Wait-Return; return
    }
    TL ($S.TPad + '  ' + $C.D + 'Programmes ouverts (' + $C.Wa + '♦' + $C.D + ' = jeu reconnu) :' + $R)
    TL ''
    $tw = [Math]::Max(0, [Math]::Min(28, $S.TBW - 62))
    for ($i = 0; $i -lt $procs.Count; $i++) {
        $p = $procs[$i]
        if ($p.ProcessName -match $games) { $mk = $C.Wa + '♦' } else { $mk = ' ' }
        $pr = '?'; try { $pr = Prio-Fr ([string]$p.PriorityClass) } catch {}
        $ttl = (Cut ([string]$p.MainWindowTitle) $tw).PadRight($tw)
        TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + ($i + 1) + $R + $C.D + '] ' + $mk + $R + ' ' + $C.W + (Cut $p.ProcessName 22).PadRight(23) + $R + $C.D + $ttl + ' ' + $R + $C.W + ('{0,5:0.0} Go' -f ($p.WorkingSet64 / 1GB)) + $R + $C.D + '   priorité ' + $T.A2 + $pr + $R)
    }
    TL ''
    TL ($S.TPad + '  ' + $C.W + 'Tape le numéro du jeu à booster' + $C.D + '   (Échap = retour)' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $idx = -1
    while ($idx -lt 0) {
        $k = [Console]::ReadKey($true)
        if ([string]$k.Key -eq 'Escape') { return }
        $n = 0; if ([int]::TryParse([string]$k.KeyChar, [ref]$n) -and $n -ge 1 -and $n -le $procs.Count) { $idx = $n - 1 }
    }
    $p = $procs[$idx]
    TL ''
    $ok = $false
    try { $p.PriorityClass = [System.Diagnostics.ProcessPriorityClass]::High; $ok = $true } catch {}
    if ($ok) { TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ ' + $p.ProcessName + ' passe en priorité HAUTE' + $R + $C.D + ' (jusqu''à sa fermeture)' + $R) }
    else { TL ($S.TPad + '  ' + $C.Er + '× Priorité refusée : l''anti-triche du jeu protège son processus.' + $R) }
    $path = $null; try { $path = $p.Path } catch {}
    if ($path) {
        Reg 'HKCU:\Software\Microsoft\DirectX\UserGpuPreferences' $path 'GpuPreference=2;' 'String'
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Carte graphique « haute performance » forcée' + $R + $C.D + ' pour ce jeu (permanent)' + $R)
    }
    TL ''
    Wait-Return
}

# ===== ANALYSE PC =====
# la grosse partie : secu, integrité de windows, santé du matos.
# attention ca supprime RIEN tout seul, ya que defender qui met en
# quarantaine ce qu'il considere comme un virus. moi je fais que regarder.
# gravité : 3 = grave, 2 = a check, 1 = juste pour info
# (cette partie ma pris un temps fou a faire bien)
$ScanLib = @'
function Hit([int]$Sev, [string]$Title, [string]$Detail = '', [string]$Tip = '') { $Detail = $Detail.Replace([string][char]0x202E, '<nom inversé>'); if ($Detail.Length -gt 400) { $Detail = $Detail.Substring(0, 400) + '…' }; [pscustomobject]@{ SKHit = $true; Sev = $Sev; T = $Title; D = $Detail; Tip = $Tip } }
function Fail([string]$m) { [pscustomobject]@{ SKFail = $m }; '§échec' }
function Cap($hits, [string]$what, [int]$max = 30) {
    $l = @($hits | Where-Object { $_ } | Sort-Object { -$_.Sev })
    $l | Select-Object -First $max
    if ($l.Count -gt $max) { Hit ($l[$max].Sev) ('... et ' + ($l.Count - $max) + ' autres : ' + $what) }
}
function Note($hits, [string]$ok) { $n = @($hits | Where-Object { $_ -and $_.Sev -ge 2 }).Count; if ($n) { '§' + $n + ' à voir' } else { '§' + $ok } }
$Win = $env:SystemRoot.TrimEnd('\')
$SysNames = '^(svchost|lsass|csrss|winlogon|services|smss|wininit|explorer|taskhostw|spoolsv|dwm|conhost|RuntimeBroker|sihost|ctfmon|fontdrvhost)\.exe$'
$DblExt = '\.(pdf|docx?|xlsx?|pptx?|jpe?g|png|gif|txt|mp[34]|avi|mkv|zip|rar|csv)\s*\.(exe|scr|com|pif|bat|cmd|vbs|js|hta|ps1)$'
$RatNames = '(?i)^(njrat|asyncrat|dcrat|quasar.?(client|rat)|remcos|nanocore|venomrat|xworm|darkcomet|orcusrat|limerat)'
$RemoteTools = '(?i)^(AnyDesk|TeamViewer|TeamViewer_Service|rustdesk|ScreenConnect.*|client32|UltraViewer.*|Supremo.*|AeroAdmin|Ammyy.*|AA_v3|winvnc|tvnserver|rutserv|rfusclient|LogMeIn|dwagent|dwagsvc|remoting_host|MeshAgent|atera.*|SRService)$'
function Sig([string]$p) {
    $k = $p.ToLowerInvariant()
    if ($Live.Sig.ContainsKey($k)) { return $Live.Sig[$k] }
    $a = Get-AuthenticodeSignature -LiteralPath $p
    $o = @{ S = [string]$a.Status; By = '' }
    if ($a.SignerCertificate) { $o.By = $a.SignerCertificate.GetNameInfo('SimpleName', $false) }
    $Live.Sig[$k] = $o
    $o
}
function Risky([string]$p) {
    $d = [IO.Path]::GetDirectoryName($p)
    if ($p -match '\\(Temp|Tmp|\$Recycle\.Bin|PerfLogs)\\' -or $p -match '^[A-Z]:\\Users\\Public\\') { return $true }
    @($env:APPDATA, $env:LOCALAPPDATA, $env:ProgramData, $env:USERPROFILE) -contains $d
}
function UserDir([string]$p) { ($p -match '\\AppData\\|^[A-Z]:\\(ProgramData|Users)\\') -or (Risky $p) }
# Programme qui tourne ou qui se lance tout seul
function Judge([string]$p, [string]$ctx) {
    if (-not $p -or -not [IO.File]::Exists($p)) { return }
    $n = [IO.Path]::GetFileName($p)
    if ($n.IndexOf([char]0x202E) -ge 0 -or $n -match $DblExt) { Hit 3 "Nom de fichier piégé ($ctx)" $p 'Ne l''ouvre pas et lance l''analyse complète.'; return }
    if ($n -match $RatNames) { Hit 3 "Nom de RAT connu ($ctx)" $p 'Coupe Internet puis lance l''analyse hors ligne [H].'; return }
    $g = Sig $p
    if ($n -match $SysNames -and -not $p.StartsWith($Win + '\', 'OrdinalIgnoreCase') -and -not ($g.S -eq 'Valid' -and $g.By -match 'Microsoft')) {
        Hit 3 "Faux programme Windows ($ctx)" $p 'Un vrai fichier système se trouve dans C:\Windows. Lance l''analyse hors ligne [H].'; return
    }
    if ($g.S -eq 'HashMismatch') { Hit 2 "Programme modifié depuis sa signature ($ctx)" $p 'Fichier endommagé, patché ou infecté : réinstalle-le depuis le site officiel.'; return }
    if ($g.S -eq 'Valid') { return }
    $hid = ([IO.File]::GetAttributes($p) -band [IO.FileAttributes]::Hidden) -ne 0
    if ($hid -and (UserDir $p)) { Hit 3 "Programme caché et non signé ($ctx)" $p 'Très typique d''un RAT : fais-le vérifier sur virustotal.com.' }
    elseif (Risky $p) { Hit 2 "Programme non signé dans un dossier sensible ($ctx)" $p 'Si tu ne le connais pas, vérifie-le sur virustotal.com.' }
    elseif (UserDir $p) { Hit 1 "Programme non signé ($ctx)" $p 'Souvent normal (petites applis), à vérifier si tu ne le connais pas.' }
}
function Exe-Of([string]$cmd) {
    $c = [Environment]::ExpandEnvironmentVariables($cmd).Trim() -replace '^\\\?\?\\', '' -replace '^\\SystemRoot\\', ($Win + '\') -replace '^System32\\', ($Win + '\System32\')
    if ($c -match '^"([^"]+)"') { $c = $Matches[1] }
    else {
        $w = $c -split ' '; $acc = ''
        foreach ($x in $w) {
            $acc = ($acc + ' ' + $x).Trim()
            foreach ($t in @($acc, ($acc + '.exe'))) { if ($t -match '^[A-Z]:\\' -and [IO.File]::Exists($t)) { return $t } }
        }
        $c = $w[0]
    }
    if ($c -match '^[A-Z]:\\') { return $c }
    $g = Get-Command $c -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($g) { return $g.Path }
    $c
}
function Judge-Cmd([string]$cmd, [string]$ctx) {
    if (-not $cmd) { return }
    if ($cmd -match '(powershell|pwsh|cmd|wscript|cscript|mshta|regsvr32|rundll32|certutil|bitsadmin)(\.exe)?\b') {
        $tip = 'Une commande cachée au démarrage est typique d''un malware.'
        if ($cmd -match '\s-e(nc|ncodedcommand|c)?\s+[A-Za-z0-9+/=]{40,}' -or $cmd -match '(mshta|regsvr32).*https?:') { Hit 3 "Commande camouflée ($ctx)" $cmd $tip }
        elseif ($cmd -match 'https?://') { Hit 3 "Commande qui télécharge ($ctx)" $cmd $tip }
        elseif ($cmd -match '-w(indowstyle)?\s+h(idden)?\b' -or $cmd -match '\\(AppData|Temp|Public|ProgramData)\\[^"]*\.(vbs|vbe|js|jse|ps1|bat|cmd|hta)') { Hit 2 "Script lancé en douce ($ctx)" $cmd 'Vérifie que ce script vient d''une appli que tu connais.' }
    }
    Judge (Exe-Of $cmd) $ctx
}
function Run-Exe([string]$exe, [string]$arg) {
    $si = New-Object System.Diagnostics.ProcessStartInfo $exe, $arg
    $si.UseShellExecute = $false; $si.CreateNoWindow = $true; $si.RedirectStandardOutput = $true
    $p = [System.Diagnostics.Process]::Start($si); $Live.Proc = $p
    $t = $p.StandardOutput.ReadToEndAsync()
    while (-not $p.HasExited) { Start-Sleep -Milliseconds 200 }
    $Live.Proc = $null
    @{ Code = $p.ExitCode; Out = ($t.Result -replace "`0", '') }
}
function MpCmd {
    $d = Get-ChildItem "$env:ProgramData\Microsoft\Windows Defender\Platform" -Directory | Where-Object { $_.Name -match '^\d' -and (Test-Path "$($_.FullName)\MpCmdRun.exe") } | Sort-Object { [version]($_.Name -replace '-.*', '') } | Select-Object -Last 1
    if ($d) { "$($d.FullName)\MpCmdRun.exe" } else { "$env:ProgramFiles\Windows Defender\MpCmdRun.exe" }
}
function Events([hashtable]$f) { $f.StartTime = (Get-Date).AddDays(-30); @(Get-WinEvent -FilterHashtable $f -MaxEvents 200 -ErrorAction SilentlyContinue) }
'@

$StScanSec = @(
    @{ Scan = $true; L = 'Antivirus et pare-feu'; S = {
        $h = @()
        $m = Get-MpComputerStatus
        $other = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntivirusProduct | Where-Object { $_.displayName -notmatch 'Defender' } | ForEach-Object { $_.displayName })
        if (-not $m -or -not $m.AntivirusEnabled) {
            if ($other.Count) { $h += Hit 1 'Antivirus tiers installé' ($other -join ', ') 'Lance aussi une analyse complète avec lui.' }
            else { $h += Hit 3 'Aucun antivirus actif' '' 'Réactive Microsoft Defender dans Sécurité Windows.' }
        } else {
            if (-not $m.RealTimeProtectionEnabled -and -not $other.Count) { $h += Hit 3 'Protection en temps réel coupée' '' 'Sécurité Windows > Protection contre les virus > Gérer les paramètres.' }
            if (-not $m.IsTamperProtected -and -not $other.Count) { $h += Hit 2 'Protection contre les falsifications coupée' 'Un malware peut désactiver Defender.' 'Active-la dans Sécurité Windows.' }
        }
        $p = Get-MpPreference
        foreach ($x in @($p.ExclusionPath) + @($p.ExclusionProcess) + @($p.ExclusionExtension)) {
            if (-not $x -or $x -match '^N/A') { continue }
            $sev = 2; if ($x -match '^[A-Z]:\\?$|\\(Temp|AppData|Roaming|Local|Public|ProgramData|Users)\\?$|^\.?(exe|dll|ps1|bat|vbs)$') { $sev = 3 }
            $h += Hit $sev 'Exclusion dans Defender (zone jamais analysée)' $x 'Les malwares s''ajoutent ici : supprime l''exclusion si elle ne vient pas de toi.'
        }
        foreach ($k in 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender', 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection') {
            $v = Get-ItemProperty -LiteralPath $k
            foreach ($n in 'DisableAntiSpyware', 'DisableAntiVirus', 'DisableRealtimeMonitoring', 'DisableBehaviorMonitoring') { if ($v.$n -eq 1) { $h += Hit 3 'Defender bloqué par une règle cachée' "$k\$n" 'Supprime cette valeur si tu ne l''as pas mise toi-même.' } }
        }
        foreach ($f in (Get-NetFirewallProfile | Where-Object { [string]$_.Enabled -eq 'False' })) { $h += Hit 2 'Pare-feu désactivé' ('Profil ' + $f.Name) 'Réactive-le dans Sécurité Windows.' }
        if ((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System').EnableLUA -eq 0) { $h += Hit 2 'Contrôle de compte (UAC) désactivé' 'Tout programme obtient les droits administrateur.' 'Réactive l''UAC.' }
        $h; Note $h 'protégé'
    } }
    @{ Scan = $true; L = 'Programmes en cours d''exécution'; S = {
        $h = @(); $n = 0; $seen = @{}
        foreach ($p in Get-CimInstance Win32_Process) {
            $n++; $Live.Msg = "$n processus"
            if ($p.Name -match ($RemoteTools -replace '\$$', '\.exe$')) { $h += Hit 2 'Outil de contrôle à distance ouvert' ($p.Name + '  ' + $p.ExecutablePath) 'Si ce n''est pas toi qui l''as installé, désinstalle-le tout de suite.' }
            if ($p.ExecutablePath -and -not $seen[$p.ExecutablePath]) { $seen[$p.ExecutablePath] = 1; $h += Judge $p.ExecutablePath 'en cours' }
            if ($p.ProcessId -ne $PID -and $p.CommandLine -match '(powershell|pwsh|mshta|wscript|cscript)' -and $p.CommandLine -match '\s-e(nc|ncodedcommand|c)?\s+[A-Za-z0-9+/=]{40,}|mshta.*https?:') { $h += Hit 2 'Commande camouflée en cours' $p.CommandLine 'Certains logiciels le font, mais c''est aussi typique d''un malware.' }
        }
        Cap $h 'programmes'; Note $h "$n vérifiés"
    } }
    @{ Scan = $true; L = 'Connexions Internet suspectes (RAT)'; S = {
        $h = @(); $seen = @{}; $n = 0
        $pr = @{}; foreach ($p in Get-CimInstance Win32_Process) { $pr[[int]$p.ProcessId] = $p }
        foreach ($c in Get-NetTCPConnection -State Established) {
            if ($c.RemoteAddress -match '^(127\.|10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|169\.254\.|::1|fe80|f[cd])') { continue }
            $n++; $p = $pr[[int]$c.OwningProcess]
            if (-not $p -or $p.ProcessId -eq $PID -or $seen[$p.ProcessId]) { continue }
            $seen[$p.ProcessId] = 1; $to = $p.Name + '  >  ' + $c.RemoteAddress + ':' + $c.RemotePort
            if ($p.Name -match '^(powershell|pwsh|wscript|cscript|mshta|regsvr32|rundll32|cmd|notepad|calc|RegAsm|RegSvcs|MSBuild|InstallUtil|AppLaunch|vbc|csc)\.exe$') { $h += Hit 2 'Outil Windows connecté à Internet' $to 'Les RAT se cachent dans ces programmes : à vérifier si tu n''as rien lancé.' }
            elseif ($p.ExecutablePath -and (Sig $p.ExecutablePath).S -ne 'Valid' -and (UserDir $p.ExecutablePath)) {
                $sev = 2; if (Risky $p.ExecutablePath) { $sev = 3 }
                $h += Hit $sev 'Programme non signé connecté à Internet' ($to + '   ' + $p.ExecutablePath) 'Vérifie ce fichier sur virustotal.com.'
            }
        }
        if ((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server').fDenyTSConnections -eq 0) { $h += Hit 2 'Bureau à distance Windows activé' '' 'Désactive-le si tu ne t''en sers pas.' }
        Cap $h 'connexions'; Note $h "$n connexions"
    } }
    @{ Scan = $true; L = 'Démarrage automatique'; S = {
        $h = @(); $n = 0
        foreach ($r in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\Software') {
            foreach ($k in 'Run', 'RunOnce', 'Policies\Explorer\Run') {
                $i = Get-Item -LiteralPath "$r\Microsoft\Windows\CurrentVersion\$k"
                if ($i) { foreach ($v in $i.GetValueNames()) { $n++; $h += Judge-Cmd ([string]$i.GetValue($v)) "démarrage : $v" } }
            }
        }
        $sh = New-Object -ComObject WScript.Shell
        foreach ($d in [Environment]::GetFolderPath('Startup'), [Environment]::GetFolderPath('CommonStartup')) {
            foreach ($f in Get-ChildItem -LiteralPath $d -File -Force | Where-Object { $_.Name -ne 'desktop.ini' }) {
                $n++
                if ($f.Extension -eq '.lnk') { $l = $sh.CreateShortcut($f.FullName); $h += Judge-Cmd ('"' + $l.TargetPath + '" ' + $l.Arguments) "démarrage : $($f.Name)" }
                elseif ($f.Extension -match '^\.(vbs|vbe|js|jse|bat|cmd|ps1|hta|wsf|scr|com|pif)$') { $h += Hit 2 'Script dans le dossier Démarrage' $f.FullName 'Supprime-le si tu ne sais pas ce que c''est.' }
                else { $h += Judge $f.FullName 'démarrage' }
            }
        }
        $w = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        if ($w.Shell -and $w.Shell -notmatch '^\s*explorer\.exe\s*$') { $h += Hit 3 'Ouverture de session détournée (Shell)' $w.Shell 'La valeur normale est explorer.exe.' }
        if ($w.Userinit -and $w.Userinit -notmatch '^\s*([A-Z]:\\Windows\\system32\\)?userinit\.exe\s*,?\s*$') { $h += Hit 3 'Ouverture de session détournée (Userinit)' $w.Userinit 'La valeur normale est C:\Windows\system32\userinit.exe,' }
        $u = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon').Shell
        if ($u) { $h += Hit 3 'Ouverture de session détournée (utilisateur)' $u 'Cette valeur ne devrait pas exister.' }
        foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows') {
            $a = Get-ItemProperty $k; if ($a.AppInit_DLLs -and $a.LoadAppInit_DLLs -eq 1) { $h += Hit 3 'DLL injectée dans tous les programmes' $a.AppInit_DLLs 'Technique classique d''espionnage.' }
        }
        foreach ($i in Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options') {
            $g = $i.GetValue('Debugger'); if ($g) { $h += Hit 2 ('Programme détourné : ' + $i.PSChildName) $g 'Windows lance autre chose à la place de ce programme.' }
        }
        Cap $h 'démarrage'; Note $h "$n vérifiés"
    } }
    @{ Scan = $true; L = 'Tâches planifiées et WMI cachés'; S = {
        $h = @(); $n = 0
        foreach ($t in Get-ScheduledTask) {
            $n++; $Live.Msg = "$n tâches"
            if ([string]$t.State -eq 'Disabled') { continue }
            foreach ($a in $t.Actions) { if ($a.Execute) { $h += Judge-Cmd (('"' + ([string]$a.Execute).Trim('"') + '" ' + $a.Arguments).Trim()) ('tâche : ' + $t.TaskName) } }
        }
        foreach ($c in 'CommandLineEventConsumer', 'ActiveScriptEventConsumer') {
            foreach ($o in Get-CimInstance -Namespace root/subscription -ClassName $c) { $h += Hit 3 'Programme caché dans WMI' ($o.Name + '  ' + $o.CommandLineTemplate + $o.ScriptFileName) 'Persistance très utilisée par les malwares avancés. Lance l''analyse hors ligne [H].' }
        }
        Cap $h 'tâches'; Note $h "$n vérifiées"
    } }
    @{ Scan = $true; L = 'Services et pilotes (rootkits)'; S = {
        $h = @(); $n = 0
        foreach ($s in Get-CimInstance Win32_Service) {
            $n++; $Live.Msg = "$n services"
            if ($s.Name -match $RemoteTools) { $h += Hit 2 'Service de contrôle à distance' $s.DisplayName 'Si ce n''est pas toi qui l''as installé, désinstalle-le.' }
            $h += Judge-Cmd $s.PathName "service : $($s.Name)"
            $d = (Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$($s.Name)\Parameters").ServiceDll
            if ($d) { $d = [Environment]::ExpandEnvironmentVariables($d); if ([IO.File]::Exists($d) -and (Sig $d).S -ne 'Valid') { $h += Hit 2 "Service avec DLL non signée : $($s.Name)" $d 'Vérifie ce fichier sur virustotal.com.' } }
        }
        foreach ($s in Get-CimInstance Win32_SystemDriver) {
            $n++; $Live.Msg = "$n pilotes"
            if (-not $s.PathName) { continue }
            $p = Exe-Of $s.PathName
            if ([IO.File]::Exists($p)) { $g = (Sig $p).S; if ($g -ne 'Valid') { $h += Hit 2 "Pilote sans signature valide : $($s.Name)" "$p ($g)" 'Un pilote non signé peut cacher un rootkit. Réinstalle-le depuis le site du fabricant.' } }
        }
        $b = (Run-Exe "$Win\System32\bcdedit.exe" '/enum {current}').Out
        if ($b -match '(?im)^(testsigning|nointegritychecks)\s+(yes|oui)') { $h += Hit 3 'Vérification des pilotes désactivée' $Matches[0] 'Windows accepte des pilotes non signés : bcdedit /set testsigning off' }
        Cap $h 'services et pilotes'; Note $h "$n vérifiés"
    } }
    @{ Scan = $true; L = 'Navigateurs, proxy, hosts, Discord'; S = {
        $h = @()
        $red = @()
        foreach ($l in Get-Content -LiteralPath "$Win\System32\drivers\etc\hosts") {
            if ($l -notmatch '^\s*([0-9a-fA-F:.]+)\s+(\S+)') { continue }
            $ip = $Matches[1]; $dom = $Matches[2]
            if ($dom -match 'microsoft|windowsupdate|defender|virustotal|malwarebytes|kaspersky|avast|bitdefender|eset|norton|mcafee') { $h += Hit 3 'Site de sécurité bloqué (fichier hosts)' $l.Trim() 'Un malware empêche l''antivirus de se mettre à jour : supprime cette ligne.' }
            elseif ($ip -notmatch '^(127\.|0\.0\.0\.0|::1?$)') { $red += $l.Trim() }
        }
        if ($red.Count) { $h += Hit 2 'Sites redirigés (fichier hosts)' (($red | Select-Object -First 5) -join ' | ') 'Risque de faux site : supprime ces lignes si elles ne viennent pas de toi.' }
        $x = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
        if ($x.ProxyEnable -eq 1) { $h += Hit 2 'Proxy activé : ta navigation passe par' $x.ProxyServer 'Désactive-le si tu ne l''as pas configuré.' }
        if ($x.AutoConfigURL) { $h += Hit 2 'Script de proxy automatique' $x.AutoConfigURL 'Désactive-le si tu ne l''as pas configuré.' }
        foreach ($r in 'HKLM:', 'HKCU:') { foreach ($b in 'Google\Chrome', 'Microsoft\Edge', 'BraveSoftware\Brave') {
            $i = Get-Item -LiteralPath "$r\SOFTWARE\Policies\$b\ExtensionInstallForcelist"
            if ($i) { foreach ($v in $i.GetValueNames()) { $h += Hit 2 "Extension imposée dans $b" ([string]$i.GetValue($v)) 'Impossible à retirer normalement : typique d''un adware.' } }
        } }
        foreach ($f in Get-ChildItem "$env:LOCALAPPDATA\Discord*\app-*\modules\discord_desktop_core*\discord_desktop_core\index.js") {
            $t = [IO.File]::ReadAllText($f.FullName).Trim()
            if ($t -match '^module\.exports\s*=\s*require\([''"]\./core\.asar[''"]\);?$') { continue }
            if ($t -match 'betterdiscord') { $h += Hit 1 'Discord modifié par BetterDiscord' $f.FullName }
            else { $h += Hit 3 'Discord modifié : vol de compte possible' $f.FullName 'Réinstalle Discord, puis change ton mot de passe et active la double authentification.' }
        }
        $ul = Get-Item 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\SpecialAccounts\UserList'
        if ($ul) { foreach ($v in $ul.GetValueNames()) { if ($ul.GetValue($v) -eq 0) { $h += Hit 2 'Compte Windows caché' $v 'Certains logiciels en créent (ex. Codex), un pirate aussi : à supprimer si tu ne le reconnais pas.' } } }
        $h; Note $h 'rien d''anormal'
    } }
)
$StScanSys = @(
    @{ Scan = $true; L = 'Image Windows (DISM)'; S = {
        try { $r = [string](Repair-WindowsImage -Online -ScanHealth -ErrorAction Stop).ImageHealthState } catch { Fail ([string]$_.Exception.Message); return }
        if ($r -eq 'Healthy') { '§image saine' }
        else { Hit 3 'Image Windows endommagée' $r 'Lance [7] Réparer Windows.'; '§endommagée' }
    } }
    @{ Scan = $true; L = 'Fichiers système (SFC)'; S = {
        $o = (Run-Exe "$Win\System32\sfc.exe" '/verifyonly').Out
        if ($o -match 'aucune violation|did not find') { '§tous intacts' }
        elseif ($o -match 'violations d|found integrity') { Hit 3 'Fichiers Windows endommagés ou modifiés' 'Détails : C:\Windows\Logs\CBS\CBS.log' 'Lance [7] Réparer Windows.'; '§endommagés' }
        else { Fail 'SFC n''a pas donné de résultat' }
    } }
    @{ Scan = $true; L = 'Disques : santé et système de fichiers'; S = {
        $h = @(); $n = 0
        foreach ($d in Get-PhysicalDisk) {
            $n++
            if ([string]$d.HealthStatus -ne 'Healthy') { $h += Hit 3 'Disque en mauvais état' "$($d.FriendlyName) : $($d.HealthStatus)" 'Sauvegarde tes fichiers maintenant et remplace le disque.' }
            $c = $d | Get-StorageReliabilityCounter
            if ($c.Wear -ge 80) { $h += Hit 2 'SSD très usé' "$($d.FriendlyName) : $($c.Wear) %" 'Prévois son remplacement.' }
            if ($c.ReadErrorsUncorrected -gt 0) { $h += Hit 2 'Erreurs de lecture sur le disque' "$($d.FriendlyName) : $($c.ReadErrorsUncorrected)" 'Sauvegarde tes fichiers importants.' }
            if ($c.Temperature -ge 70) { $h += Hit 2 'Disque trop chaud' "$($d.FriendlyName) : $($c.Temperature) °C" 'Améliore la ventilation.' }
        }
        foreach ($f in Get-CimInstance -Namespace root/wmi -ClassName MSStorageDriver_FailurePredictStatus) { if ($f.PredictFailure) { $h += Hit 3 'Panne de disque annoncée (SMART)' $f.InstanceName 'Sauvegarde tes fichiers maintenant.' } }
        foreach ($v in Get-Volume | Where-Object { $_.DriveLetter -and [string]$_.DriveType -eq 'Fixed' }) {
            $Live.Msg = "lecteur $($v.DriveLetter):"
            if ($v.FileSystem -eq 'NTFS') {
                $r = [string](Repair-Volume -DriveLetter $v.DriveLetter -Scan)
                if (-not $r) { Fail "Lecteur $($v.DriveLetter): non vérifié" }
                elseif ($r -notmatch '^(0|NoErrorsFound)$') { $h += Hit 3 "Système de fichiers abîmé sur $($v.DriveLetter):" $r "Dans un terminal administrateur : chkdsk $($v.DriveLetter): /f" }
            }
            if ($v.Size -gt 0 -and $v.SizeRemaining / $v.Size -lt 0.08) { $h += Hit 2 "Lecteur $($v.DriveLetter): presque plein" ('{0:0} Go libres' -f ($v.SizeRemaining / 1GB)) 'Lance [4] Nettoyage des fichiers.' }
        }
        $h; Note $h "$n disque(s) OK"
    } }
    @{ Scan = $true; L = 'Composants : CPU, RAM, GPU, pilotes'; S = {
        $h = @()
        foreach ($d in Get-CimInstance Win32_PnPEntity | Where-Object { $_.ConfigManagerErrorCode -notin 0, 22, 45 -and $null -ne $_.ConfigManagerErrorCode }) { $h += Hit 2 'Composant en erreur' "$($d.Name) (code $($d.ConfigManagerErrorCode))" 'Réinstalle son pilote depuis le site du fabricant.' }
        $e = Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; Level = 1, 2, 3 }
        if ($e.Count) { $sev = 2; if (@($e | Where-Object { $_.Level -le 2 }).Count) { $sev = 3 }; $h += Hit $sev 'Erreurs matérielles (CPU, RAM ou carte mère)' "$($e.Count) en 30 jours, dernière le $($e[0].TimeCreated.ToString('dd/MM/yyyy HH:mm'))" 'Retire l''overclocking/XMP, vérifie les températures et teste la RAM avec mdsched.' }
        $e = Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001 }
        if ($e.Count) { $h += Hit 2 'Écrans bleus' "$($e.Count) en 30 jours, dernier le $($e[0].TimeCreated.ToString('dd/MM/yyyy HH:mm'))" 'Mets à jour tes pilotes et teste la RAM avec mdsched.' }
        $e = Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41 }
        if ($e.Count) { $h += Hit 2 'Arrêts brutaux du PC' "$($e.Count) en 30 jours, dernier le $($e[0].TimeCreated.ToString('dd/MM/yyyy HH:mm'))" 'Alimentation, surchauffe ou coupure de courant.' }
        $e = Events @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101 }
        if ($e.Count) { $h += Hit 2 'Plantages du pilote graphique' "$($e.Count) en 30 jours" 'Réinstalle proprement le pilote de la carte graphique.' }
        $e = Events @{ LogName = 'System'; ProviderName = 'disk', 'Microsoft-Windows-Ntfs', 'Ntfs'; Id = 7, 11, 51, 55, 153 }
        if ($e.Count) { $h += Hit 2 'Erreurs de disque dans le journal' "$($e.Count) en 30 jours, dernière le $($e[0].TimeCreated.ToString('dd/MM/yyyy HH:mm'))" 'Vérifie les câbles et sauvegarde tes fichiers.' }
        $h; Note $h 'aucune erreur'
    } }
)
$StScanFiles = @(
    @{ Scan = $true; L = 'Fichiers piégés, modifiés ou camouflés'; S = {
        $h = New-Object System.Collections.Generic.List[object]
        $st = New-Object System.Collections.Generic.Stack[string]
        if ($Live.Full) { foreach ($d in [IO.DriveInfo]::GetDrives()) { if ($d.IsReady -and [string]$d.DriveType -in 'Fixed', 'Removable') { $st.Push($d.RootDirectory.FullName) } } }
        else { foreach ($d in $env:USERPROFILE, $env:ProgramData, $env:PUBLIC) { $st.Push($d) } }
        $st.Push("$Win\Temp")
        if ($Live.Full) { $px = '^\.(exe|scr|com|pif|cpl|dll|sys|ocx)$' } else { $px = '^\.(exe|scr|com|pif|cpl)$' }
        $n = 0; $chk = 0; $no = 0; $buf = New-Object byte[] 2
        while ($st.Count) {
            $dir = $st.Pop(); $leaf = [IO.Path]::GetFileName($dir)
            try { $en = @((New-Object IO.DirectoryInfo $dir).EnumerateFileSystemInfos()) } catch { $no++; continue }
            foreach ($f in $en) {
                $at = [int]$f.Attributes
                if ($at -band 0x10) { if (-not ($at -band 0x400) -and $f.FullName -ne $Win) { $st.Push($f.FullName) }; continue }
                $n++; if ($n % 500 -eq 0) { $Live.Msg = "$n fichiers" }
                # fichiers OneDrive pas encore telecharges : on n'y touche pas
                if ($at -band 0x441000) { continue }
                $x = $f.Extension; $p = $f.FullName
                if (-not $x -or $p -eq $Live.Self) { continue }
                if ($f.Name.IndexOf([char]0x202E) -ge 0 -or $f.Name -match $DblExt) { $h.Add((Hit 3 'Fichier au nom piégé' $p 'Fausse extension pour te faire cliquer : ne l''ouvre pas, supprime-le.')); continue }
                if ($x -match $px) {
                    $chk++
                    if ($f.Name -match $RatNames) { $h.Add((Hit 3 'Nom de RAT connu' $p 'Supprime-le et lance l''analyse hors ligne [H].')); continue }
                    $g = Sig $p
                    if ($g.S -eq 'HashMismatch') { $h.Add((Hit 2 'Fichier modifié depuis sa signature' $p 'Endommagé, cracké ou infecté : réinstalle-le depuis le site officiel.')) }
                    elseif ($g.S -ne 'Valid' -and $x -notmatch 'dll|sys|ocx') {
                        if ($f.Name -match $SysNames) { $h.Add((Hit 3 'Faux programme Windows' $p 'Vérifie-le sur virustotal.com puis supprime-le.')) }
                        elseif (($at -band 2) -and (UserDir $p)) { $h.Add((Hit 2 'Programme caché et non signé' $p 'Vérifie-le sur virustotal.com.')) }
                        elseif (@($env:APPDATA, $env:LOCALAPPDATA, $env:ProgramData, $env:PUBLIC) -contains $dir) { $h.Add((Hit 2 'Programme non signé à un endroit inhabituel' $p 'Vérifie-le sur virustotal.com.')) }
                    }
                }
                elseif ($x -match '^\.(jpe?g|png|gif|pdf|txt|mp[34]|docx?|xlsx?)$' -and $p -match '\\Users\\|\\ProgramData\\') {
                    try { $fs = New-Object IO.FileStream $p, 'Open', 'Read', 'ReadWrite,Delete'; $r = $fs.Read($buf, 0, 2); $fs.Dispose() } catch { continue }
                    if ($r -eq 2 -and $buf[0] -eq 0x4D -and $buf[1] -eq 0x5A -and $x -ne '.txt') { $h.Add((Hit 3 'Programme déguisé en image ou document' $p 'Ne l''ouvre pas, supprime-le.')) }
                }
                elseif (($x -match '^\.(ps1|vbs|vbe|bat|cmd|hta|wsf|jse)$' -or ($x -eq '.js' -and $leaf -match '^(Downloads|Desktop|Temp|Startup)$')) -and $f.Length -lt 2MB) {
                    $chk++
                    try { $t = [IO.File]::ReadAllText($p) } catch { continue }
                    if ($t -ceq $Live.SelfText) { continue }
                    $sc = 0
                    if ($t -match '\s-e(nc|ncodedcommand)?\s+[A-Za-z0-9+/=]{80,}') { $sc += 2 }
                    if ($t -match 'FromBase64String' -and $t -match 'Invoke-Expression|\biex\b|\.Load\(') { $sc += 2 }
                    if ($t -match 'Add-MpPreference.+Exclusion') { $sc += 2 }
                    if ($t -match 'DownloadString|DownloadFile|DownloadData|bitsadmin|urlcache' -and $t -match '-w(indowstyle)?\s+h(idden)?\b') { $sc += 2 }
                    if ($t -match '[A-Za-z0-9+/]{3000,}') { $sc += 1 }
                    if ($sc -ge 4) { $h.Add((Hit 3 'Script très suspect' $p 'Ne le lance pas. Vérifie-le sur virustotal.com.')) }
                    elseif ($sc -ge 2) { $h.Add((Hit 2 'Script suspect' $p 'Vérifie d''où il vient avant de le lancer.')) }
                }
            }
        }
        if ($no) { $h.Add((Hit 1 "$no dossiers protégés non lisibles" 'Normal pour certains dossiers système. Defender les analyse à part.')) }
        Cap $h 'fichiers' 40
        Hit 1 "$n fichiers parcourus, $chk programmes et scripts vérifiés"
        Note $h "$n fichiers"
    } }
)
$StScanAv = @(
    @{ Scan = $true; L = 'Mise à jour des signatures antivirus'; S = {
        if (-not (Get-MpComputerStatus).AntivirusEnabled) { '§Defender inactif'; return }
        try { Update-MpSignature -ErrorAction Stop; '§à jour' }
        catch { $a = (Get-MpComputerStatus).AntivirusSignatureAge; if ($a -gt 3) { Hit 2 'Signatures antivirus anciennes' "$a jours" 'Connecte-toi à Internet puis relance l''analyse.' }; "§âge : $a jour(s)" }
    } }
    @{ Scan = $true; Av = $true; L = 'Defender : virus, trojans, RAT'; S = {
        if (-not (Get-MpComputerStatus).AntivirusEnabled) { Hit 2 'Analyse Defender impossible' 'Defender est inactif.' 'Lance une analyse complète avec ton antivirus.'; '§non faite'; return }
        $t0 = Get-Date
        $Live.Msg = 'analyse en cours'
        if (-not $Live.ScanArgs) { if ($Live.Full) { $Live.ScanArgs = '-Scan -ScanType 2' } else { $Live.ScanArgs = '-Scan -ScanType 1' } }
        $r = Run-Exe (MpCmd) $Live.ScanArgs
        $h = @()
        $nm = @{}; foreach ($t in Get-MpThreat) { $nm[[string]$t.ThreatID] = $t }
        foreach ($d in Get-MpThreatDetection) {
            $t = $nm[[string]$d.ThreatID]; $name = [string]$t.ThreatName; if (-not $name) { $name = 'Menace ' + $d.ThreatID }
            $w = (@($d.Resources) | Select-Object -First 2) -join ' | '
            if ($t.IsActive) { $h += Hit 3 "Menace ACTIVE : $name" $w 'Sécurité Windows > Historique de protection > Supprimer, puis analyse hors ligne [H].' }
            elseif ($d.InitialDetectionTime -ge $t0) { $h += Hit 3 "Menace trouvée et traitée : $name" $w 'Change tes mots de passe depuis un autre appareil, puis relance une analyse.' }
            elseif ($d.InitialDetectionTime -gt (Get-Date).AddDays(-90)) { $h += Hit 1 "Ancienne menace déjà traitée : $name" $w }
        }
        Cap $h 'menaces'
        if ($r.Code -ne 0 -and -not @($h | Where-Object { $_.Sev -eq 3 }).Count) { Fail "Defender a renvoyé le code $($r.Code)"; return }
        Note $h 'aucune menace'
    } }
)

function Cut-Mid([string]$s, [int]$w) { if ($s.Length -le $w) { return $s }; $a = [int]($w / 3); $s.Substring(0, $a) + '…' + $s.Substring($s.Length - ($w - $a - 1)) }
function Scan-Report($hits, [string]$mode, [double]$secs, [string]$verdict) {
    $l = New-Object System.Collections.Generic.List[string]
    $l.Add('SK OPTIMIZER - RAPPORT D''ANALYSE PC'); $l.Add('Date     : ' + (Get-Date -Format 'dd/MM/yyyy HH:mm')); $l.Add('Mode     : ' + $mode)
    $l.Add('Durée    : ' + [TimeSpan]::FromSeconds([int]$secs).ToString()); $l.Add('Verdict  : ' + $verdict)
    foreach ($g in @(@(3, 'DANGER'), @(2, 'À VÉRIFIER'), @(1, 'INFORMATIONS'))) {
        $x = @($hits | Where-Object { $_.Sev -eq $g[0] })
        $l.Add(''); $l.Add('===== ' + $g[1] + ' (' + $x.Count + ') =====')
        foreach ($i in $x) { $l.Add(''); $l.Add('[' + $i.Cat + '] ' + $i.T); if ($i.D) { $l.Add('    ' + $i.D) }; if ($i.Tip) { $l.Add('    > ' + $i.Tip) } }
    }
    $l.Add(''); $l.Add('« À vérifier » ne veut pas dire infecté : ce sont des choses inhabituelles. Aucune analyse ne garantit 100 %.')
    $dir = Join-Path $CfgDir 'Rapports'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $f = Join-Path $dir ('Analyse_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') + '.txt')
    try { [IO.File]::WriteAllLines($f, $l, (New-Object System.Text.UTF8Encoding $true)); $f } catch { '' }
}
function Show-Scan {
    Task-Header 'ANALYSE PC' -NoBar
    $k1 = { param($k, $n, $d) TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + $k + $R + $C.D + ']  ' + $C.W + $C.Bold + $n.PadRight(11) + $R + $C.D + $d + $R) }
    TL ($S.TPad + '  ' + $C.W + 'Cherche virus, chevaux de Troie, RAT, fichiers abîmés et pannes matérielles.' + $R)
    TL ''
    & $k1 '1' 'RAPIDE' 'zones où se cachent les malwares + Windows + composants'
    & $k1 '2' 'COMPLÈTE' 'tous les fichiers de tous les disques (peut durer des heures)'
    & $k1 '0' 'Retour' ''
    TL ''
    TL ($S.TPad + '  ' + $C.D + 'Defender met en quarantaine les menaces qu''il reconnaît. Le reste est seulement signalé.' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $ch = ''
    while ($ch -notin @('1', '2', '0')) { $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar; if ([string]$k.Key -eq 'Escape') { $ch = '0' } }
    if ($ch -eq '0') { return }
    $mode = 'Rapide'; if ($ch -eq '2') { $mode = 'Complète' }
    $S.Live = [hashtable]::Synchronized(@{ Msg = ''; Proc = $null; Sig = [hashtable]::Synchronized(@{}); Full = ($ch -eq '2'); Self = $env:SK_SELF; SelfText = [IO.File]::ReadAllText($env:SK_SELF); ScanArgs = '' })
    $S.Hits = New-Object System.Collections.Generic.List[object]; $S.Missed = 0
    # garde le PC eveille pendant l'analyse
    try { [void][SKNative]::SetThreadExecutionState([uint32]2147483649) } catch {}
    $res = Run-Task ('ANALYSE PC ' + $mode.ToUpper() + $R + $C.D + '   ·   Échap = passer une étape') ($StScanSec + $StScanSys + $StScanFiles + $StScanAv)
    try { [void][SKNative]::SetThreadExecutionState([uint32]2147483648) } catch {}
    $hits = @($S.Hits | Sort-Object @{ Expression = { -$_.Sev } }, Cat)
    $nd = @($hits | Where-Object { $_.Sev -eq 3 }).Count; $nw = @($hits | Where-Object { $_.Sev -eq 2 }).Count
    if ($nd) { $vt = "$nd PROBLÈME(S) GRAVE(S) À TRAITER"; $vc = $C.Er }
    elseif ($nw) { $vt = "$nw POINT(S) À VÉRIFIER, RIEN DE GRAVE"; $vc = $C.Wa }
    elseif ($S.Missed) { $vt = 'ANALYSE INCOMPLÈTE, RIEN TROUVÉ POUR L''INSTANT' }
    else { $vt = 'RIEN DE SUSPECT TROUVÉ'; $vc = $C.Ok }
    if ($S.Missed) { $vt += "  ($($S.Missed) étape(s) non faite(s))"; if (-not $nd) { $vc = $C.Wa } }
    $rep = Scan-Report $hits $mode $res.Time $vt
    Task-Header 'RÉSULTAT DE L''ANALYSE' -NoBar
    TL ($S.TPad + '  ' + $vc + $C.Bold + '♦ ' + $vt + $R)
    TL ($S.TPad + '  ' + $C.D + 'Durée : ' + [TimeSpan]::FromSeconds([int]$res.Time).ToString() + $R)
    TL ''
    $show = @($hits | Where-Object { $_.Sev -ge 2 }); $max = [Math]::Max(2, [int][Math]::Floor(([Console]::WindowHeight - 14) / 3))
    foreach ($i in ($show | Select-Object -First $max)) {
        if ($i.Sev -eq 3) { $m = $C.Er + $C.Bold + '×' } else { $m = $C.Wa + $C.Bold + '!' }
        TL ($S.TPad + '  ' + $m + ' ' + $C.W + (Cut $i.T ($S.TBW - 6)) + $R)
        if ($i.D) { TL ($S.TPad + '      ' + $C.D + (Cut-Mid ($i.D -replace '\s+', ' ') ($S.TBW - 8)) + $R) }
        if ($i.Tip) { TL ($S.TPad + '      ' + $T.A2 + (Cut ('> ' + $i.Tip) ($S.TBW - 8)) + $R) }
    }
    if ($show.Count -gt $max) { TL ($S.TPad + '  ' + $C.D + '... et ' + ($show.Count - $max) + ' autres dans le rapport.' + $R) }
    TL ''
    if ($rep) {
        TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + 'O' + $R + $C.D + '] ' + $C.W + 'ouvrir le rapport complet' + $C.D + '   ·   autre touche : menu' + $R)
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        if ([string]([Console]::ReadKey($true)).Key -eq 'O') { Start-Process notepad.exe -ArgumentList ('"' + $rep + '"') }
        try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
    } else { TL ($S.TPad + '  ' + $C.Er + 'Le rapport n''a pas pu être enregistré.' + $R); Wait-Return }
}
function Show-Offline {
    Task-Header 'ANALYSE HORS LIGNE (ANTI-ROOTKIT)' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Microsoft Defender redémarre le PC et l''analyse AVANT le lancement de Windows.' + $R)
    TL ($S.TPad + '  ' + $C.W + 'Les RAT et rootkits ne peuvent alors plus se cacher.' + $R)
    TL ($S.TPad + '  ' + $C.D + 'Résultat ensuite dans : Sécurité Windows > Historique de protection.' + $R)
    TL ''
    TL ($S.TPad + '  ' + $C.Wa + 'Le PC va REDÉMARRER. Enregistre ton travail.   ' + $C.W + $C.Bold + '[O] lancer   [N] annuler' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    if ([string]([Console]::ReadKey($true)).Key -ne 'O') { return }
    TL ''
    try { Start-MpWDOScan -ErrorAction Stop; TL ($S.TPad + '  ' + $C.Ok + 'C''est lancé : le PC va redémarrer tout seul.' + $R) }
    catch { TL ($S.TPad + '  ' + $C.Er + 'Impossible : ' + (Cut ([string]$_.Exception.Message) ($S.TBW - 16)) + $R) }
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  Themes
# ------------------------------------------------------------------
function Theme-Row($names, $prev, [int]$i, [int]$sel, [string]$orig) {
    $th = $prev[$names[$i]]
    if ($i -eq 9) { $num = '0' } else { $num = [string]($i + 1) }
    $bl = [Math]::Max(8, $S.IW - 32)
    if ($i -eq $sel) { $mk = $th.A1 + $C.Bold + '►'; $nmS = $C.Bold + $th.A1 + $names[$i].PadRight(13); $chr = '█' }
    else { $mk = ' '; $nmS = $C.W + $names[$i].PadRight(13); $chr = '▀' }
    $sb = New-Object System.Text.StringBuilder
    for ($j = 0; $j -lt $bl; $j++) { [void]$sb.Append($th.Fg[($j * 2 + 6400 - $S.Phase) % 64]); [void]$sb.Append($chr) }
    $cur = ''; if ($names[$i] -eq $orig) { $cur = $C.D + '  ◄' }
    '  ' + $mk + $R + ' ' + $C.D + '[' + $th.A2 + $num + $C.D + ']' + $R + '  ' + $nmS + $R + '  ' + $sb.ToString() + $R + $cur + $R
}
function Draw-Themes($names, $prev, [int]$sel, [string]$orig) {
    [Console]::Clear(); [Console]::Write("$E[?25l")
    $ww = [Console]::WindowWidth; $wh = [Console]::WindowHeight
    $S.WW = $ww; $S.WH = $wh
    $big = $wh -ge 33
    if ($big) { $S.Ban = $BanBig } else { $S.Ban = $BanSmall }
    $pw = [Math]::Min($ww - 4, 68)
    $S.BW = $pw; $S.IW = $pw - 2
    $S.MX = Half ($ww - $pw); if ($S.MX -lt 0) { $S.MX = 0 }
    $S.BX = Half ($ww - $S.Ban.W); if ($S.BX -lt 0) { $S.BX = 0 }
    $S.SX = Half ($ww - $SubText.Length); if ($S.SX -lt 0) { $S.SX = 0 }
    $S.RCpu = -1; $S.RRam = -1
    $S.Scn = Get-Scene $S.Theme ($ww - 1) $wh
    $items = New-Object System.Collections.Generic.List[object]
    $S.Frame = New-Object System.Collections.Generic.List[object]
    Add-Banner $items $big
    AddB $items 'top' 'THÈMES' ''
    AddR $items ''
    $S.RMenu = $S.NI
    for ($i = 0; $i -lt $names.Count; $i++) { AddR $items (Theme-Row $names $prev $i $sel $orig) }
    AddR $items ''
    AddB $items 'mid' '' ''
    AddR $items ('  ' + $C.D + '↑↓ ou numéro : aperçu en direct   ·   Entrée valider   ·   Échap annuler' + $R)
    AddB $items 'bot' '' 'foot'
    $S.N = $S.NI
    Compose $items
}
function Show-Themes {
    $names = @($Themes.Keys)
    $prev = @{}; foreach ($nm in $names) { $prev[$nm] = New-Theme $nm }
    $orig = $S.Theme
    $sel = [Array]::IndexOf($names, $S.Theme); if ($sel -lt 0) { $sel = 0 }
    Draw-Themes $names $prev $sel $orig
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    while ($true) {
        if ([Console]::WindowWidth -ne $S.WW -or [Console]::WindowHeight -ne $S.WH) { Draw-Themes $names $prev $sel $orig; continue }
        $redraw = $false
        while ([Console]::KeyAvailable) {
            $k = [Console]::ReadKey($true); $key = [string]$k.Key
            if ($key -eq 'UpArrow') { $sel = ($sel + $names.Count - 1) % $names.Count; $redraw = $true }
            elseif ($key -eq 'DownArrow') { $sel = ($sel + 1) % $names.Count; $redraw = $true }
            elseif ($key -eq 'Escape') { Apply-Theme $orig; return }
            elseif ($key -eq 'Enter') { Set-Theme $names[$sel]; return }
            else {
                $n = -1
                if ([int]::TryParse([string]$k.KeyChar, [ref]$n)) { if ($n -eq 0) { $n = 10 }; if ($n -ge 1 -and $n -le $names.Count) { $sel = $n - 1; $redraw = $true } }
            }
        }
        if ($redraw) { Apply-Theme $names[$sel]; Draw-Themes $names $prev $sel $orig; continue }
        $S.Phase = ($S.Phase + 1) % 6400
        $sb = New-Object System.Text.StringBuilder
        [void]$sb.Append((Anim-Base $false))
        for ($i = 0; $i -lt $names.Count; $i++) {
            $vr = VRow ($S.RMenu + $i)
            if ($vr -ge 1) { [void]$sb.Append("$E[$vr;$($S.MX + 1)H" + (Row (Theme-Row $names $prev $i $sel $orig) (CI ($S.RMenu + $i)))) }
        }
        [Console]::Write($sb.ToString())
        Start-Sleep -Milliseconds 45
    }
}

# ------------------------------------------------------------------
#  Sortie
# ------------------------------------------------------------------
function Quit {
    [Console]::Clear()
    $msg = 'Merci d''avoir utilisé SK OPTIMIZER   ·   bon jeu !'
    $ww = [Console]::WindowWidth; $wh = [Console]::WindowHeight
    $x = Half ($ww - $msg.Length); if ($x -lt 0) { $x = 0 }
    $y = Half $wh
    for ($f = 0; $f -lt 30; $f++) {
        [Console]::Write("$E[$y;$($x + 1)H" + (Grad $msg (6400 - (($f * 3) % 6400)) 2))
        Start-Sleep -Milliseconds 35
    }
    [Console]::Write("$R$E[?25h")
    [Console]::Clear()
    exit 0
}

# ===== les fonds animés =====
# franchement la partie la plus fun a coder. chaque theme a son decor,
# ses particules et ses petites animations. jme suis trop amusé la dessus
# (ptet trop meme, ca sert a rien mais cest beau lol)
$SceneCache = @{}
$RngP = New-Object System.Random
$MatrixChars = '0123456789ABCDEFXZ$#*+=<>:|'
$MG = RGB 0 235 80; $MW = RGB 215 255 215; $MD = RGB 0 120 45

function New-Scene([int]$w, [int]$h) {
    $ch = New-Object 'char[,]' $h, $w
    $col = New-Object 'string[,]' $h, $w
    for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $ch[$y, $x] = ' ' } }
    @{ W = $w; H = $h; Ch = $ch; Col = $col; Parts = (New-Object System.Collections.Generic.List[object]); Anim = ''; Data = @{} }
}
# --- outils de construction (utilisent $Scn et $Rng de Get-Scene) ---
function Plot([int]$x, [int]$y, [string]$tx, [string]$k) {
    if ($x -ge 0 -and $y -ge 0 -and $x -lt $Scn.W -and $y -lt $Scn.H) { $Scn.Ch[$y, $x] = $tx[0]; $Scn.Col[$y, $x] = $k }
}
function RndD([double]$a, [double]$b) { $a + $Rng.NextDouble() * ($b - $a) }
function RndI([int]$a, [int]$b) { if ($b -lt $a) { return $a }; $Rng.Next($a, $b + 1) }
function Pick($arr) { $arr[$Rng.Next($arr.Count)] }
function PickC([string]$chars) { [string]$chars[$Rng.Next($chars.Length)] }
function Part-Count([int]$base) { [Math]::Max(6, [int]($base * $Scn.W * $Scn.H / 7200.0)) }
function Add-Part([string]$tx, [string]$k, [double]$vx, [double]$vy, [double]$sway, [hashtable]$ex) {
    $x = $Rng.NextDouble() * $Scn.W
    $p = @{ T = $tx; K = $k; BX = $x; X = $x; Y = ($Rng.NextDouble() * $Scn.H); VX = $vx; VY = $vy; Sw = $sway; Fq = (RndD 0.03 0.08); Ph = (RndD 0 6.28); IX = -9999; IY = -9999; F = $true; SY = ($Scn.H - 1) }
    if ($ex) { foreach ($kk in @($ex.Keys)) { $p[$kk] = $ex[$kk] } }
    $Scn.Parts.Add($p)
}
function Add-Stars([int]$y0, [int]$y1, [double]$dens, $cols, [string]$chars) {
    if (-not $Scn.Data.Stars) { $Scn.Data.Stars = New-Object System.Collections.Generic.List[object] }
    if ($y1 -le $y0) { $y1 = $y0 + 1 }
    $n = [int](($y1 - $y0) * $Scn.W * $dens)
    for ($i = 0; $i -lt $n; $i++) {
        $x = $Rng.Next($Scn.W); $y = $Rng.Next([Math]::Max(0, $y0), $y1)
        Plot $x $y (PickC $chars) (Pick $cols)
        $Scn.Data.Stars.Add(@($x, $y))
    }
    $Scn.Data.StarCols = $cols; $Scn.Data.StarChars = $chars
}

function Get-Scene([string]$name, [int]$w, [int]$h) {
    $key = $name + '|' + $w + '|' + $h
    if ($SceneCache.ContainsKey($key)) { return $SceneCache[$key] }
    $Scn = New-Scene $w $h
    $Rng = New-Object System.Random 4242
    $m = Half ($w + 1 - [Math]::Min($w - 3, 92)); if ($m -lt 0) { $m = 0 }
    $null = switch ($name) {
        'NÉON'        { Scene-Neon $m }
        'FEU'         { Scene-Feu $m }
        'MATRIX'      { Scene-Matrix $m }
        'OCÉAN'       { Scene-Ocean $m }
        'SAKURA'      { Scene-Sakura $m }
        'SYNTHWAVE'   { Scene-Synth $m }
        'GLACE'       { Scene-Glace $m }
        'OR'          { Scene-Or $m }
        'TOXIQUE'     { Scene-Toxic $m }
        'ARC-EN-CIEL' { Scene-Rainbow $m }
    }
    $SceneCache[$key] = $Scn
    $Scn
}

# --- rendu a l'ecran ---
function Hid([int]$x, [int]$y) {
    if ($y -lt 0 -or $y -ge $S.WH -or $x -lt 0 -or $x -ge $S.Scn.W) { return $true }
    ($x -ge $S.UiL[$y]) -and ($x -lt $S.UiR[$y])
}
function Cell-Restore([int]$x, [int]$y) {
    if (Hid $x $y) { return '' }
    $cc = $S.Scn.Ch[$y, $x]
    if ($cc -eq ' ') { return "$E[$($y + 1);$($x + 1)H " }
    $kc = $S.Scn.Col[$y, $x]
    "$E[$($y + 1);$($x + 1)H" + $kc + $cc + $R
}
function Cell-Draw([int]$x, [int]$y, [string]$tx, [string]$k) {
    if (Hid $x $y) { return '' }
    "$E[$($y + 1);$($x + 1)H" + $k + $tx + $R
}
function Set-Cell([int]$x, [int]$y, [string]$tx, [string]$k) {
    $sc = $S.Scn
    if ($x -lt 0 -or $y -lt 0 -or $x -ge $sc.W -or $y -ge $sc.H) { return '' }
    $sc.Ch[$y, $x] = $tx[0]; $sc.Col[$y, $x] = $k
    Cell-Restore $x $y
}
function Seg([int]$y, [int]$x0, [int]$x1) {
    if ($x1 -le $x0) { return '' }
    $sb = New-Object System.Text.StringBuilder
    $ch = $S.Scn.Ch; $col = $S.Scn.Col; $last = ''
    for ($x = $x0; $x -lt $x1; $x++) {
        $cc = $ch[$y, $x]
        if ($cc -eq ' ') { [void]$sb.Append(' '); continue }
        $k = $col[$y, $x]
        if ($k -ne $last) { [void]$sb.Append($k); $last = $k }
        [void]$sb.Append($cc)
    }
    if ($last) { [void]$sb.Append($R) }
    $sb.ToString()
}
function Row-Refresh([int]$y) {
    if ($y -lt 0 -or $y -ge $S.WH) { return '' }
    $w = $S.Scn.W; $l = $S.UiL[$y]; $r2 = $S.UiR[$y]
    if ($l -lt 0) { return "$E[$($y + 1);1H" + (Seg $y 0 $w) }
    $out = "$E[$($y + 1);1H" + (Seg $y 0 $l)
    if ($r2 -lt $w) { $out += "$E[$($y + 1);$($r2 + 1)H" + (Seg $y $r2 $w) }
    $out
}
function Compose($items) {
    $hh = $S.WH
    $top = Half ($hh - $S.N); if ($top -lt 0) { $top = 0 }
    $S.Top = $top
    $S.UiL = New-Object int[] $hh; $S.UiR = New-Object int[] $hh
    for ($y = 0; $y -lt $hh; $y++) { $S.UiL[$y] = -1; $S.UiR[$y] = -1 }
    $byRow = @{}
    foreach ($it in $items) {
        $y = $top + $it.Row
        if ($y -lt $hh) { $S.UiL[$y] = $it.X; $S.UiR[$y] = $it.X + $it.W; $byRow[$y] = $it }
    }
    $sw = $S.Scn.W
    $sb = New-Object System.Text.StringBuilder
    for ($y = 0; $y -lt $hh; $y++) {
        [void]$sb.Append("$E[$($y + 1);1H")
        $it = $byRow[$y]
        if ($it) {
            [void]$sb.Append((Seg $y 0 $it.X)); [void]$sb.Append($it.Txt); [void]$sb.Append($R)
            [void]$sb.Append((Seg $y ($it.X + $it.W) $sw))
        } else { [void]$sb.Append((Seg $y 0 $sw)) }
    }
    [Console]::Write($sb.ToString())
    foreach ($p in $S.Scn.Parts) { $p.F = $true }
}
function Scene-Tick([int]$f) {
    $sc = $S.Scn
    if (-not $sc) { return '' }
    $sb = New-Object System.Text.StringBuilder
    if ($sc.Anim) { [void]$sb.Append([string](& $sc.Anim $sc $f)) }
    foreach ($p in $sc.Parts) { [void]$sb.Append([string](Part-Step $sc $p $f)) }
    $sb.ToString()
}
function Part-Step($sc, $p, [int]$f) {
    if ($p.D) { return (Drop-Step $sc $p) }
    $ww = $sc.W; $hh = $sc.H; $len = $p.T.Length
    $p.BX = $p.BX + $p.VX; $p.Y = $p.Y + $p.VY
    if ($p.VY -gt 0 -and $p.Y -ge $hh) {
        $p.Y = -1 - $RngP.NextDouble() * 3; $p.BX = $RngP.NextDouble() * $ww
        if ($p.Tip -and $sc.Data.Tips.Count -gt 0) { $tp = $sc.Data.Tips[$RngP.Next($sc.Data.Tips.Count)]; $p.BX = $tp[0] + 0.5; $p.Y = $tp[1] }
    } elseif ($p.VY -lt 0 -and $p.Y -lt -1) {
        $p.Y = $p.SY - $RngP.NextDouble() * 2; $p.BX = $RngP.NextDouble() * $ww
    }
    if ($p.VY -eq 0) {
        if ($p.VX -gt 0 -and $p.BX -gt $ww + 1) { $p.BX = -$len - $RngP.NextDouble() * 40; $p.Y = 3 + $RngP.NextDouble() * [Math]::Max(1, $hh - 8) }
        elseif ($p.VX -lt 0 -and $p.BX -lt -$len - 1) { $p.BX = $ww + $RngP.NextDouble() * 40; $p.Y = 3 + $RngP.NextDouble() * [Math]::Max(1, $hh - 8) }
    } elseif ($p.BX -ge $ww) { $p.BX = $p.BX - $ww } elseif ($p.BX -lt 0) { $p.BX = $p.BX + $ww }
    $p.X = $p.BX + [Math]::Sin($f * $p.Fq + $p.Ph) * $p.Sw
    if ($p.Spin -and $RngP.NextDouble() -lt 0.07) { $p.T = [string]$p.Spin[$RngP.Next($p.Spin.Length)]; $p.F = $true }
    $nx = [int][Math]::Floor($p.X); $ny = [int][Math]::Floor($p.Y)
    if (-not $p.F -and $nx -eq $p.IX -and $ny -eq $p.IY) { return '' }
    $p.F = $false
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $len; $i++) { [void]$sb.Append((Cell-Restore ($p.IX + $i) $p.IY)) }
    for ($i = 0; $i -lt $len; $i++) { [void]$sb.Append((Cell-Draw ($nx + $i) $ny ([string]$p.T[$i]) $p.K)) }
    $p.IX = $nx; $p.IY = $ny
    $sb.ToString()
}
function Drop-Step($sc, $p) {
    $oh = $p.IY
    $p.Y = $p.Y + $p.VY
    $nh = [int][Math]::Floor($p.Y)
    if ($nh -eq $oh) { return '' }
    $sb = New-Object System.Text.StringBuilder
    $x = $p.IX; $ml = $MatrixChars.Length
    for ($y = $oh + 1; $y -le $nh; $y++) {
        [void]$sb.Append((Cell-Draw $x ($y - 1) ([string]$MatrixChars[$RngP.Next($ml)]) $MG))
        [void]$sb.Append((Cell-Draw $x $y ([string]$MatrixChars[$RngP.Next($ml)]) $MW))
        [void]$sb.Append((Cell-Draw $x ($y - [int]($p.L / 2)) ([string]$MatrixChars[$RngP.Next($ml)]) $MD))
        [void]$sb.Append((Cell-Restore $x ($y - $p.L)))
    }
    $p.IY = $nh
    if ($nh - $p.L -gt $sc.H) {
        $p.IX = $RngP.Next($sc.W); $p.L = $RngP.Next(5, 17); $p.VY = 0.25 + $RngP.NextDouble() * 0.6
        $p.Y = -$RngP.NextDouble() * 10; $p.IY = [int][Math]::Floor($p.Y)
    }
    $sb.ToString()
}
function Twinkle($sc, [int]$n) {
    $st = $sc.Data.Stars; if (-not $st -or $st.Count -eq 0) { return '' }
    $cs = $sc.Data.StarCols; $chs = $sc.Data.StarChars
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $n; $i++) {
        $s0 = $st[$RngP.Next($st.Count)]
        $sy = $s0[1]; $sx = $s0[0]; $cur = $sc.Ch[$sy, $sx]
        if ($chs.IndexOf($cur) -lt 0) { continue }
        [void]$sb.Append((Set-Cell $s0[0] $s0[1] ([string]$chs[$RngP.Next($chs.Length)]) $cs[$RngP.Next($cs.Count)]))
    }
    $sb.ToString()
}

# ===== SAKURA : cerisiers en fleurs, petales qui tombent =====
function Sakura-Tree([int]$cx, [int]$base, [int]$hgt, [int]$maxR, $pk, [string]$tr, [string]$tr2) {
    if ($hgt -lt 5) { return }
    $trunkTop = $base - [int]($hgt * 0.45)
    for ($y = $base; $y -ge $trunkTop; $y--) {
        Plot $cx $y '█' $tr; Plot ($cx + 1) $y '▌' $tr2
        if ($y -gt $base - 2) { Plot ($cx - 1) $y '▐' $tr2; Plot ($cx + 2) $y '▌' $tr2 }
    }
    $by = $trunkTop + 1
    for ($i = 1; $i -le [int]($hgt * 0.3); $i++) { Plot ($cx - $i) ($by - [int]($i / 2)) '\' $tr; Plot ($cx + 1 + $i) ($by - [int]($i / 2)) '/' $tr }
    $rx = [Math]::Max(4, [Math]::Min([int]($hgt * 0.95), $maxR)); $ry = [Math]::Max(2, [int]($hgt * 0.32))
    $cy = $trunkTop - [int]($ry * 0.4)
    $blobs = @(@(0.0, 0.0, 1.0), @((-0.55), 0.35, 0.7), @(0.55, 0.35, 0.7), @(0.0, (-0.6), 0.65))
    foreach ($bl in $blobs) {
        $bx = $cx + [int]($bl[0] * $rx); $byy = $cy + [int]($bl[1] * $ry)
        $sx = [Math]::Max(2.0, $rx * $bl[2]); $sy = [Math]::Max(1.0, $ry * $bl[2])
        for ($y = [int]($byy - $sy); $y -le [int]($byy + $sy); $y++) {
            for ($x = [int]($bx - $sx); $x -le [int]($bx + $sx); $x++) {
                $dx = ($x - $bx) / $sx; $dy = ($y - $byy) / $sy
                if ($dx * $dx + $dy * $dy -le 1 - $Rng.NextDouble() * 0.25) {
                    $q = $Rng.NextDouble()
                    if ($q -lt 0.42) { $chr = '▓' } elseif ($q -lt 0.65) { $chr = '█' } elseif ($q -lt 0.85) { $chr = '▒' } elseif ($q -lt 0.95) { $chr = '░' } else { $chr = '•' }
                    Plot $x $y $chr (Pick $pk)
                }
            }
        }
    }
}
function Scene-Sakura([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $pk = @((RGB 255 190 220), (RGB 255 150 200), (RGB 240 110 170), (RGB 255 220 238), (RGB 215 85 145))
    $tr = RGB 110 64 52; $tr2 = RGB 78 45 38
    Add-Stars 0 ([int]($hh * 0.5)) 0.006 @((RGB 120 80 110), (RGB 90 60 90)) '·.'
    for ($x = 0; $x -lt $ww; $x++) {
        if ($Rng.NextDouble() -lt 0.14) { Plot $x $g '•' (Pick $pk) } else { Plot $x $g '▀' (RGB 75 38 56) }
        if ($Rng.NextDouble() -lt 0.06) { Plot $x ($g - 1) '·' (Pick $pk) }
    }
    $th = [Math]::Max(8, [Math]::Min(26, [int]($hh * 0.6)))
    if ($m -ge 10) {
        Sakura-Tree (Half $m) ($g - 1) $th ([int]($m * 0.75)) $pk $tr $tr2
        Sakura-Tree ($ww - 1 - (Half $m)) ($g - 1) $th ([int]($m * 0.75)) $pk $tr $tr2
    }
    if ($m -ge 28) {
        Sakura-Tree ([int]($m * 0.12)) ($g - 1) ([int]($th * 0.55)) 8 $pk $tr $tr2
        Sakura-Tree ($ww - 1 - [int]($m * 0.12)) ($g - 1) ([int]($th * 0.55)) 8 $pk $tr $tr2
    }
    $n = Part-Count 48
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '•·°*•') (Pick $pk) (RndD 0.04 0.16) (RndD 0.1 0.28) 1.3 }
}

# ===== GLACE : glaciers, aurore boreale, neige =====
function Aurora-Fill($sc, [int]$f, [bool]$emit) {
    $ah = $sc.Data.AurH; $pal = $sc.Data.AurPal
    for ($x = 0; $x -lt $sc.W; $x++) {
        $yc = ($ah - 1) / 2.0 + ($ah / 2.8) * [Math]::Sin($x * 0.045 + $f * 0.035) + 0.6 * [Math]::Sin($x * 0.13 - $f * 0.05)
        $pp = $pal[[int]((0.5 + 0.5 * [Math]::Sin($x * 0.02 + $f * 0.02)) * 7)]
        for ($y = 0; $y -lt $ah; $y++) {
            $d = [Math]::Abs($y - $yc)
            if ($d -lt 0.45) { $sc.Ch[$y, $x] = '▒'; $sc.Col[$y, $x] = $pp[2] }
            elseif ($d -lt 0.9) { $sc.Ch[$y, $x] = '░'; $sc.Col[$y, $x] = $pp[1] }
            elseif ($d -lt 1.3) { $sc.Ch[$y, $x] = '·'; $sc.Col[$y, $x] = $pp[0] }
            else { $sc.Ch[$y, $x] = ' ' }
        }
    }
    if (-not $emit) { return '' }
    $sb = New-Object System.Text.StringBuilder
    for ($y = 0; $y -lt $ah; $y++) { [void]$sb.Append((Row-Refresh $y)) }
    $sb.ToString()
}
function Scene-Glace([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $Scn.Data.AurH = [Math]::Max(3, [Math]::Min(6, [int]($hh / 8)))
    $Scn.Data.AurPal = for ($i = 0; $i -le 7; $i++) {
        $mx = $i / 7.0; $r0 = 60 + 110 * $mx; $g0 = 255 - 120 * $mx; $b0 = 190 + 65 * $mx
        ,@((RGB ([int]($r0 * 0.35)) ([int]($g0 * 0.35)) ([int]($b0 * 0.35))), (RGB ([int]($r0 * 0.65)) ([int]($g0 * 0.65)) ([int]($b0 * 0.65))), (RGB ([int]$r0) ([int]$g0) ([int]$b0)))
    }
    Add-Stars $Scn.Data.AurH ([int]($hh * 0.6)) 0.012 @((RGB 200 225 255), (RGB 140 180 230), (RGB 255 255 255)) '··.*'
    $snow = RGB 245 250 255; $ice1 = RGB 200 230 255; $ice2 = RGB 140 195 245; $deep = RGB 40 80 145
    $sh1 = RGB 170 205 240; $sh2 = RGB 110 165 225; $sdeep = RGB 28 58 115
    $np = [Math]::Max(3, [int]($ww / 20))
    $peaks = for ($i = 0; $i -lt $np; $i++) { ,@((RndI 0 ($ww - 1)), (RndI 5 ([Math]::Max(6, [Math]::Min(20, [int]($hh * 0.45))))), (RndD 0.5 0.9)) }
    for ($x = 0; $x -lt $ww; $x++) {
        $best = 0.0; $bx = 0
        foreach ($pq in $peaks) { $hv = $pq[1] - [Math]::Abs($x - $pq[0]) * $pq[2]; if ($hv -gt $best) { $best = $hv; $bx = $pq[0] } }
        $hgt = [int][Math]::Floor($best); $right = $x -gt $bx
        for ($k = 0; $k -lt $hgt; $k++) {
            $y = $g - 1 - $k; $d = $hgt - 1 - $k
            if ($d -eq 0) { Plot $x $y '▄' $snow }
            elseif ($d -le 2) { if ($right) { Plot $x $y '█' $ice1 } else { Plot $x $y '█' $snow } }
            elseif ($d -le 4) { if ($right) { Plot $x $y '▓' $sh1 } else { Plot $x $y '▓' $ice1 } }
            elseif ($d -le 7) { if ($right) { Plot $x $y '▒' $sh2 } else { Plot $x $y '▒' $ice2 } }
            else { if ($right) { Plot $x $y '█' $sdeep } else { Plot $x $y '█' $deep } }
        }
    }
    for ($x = 0; $x -lt $ww; $x++) { if ($Rng.NextDouble() -lt 0.5) { Plot $x $g '≈' (RGB 70 140 215) } else { Plot $x $g '~' (RGB 100 175 240) } }
    for ($i = 0; $i -lt [Math]::Max(2, [int]($ww / 30)); $i++) {
        $ix = RndI 0 ($ww - 6)
        Plot $ix ($g - 1) '▄' $snow; Plot ($ix + 1) ($g - 1) '█' $snow; Plot ($ix + 2) ($g - 1) '█' $ice1; Plot ($ix + 3) ($g - 1) '▄' $ice1
    }
    [void](Aurora-Fill $Scn 0 $false)
    $n = Part-Count 58
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '*·•°*') (Pick @((RGB 245 250 255), (RGB 200 230 255), (RGB 160 205 245))) (RndD -0.03 0.03) (RndD 0.08 0.22) 1.1 }
    $Scn.Anim = 'Anim-Glace'
}
function Anim-Glace($sc, [int]$f) {
    $out = ''
    if ($f % 6 -eq 0) { $out = Aurora-Fill $sc $f $true }
    $out + (Twinkle $sc 1)
}

# ===== NEON : ville cyberpunk, fenetres qui clignotent, pluie =====
function Scene-Neon([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    Add-Stars 0 ([int]($hh * 0.55)) 0.016 @((RGB 140 120 220), (RGB 90 80 160), (RGB 200 180 255), (RGB 255 120 230)) '··.+*'
    $neon = @((RGB 0 255 255), (RGB 255 40 210), (RGB 170 70 255))
    $lit = @((RGB 0 240 255), (RGB 255 70 200), (RGB 255 220 110), (RGB 190 120 255))
    $body = @((RGB 26 20 54), (RGB 20 24 50), (RGB 34 18 50))
    $Scn.Data.Win = New-Object System.Collections.Generic.List[object]
    $Scn.Data.Ant = New-Object System.Collections.Generic.List[object]
    $Scn.Data.Lit = $lit; $Scn.Data.Off = RGB 52 42 92
    $x = 0
    while ($x -lt $ww) {
        $bw = RndI 4 11; $bh = RndI 4 ([Math]::Max(5, [Math]::Min(18, [int]($hh * 0.42))))
        $bc = Pick $body; $ec = Pick $neon
        for ($y = $g - $bh + 1; $y -le $g; $y++) { for ($xx = $x; $xx -lt $x + $bw; $xx++) { Plot $xx $y '█' $bc } }
        for ($xx = $x; $xx -lt $x + $bw; $xx++) { Plot $xx ($g - $bh + 1) '▀' $ec }
        for ($y = $g - $bh + 3; $y -le $g - 1; $y += 2) {
            for ($xx = $x + 1; $xx -lt $x + $bw - 1; $xx += 2) {
                if ($Rng.NextDouble() -lt 0.5) { Plot $xx $y '▪' (Pick $lit) } else { Plot $xx $y '▪' $Scn.Data.Off }
                $Scn.Data.Win.Add(@($xx, $y))
            }
        }
        if ($bw -ge 5 -and $Rng.NextDouble() -lt 0.35) {
            $ax = $x + (Half $bw); $ah = RndI 2 4
            for ($k = 1; $k -lt $ah; $k++) { Plot $ax ($g - $bh + 1 - $k) '│' (RGB 90 80 140) }
            Plot $ax ($g - $bh + 1 - $ah) '•' (RGB 255 50 60)
            $Scn.Data.Ant.Add(@($ax, ($g - $bh + 1 - $ah)))
        }
        $x += $bw + (RndI 0 2)
    }
    $n = Part-Count 32
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '|¦|') (Pick @((RGB 60 85 160), (RGB 95 65 160), (RGB 40 120 175))) 0 (RndD 0.7 1.25) 0 }
    $Scn.Data.AntOn = RGB 255 50 60; $Scn.Data.AntOff = RGB 80 20 30
    $Scn.Anim = 'Anim-Neon'
}
function Anim-Neon($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    if ($f % 2 -eq 0 -and $sc.Data.Win.Count -gt 0) {
        for ($i = 0; $i -lt 2; $i++) {
            $wn = $sc.Data.Win[$RngP.Next($sc.Data.Win.Count)]
            if ($RngP.NextDouble() -lt 0.5) { $k = $sc.Data.Lit[$RngP.Next($sc.Data.Lit.Count)] } else { $k = $sc.Data.Off }
            [void]$sb.Append((Set-Cell $wn[0] $wn[1] '▪' $k))
        }
    }
    if ($f % 15 -eq 0) {
        if ((($f / 15) % 2) -eq 0) { $k = $sc.Data.AntOn } else { $k = $sc.Data.AntOff }
        foreach ($a in $sc.Data.Ant) { [void]$sb.Append((Set-Cell $a[0] $a[1] '•' $k)) }
    }
    [void]$sb.Append((Twinkle $sc 1))
    $sb.ToString()
}

# ===== FEU : flammes vivantes, braises qui montent =====
function Flame-Col($sc, [int]$x, [int]$f, $rng, [bool]$emit) {
    $fh = $sc.Data.FH; $g = $sc.H - 1; $fc = $sc.Data.FC
    $v = 0.5 + 0.5 * [Math]::Sin($x * 0.23 + $f * 0.17) * [Math]::Cos($x * 0.071 - $f * 0.09)
    $hf = [int][Math]::Round($fh * (0.3 + 0.7 * $v) * (0.7 + 0.3 * $rng.NextDouble()))
    $sb = New-Object System.Text.StringBuilder
    for ($k = 0; $k -lt $fh; $k++) {
        $y = $g - 1 - $k
        if ($k -lt $hf) {
            $tt = $k / [Math]::Max(1, $hf)
            if ($tt -lt 0.25) { $sc.Ch[$y, $x] = '█'; $sc.Col[$y, $x] = $fc[0] }
            elseif ($tt -lt 0.5) { $sc.Ch[$y, $x] = '▓'; $sc.Col[$y, $x] = $fc[1] }
            elseif ($tt -lt 0.75) { $sc.Ch[$y, $x] = '▒'; $sc.Col[$y, $x] = $fc[2] }
            else { $sc.Ch[$y, $x] = '░'; $sc.Col[$y, $x] = $fc[3] }
        } else { $sc.Ch[$y, $x] = ' ' }
        if ($emit) { [void]$sb.Append((Cell-Restore $x $y)) }
    }
    $sb.ToString()
}
function Scene-Feu([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $Scn.Data.FH = [Math]::Max(4, [Math]::Min(10, [int]($hh / 5)))
    $Scn.Data.FC = @((RGB 255 245 180), (RGB 255 195 50), (RGB 255 115 0), (RGB 215 40 0))
    Add-Stars 0 ([int]($hh * 0.6)) 0.006 @((RGB 120 30 10), (RGB 90 20 10), (RGB 160 50 10)) '·.'
    for ($x = 0; $x -lt $ww; $x++) { Plot $x $g '▀' (RGB 140 30 0); [void](Flame-Col $Scn $x 0 $Rng $false) }
    $n = Part-Count 40
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '·•*·°') (Pick @((RGB 255 225 100), (RGB 255 160 40), (RGB 255 90 20))) (RndD -0.04 0.04) (RndD -0.45 -0.15) 0.9 @{ SY = ($g - 1) } }
    $Scn.Anim = 'Anim-Feu'
}
function Anim-Feu($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    $n = [Math]::Max(4, [int]($sc.W / 7))
    for ($i = 0; $i -lt $n; $i++) { [void]$sb.Append((Flame-Col $sc ($RngP.Next($sc.W)) $f $RngP $true)) }
    $sb.ToString()
}

# ===== MATRIX : pluie de code =====
function Scene-Matrix([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H
    $bgc = @((RGB 0 55 18), (RGB 0 40 14), (RGB 0 70 24))
    $Scn.Data.Bg = New-Object System.Collections.Generic.List[object]
    $n = [int]($ww * $hh * 0.05)
    for ($i = 0; $i -lt $n; $i++) { $x = $Rng.Next($ww); $y = $Rng.Next($hh); Plot $x $y (PickC $MatrixChars) (Pick $bgc); $Scn.Data.Bg.Add(@($x, $y)) }
    $Scn.Data.BgC = $bgc
    $nd = [Math]::Max(8, [int]($ww / 3.2))
    for ($i = 0; $i -lt $nd; $i++) {
        $y = RndD (-$hh) $hh
        $Scn.Parts.Add(@{ D = $true; IX = $Rng.Next($ww); Y = $y; IY = [int][Math]::Floor($y); VY = (RndD 0.25 0.85); L = (RndI 5 16) })
    }
    $Scn.Anim = 'Anim-Matrix'
}
function Anim-Matrix($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 5; $i++) {
        $b = $sc.Data.Bg[$RngP.Next($sc.Data.Bg.Count)]
        [void]$sb.Append((Set-Cell $b[0] $b[1] ([string]$MatrixChars[$RngP.Next($MatrixChars.Length)]) $sc.Data.BgC[$RngP.Next(3)]))
    }
    $sb.ToString()
}

# ===== OCEAN : fond marin, algues, poissons, bulles =====
function Wave-Fill($sc, [int]$f, [bool]$emit) {
    $wc = $sc.Data.WC
    for ($x = 0; $x -lt $sc.W; $x++) {
        $v = [Math]::Sin($x * 0.25 + $f * 0.09)
        if ($v -gt 0.35) { $sc.Ch[0, $x] = '≈'; $sc.Col[0, $x] = $wc[0] } elseif ($v -gt -0.35) { $sc.Ch[0, $x] = '~'; $sc.Col[0, $x] = $wc[1] } else { $sc.Ch[0, $x] = '-'; $sc.Col[0, $x] = $wc[2] }
        if ([Math]::Sin($x * 0.17 - $f * 0.07) -gt 0.55) { $sc.Ch[1, $x] = '~'; $sc.Col[1, $x] = $wc[2] } else { $sc.Ch[1, $x] = ' ' }
    }
    if ($emit) { return (Row-Refresh 0) + (Row-Refresh 1) }
    ''
}
function Scene-Ocean([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $Scn.Data.WC = @((RGB 160 235 255), (RGB 80 185 245), (RGB 40 120 200))
    for ($i = 0; $i -lt [Math]::Max(2, [int]($ww / 35)); $i++) {
        $x0 = $Rng.Next($ww); $ln = RndI 6 ([Math]::Max(7, [int]($hh * 0.4)))
        for ($k = 0; $k -lt $ln; $k++) { Plot ($x0 + [int]($k * 0.6)) (2 + $k) '░' (RGB 18 55 80) }
    }
    for ($x = 0; $x -lt $ww; $x++) {
        Plot $x $g '▀' (RGB 170 140 85)
        if ($Rng.NextDouble() -lt 0.25) { Plot $x ($g - 1) '▄' (RGB 135 110 65) }
        if ($Rng.NextDouble() -lt 0.04) { Plot $x $g '°' (RGB 235 205 165) }
    }
    for ($i = 0; $i -lt [Math]::Max(2, [int]($ww / 25)); $i++) {
        $x0 = $Rng.Next($ww)
        Plot $x0 ($g - 1) '▄' (RGB 95 100 115); Plot ($x0 + 1) ($g - 1) '█' (RGB 80 85 100); Plot ($x0 + 2) ($g - 1) '█' (RGB 70 72 88); Plot ($x0 + 3) ($g - 1) '▄' (RGB 95 100 115)
        Plot ($x0 + 1) ($g - 2) '▄' (RGB 110 115 130); Plot ($x0 + 2) ($g - 2) '▄' (RGB 95 100 115)
        $cx = $Rng.Next($ww); $kc = Pick @((RGB 255 110 100), (RGB 255 160 90), (RGB 255 90 170))
        Plot $cx ($g - 1) '♣' $kc; Plot ($cx + 1) ($g - 2) '♣' $kc; Plot ($cx + 2) ($g - 1) '♣' $kc; Plot ($cx + 1) ($g - 1) '¤' $kc
    }
    $Scn.Data.Weed = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt [Math]::Max(3, [int]($ww / 8)); $i++) {
        $x0 = $Rng.Next($ww); $hw = RndI 3 ([Math]::Max(4, [Math]::Min(11, [int]($hh / 4))))
        $wc = Pick @((RGB 40 190 90), (RGB 25 150 75), (RGB 70 210 110))
        for ($k = 0; $k -lt $hw; $k++) {
            $y = $g - 1 - $k
            if ($k % 2 -eq 0) { Plot $x0 $y '(' $wc } else { Plot $x0 $y ')' $wc }
            $Scn.Data.Weed.Add(@($x0, $y))
        }
    }
    [void](Wave-Fill $Scn 0 $false)
    $nb = Part-Count 18
    for ($i = 0; $i -lt $nb; $i++) { Add-Part (PickC 'o°·Oo') (Pick @((RGB 170 225 255), (RGB 120 200 255))) (RndD -0.02 0.02) (RndD -0.32 -0.12) 0.6 @{ SY = ($g - 1) } }
    $fish = @(@('><>', 1), @('<><', -1), @('><(((°>', 1), @('<°)))><', -1), @('><>', 1), @('<><', -1))
    $fc = @((RGB 255 150 50), (RGB 255 220 60), (RGB 80 230 255), (RGB 255 110 180), (RGB 160 255 120))
    $nf = Part-Count 7
    for ($i = 0; $i -lt $nf; $i++) {
        $fs = $fish[$i % $fish.Count]
        Add-Part $fs[0] (Pick $fc) ($fs[1] * (RndD 0.18 0.45)) 0 0 @{ Y = (RndD 3 ([Math]::Max(4, $hh - 5))) }
    }
    $Scn.Anim = 'Anim-Ocean'
}
function Anim-Ocean($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    if ($f % 4 -eq 0) { [void]$sb.Append((Wave-Fill $sc $f $true)) }
    if ($f % 12 -eq 0) {
        foreach ($wd in $sc.Data.Weed) {
            $wy = $wd[1]; $wx = $wd[0]; $cur = [string]$sc.Ch[$wy, $wx]; $wk = $sc.Col[$wy, $wx]
            if ($cur -eq '(') { $nw = ')' } elseif ($cur -eq ')') { $nw = '(' } else { continue }
            [void]$sb.Append((Set-Cell $wx $wy $nw $wk))
        }
    }
    $sb.ToString()
}

# ===== SYNTHWAVE : soleil couchant, palmier, grille qui defile =====
function Grid-Fill($sc, [int]$f, [bool]$emit) {
    $hz = $sc.Data.HZ; $vp = $sc.W / 2.0
    $sb = New-Object System.Text.StringBuilder
    for ($y = $hz + 1; $y -lt $sc.H; $y++) {
        $d = $y - $hz
        $isLine = (((($d * $d * 0.5) - $f * 0.4) % 4 + 4) % 4) -lt 1.0
        $spc = 2.0 + $d * 2.4
        for ($x = 0; $x -lt $sc.W; $x++) {
            $dx = $x - $vp
            if (([Math]::Abs($dx) % $spc) -lt 1) {
                if ([Math]::Abs($dx) -lt 1) { $c2 = '│' } elseif ($dx -lt 0) { $c2 = '/' } else { $c2 = '\' }
                $sc.Ch[$y, $x] = $c2; $sc.Col[$y, $x] = $sc.Data.GV
            } elseif ($isLine) { $sc.Ch[$y, $x] = '─'; $sc.Col[$y, $x] = $sc.Data.GL }
            else { $sc.Ch[$y, $x] = ' ' }
        }
        if ($emit) { [void]$sb.Append((Row-Refresh $y)) }
    }
    $sb.ToString()
}
function Scene-Synth([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H
    $hz = $hh - [Math]::Max(5, [int]($hh * 0.2)); $Scn.Data.HZ = $hz
    Add-Stars 0 ($hz - 1) 0.02 @((RGB 255 120 220), (RGB 180 110 255), (RGB 255 255 255), (RGB 120 90 200)) '··.+*'
    if ($m -ge 12) {
        $cx = $ww - 1 - (Half $m); $sr = [Math]::Max(4, [Math]::Min((Half $m) - 2, 11)); $ry = [Math]::Max(2, [int]($sr * 0.55))
        for ($y = $hz - $ry; $y -lt $hz; $y++) {
            $dy = ($hz - $y) / [double]$ry
            if ($dy -gt 1 -or ($hz - $y) -eq 1 -or ($hz - $y) -eq 3) { continue }
            $hw = [int]($sr * [Math]::Sqrt(1 - $dy * $dy)); $tt = 1 - $dy
            $k = RGB 255 ([int](220 - 160 * $tt)) ([int](80 + 80 * $tt))
            for ($x = $cx - $hw; $x -le $cx + $hw; $x++) { Plot $x $y '█' $k }
        }
        $px = [Math]::Max(3, (Half $m) - 2); $ph = [Math]::Max(5, [Math]::Min(13, [int]($hz * 0.5)))
        $pc = RGB 70 25 95; $lc = RGB 150 35 150
        for ($k = 0; $k -lt $ph; $k++) { Plot ($px + [int](2 * [Math]::Sin($k / [double]$ph * 1.6))) ($hz - 1 - $k) '▐' $pc }
        $tx = $px + [int](2 * [Math]::Sin(1.6)); $ty = $hz - $ph
        for ($k = 1; $k -le 8; $k++) { $yy = $ty + [int]($k * $k / 16.0); Plot ($tx - $k) $yy '▀' $lc; Plot ($tx + $k) $yy '▀' $lc }
        for ($k = 1; $k -le 5; $k++) { $yy = $ty - [int]($k / 2.0); Plot ($tx - $k) $yy '▄' $lc; Plot ($tx + $k) $yy '▄' $lc }
        Plot $tx ($ty - 1) '▄' $lc
    }
    for ($x = 0; $x -lt $ww; $x++) { Plot $x $hz '─' (RGB 255 70 200) }
    $Scn.Data.GL = RGB 190 40 180; $Scn.Data.GV = RGB 120 40 170
    [void](Grid-Fill $Scn 0 $false)
    $Scn.Anim = 'Anim-Synth'
}
function Anim-Synth($sc, [int]$f) {
    $out = ''
    if ($f % 6 -eq 0) { $out = Grid-Fill $sc ([int]($f / 6)) $true }
    $out + (Twinkle $sc 2)
}

# ===== OR : tresor, pieces qui tombent, eclats =====
function Chest([int]$x, [int]$y) {
    $wd = RGB 130 75 30; $wl = RGB 175 105 40; $lk = RGB 255 215 0
    for ($i = 1; $i -le 6; $i++) { Plot ($x + $i) $y '▄' $wl }
    Plot $x ($y + 1) '█' $wd; for ($i = 1; $i -le 6; $i++) { Plot ($x + $i) ($y + 1) '▓' $wl }; Plot ($x + 7) ($y + 1) '█' $wd
    Plot ($x + 3) ($y + 1) '◘' $lk; Plot ($x + 4) ($y + 1) '◘' $lk
    Plot $x ($y + 2) '█' $wd; for ($i = 1; $i -le 6; $i++) { Plot ($x + $i) ($y + 2) '▓' $wd }; Plot ($x + 7) ($y + 2) '█' $wd
}
function Scene-Or([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    Add-Stars 0 ([int]($hh * 0.7)) 0.01 @((RGB 140 110 30), (RGB 110 85 25), (RGB 180 140 40)) '··.'
    $gold = @((RGB 255 215 0), (RGB 235 175 20), (RGB 255 236 130), (RGB 200 140 10), (RGB 255 200 60))
    $nm = [Math]::Max(3, [int]($ww / 28))
    $mounds = for ($i = 0; $i -lt $nm; $i++) { ,@((RndI 0 ($ww - 1)), (RndI 3 ([Math]::Max(4, [Math]::Min(10, [int]($hh / 5)))))) }
    $Scn.Data.Pile = New-Object System.Collections.Generic.List[object]
    for ($x = 0; $x -lt $ww; $x++) {
        $best = 0.0
        foreach ($md in $mounds) { $u = ($x - $md[0]) / ($md[1] * 3.2); $hv = $md[1] * (1 - $u * $u); if ($hv -gt $best) { $best = $hv } }
        $hgt = [int][Math]::Round($best)
        for ($k = 0; $k -lt $hgt; $k++) {
            $y = $g - $k
            if ($k -eq $hgt - 1) { Plot $x $y '▄' (Pick $gold) } else { Plot $x $y (PickC 'oO©ø•0o') (Pick $gold) }
            $Scn.Data.Pile.Add(@($x, $y))
        }
    }
    if ($m -ge 12) { Chest ((Half $m) - 4) ($g - 3); Chest ($ww - (Half $m) - 4) ($g - 3) }
    $n = Part-Count 26
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '•o♦·*') (Pick $gold) (RndD -0.03 0.03) (RndD 0.15 0.4) 0.5 }
    $Scn.Data.Spk = New-Object System.Collections.Generic.List[object]
    $Scn.Data.Plus = RGB 255 240 160
    $Scn.Anim = 'Anim-Or'
}
function Anim-Or($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    $spk = $sc.Data.Spk
    for ($i = $spk.Count - 1; $i -ge 0; $i--) {
        $s0 = $spk[$i]; $s0[2] = $s0[2] - 1
        if ($s0[2] -le 0) { [void]$sb.Append((Cell-Restore $s0[0] $s0[1])); $spk.RemoveAt($i) }
        elseif ($s0[2] -eq 3) { [void]$sb.Append((Cell-Draw $s0[0] $s0[1] '+' $sc.Data.Plus)) }
    }
    if ($sc.Data.Pile.Count -gt 0 -and $RngP.NextDouble() -lt 0.5) {
        $pc = $sc.Data.Pile[$RngP.Next($sc.Data.Pile.Count)]
        $spk.Add(@($pc[0], $pc[1], 6))
        [void]$sb.Append((Cell-Draw $pc[0] $pc[1] '*' $White))
    }
    [void]$sb.Append((Twinkle $sc 1))
    $sb.ToString()
}

# ===== TOXIQUE : slime qui coule, bassin, barils =====
function Barrel([int]$x, [int]$y) {
    $b1 = RGB 225 200 40; $b2 = RGB 160 140 25; $dk = RGB 60 50 10
    $rows = @('▄███▄', '█▬▬▬█', '██▲██', '▀███▀')
    for ($ry = 0; $ry -lt 4; $ry++) {
        for ($i = 0; $i -lt 5; $i++) {
            $chr = [string]$rows[$ry][$i]
            if ($chr -eq '▬' -or $chr -eq '▲') { $k = $dk } elseif ($i -eq 4) { $k = $b2 } else { $k = $b1 }
            Plot ($x + $i) ($y + $ry) $chr $k
        }
    }
}
function Scene-Toxic([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $sl = RGB 70 210 40; $sd = RGB 55 175 30; $tip = RGB 140 255 80
    $Scn.Data.Tips = New-Object System.Collections.Generic.List[object]
    for ($x = 0; $x -lt $ww; $x++) {
        Plot $x 0 '▀' $sl
        if ($Rng.NextDouble() -lt 0.2) {
            $ln = RndI 1 ([Math]::Max(2, [Math]::Min(7, [int]($hh / 6))))
            for ($k = 1; $k -le $ln; $k++) { Plot $x $k '█' $sd }
            Plot $x ($ln + 1) '▼' $tip
            $Scn.Data.Tips.Add(@($x, ($ln + 2)))
        }
    }
    $Scn.Data.SurfC = RGB 120 255 70
    $Scn.Data.Surf = New-Object System.Collections.Generic.List[object]
    for ($x = 0; $x -lt $ww; $x++) {
        Plot $x ($g - 2) '▄' $Scn.Data.SurfC; $Scn.Data.Surf.Add(@($x, ($g - 2)))
        Plot $x ($g - 1) '▓' (RGB 70 190 35)
        Plot $x $g '█' (RGB 35 115 20)
    }
    if ($m -ge 9) { Barrel ((Half $m) - 3) ($g - 6); Barrel ($ww - (Half $m) - 2) ($g - 6) }
    Add-Stars 9 ([int]($hh * 0.7)) 0.006 @((RGB 60 120 30), (RGB 40 90 20)) '·.'
    $n = Part-Count 16
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC 'o°·O') (Pick @((RGB 160 255 90), (RGB 110 230 60))) (RndD -0.02 0.02) (RndD -0.28 -0.1) 0.5 @{ SY = ($g - 3) } }
    $nd = Part-Count 10
    for ($i = 0; $i -lt $nd; $i++) { Add-Part '•' $tip 0 (RndD 0.3 0.6) 0 @{ Tip = $true } }
    $Scn.Anim = 'Anim-Toxic'
}
function Anim-Toxic($sc, [int]$f) {
    $sb = New-Object System.Text.StringBuilder
    if ($f % 2 -eq 0 -and $sc.Data.Surf.Count -gt 0) {
        for ($i = 0; $i -lt 3; $i++) {
            $c0 = $sc.Data.Surf[$RngP.Next($sc.Data.Surf.Count)]
            $q = $RngP.NextDouble()
            if ($q -lt 0.25) { $t2 = 'o' } elseif ($q -lt 0.4) { $t2 = 'O' } else { $t2 = '▄' }
            [void]$sb.Append((Set-Cell $c0[0] $c0[1] $t2 $sc.Data.SurfC))
        }
    }
    $sb.ToString()
}

# ===== ARC-EN-CIEL : grand arc, nuages, confettis =====
function Cloud([int]$x, [int]$y) {
    $wc = @((RGB 245 245 255), (RGB 215 220 235), (RGB 190 195 215))
    foreach ($bl in @(@(0, 0, 7.0, 2.0), @(-6, 1, 5.0, 1.5), @(6, 1, 5.0, 1.5))) {
        for ($yy = -[int]$bl[3]; $yy -le [int]$bl[3]; $yy++) {
            for ($xx = -[int]$bl[2]; $xx -le [int]$bl[2]; $xx++) {
                $u = $xx / $bl[2]; $v = $yy / $bl[3]
                if ($u * $u + $v * $v -le 1) { Plot ($x + $bl[0] + $xx) ($y + $bl[1] + $yy) '█' (Pick $wc) }
            }
        }
    }
}
function Scene-Rainbow([int]$m) {
    $ww = $Scn.W; $hh = $Scn.H; $g = $hh - 1
    $rb = @((RGB 255 60 60), (RGB 255 150 30), (RGB 255 230 40), (RGB 60 220 90), (RGB 40 170 255), (RGB 90 90 255), (RGB 190 80 255))
    Add-Stars 0 ([int]($hh * 0.8)) 0.012 $rb '·.+*'
    $cx = $ww / 2.0; $cy = $hh + $hh * 0.12; $rx0 = $ww * 0.47; $ry0 = $hh * 0.98
    for ($k = 0; $k -lt 7; $k++) {
        $rx = $rx0 - $k * 2.0; $ry = $ry0 - $k * 1.0; $py = -1
        for ($x = [int]($cx - $rx); $x -le [int]($cx + $rx); $x++) {
            $u = ($x - $cx) / $rx; if ([Math]::Abs($u) -gt 1) { continue }
            $y = [int][Math]::Round($cy - $ry * [Math]::Sqrt(1 - $u * $u))
            Plot $x $y '█' $rb[$k]
            if ($py -ge 0 -and [Math]::Abs($y - $py) -gt 1) {
                $ya = [Math]::Min($y, $py) + 1; $yb = [Math]::Max($y, $py) - 1
                for ($yy = $ya; $yy -le $yb; $yy++) { Plot $x $yy '█' $rb[$k] }
            }
            $py = $y
        }
    }
    Cloud ([int]($cx - $rx0 + 4)) ($g - 2); Cloud ([int]($cx + $rx0 - 4)) ($g - 2)
    $n = Part-Count 40
    for ($i = 0; $i -lt $n; $i++) { Add-Part (PickC '▪■•♦') (Pick $rb) (RndD -0.03 0.03) (RndD 0.12 0.32) 1.0 @{ Spin = '▪■•♦▀▄' } }
    $Scn.Anim = 'Anim-Rainbow'
}
function Anim-Rainbow($sc, [int]$f) { Twinkle $sc 2 }

# ===== verification des mises a jour =====
# on lit juste un petit fichier version.txt sur le depot et on compare.
# si ya plus recent on propose le lien, on remplace RIEN tout seul (expres,
# un prog qui se remplace tout seul ca fait flipper les antivirus)
function Get-LatestVersion {
    try {
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
        $u = 'https://raw.githubusercontent.com/' + $SKRepo + '/main/version.txt?t=' + [DateTime]::UtcNow.Ticks
        $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 4 -Uri $u
        $v = ([string]$r.Content) -replace '[^0-9\.]', ''
        if ($v) { return $v.Trim('.') }
    } catch {}
    return $null
}
function Is-Newer([string]$remote, [string]$local) {
    try { return ([version]$remote) -gt ([version]$local) } catch { return $false }
}
function Show-Update {
    Task-Header 'MISE À JOUR' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Version installée : ' + $C.Bold + 'v' + $SKVersion + $R)
    TL ($S.TPad + '  ' + $C.D + 'Vérification sur GitHub...' + $R)
    $latest = Get-LatestVersion
    TL ''
    if (-not $latest) {
        TL ($S.TPad + '  ' + $C.Wa + $C.Bold + 'Impossible de vérifier (pas de connexion ?).' + $R)
        TL ($S.TPad + '  ' + $C.D + 'Réessaie plus tard.' + $R)
        TL ''
        Wait-Return
        return
    }
    if (Is-Newer $latest $SKVersion) {
        $script:SKUpdate = $latest
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + ([char]0x2191) + ' Nouvelle version disponible : v' + $latest + $R)
        TL ''
        TL ($S.TPad + '  ' + $C.W + 'Télécharge-la ici :' + $R)
        TL ($S.TPad + '  ' + $T.A1 + 'https://github.com/' + $SKRepo + '/releases/latest' + $R)
        TL ''
        TL ($S.TPad + '  ' + $C.W + $C.Bold + 'Ouvrir la page maintenant ?   [O] oui    [N] non' + $R)
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        $k = [Console]::ReadKey($true)
        if ([string]$k.KeyChar -eq 'o' -or [string]$k.KeyChar -eq 'O') {
            try { Start-Process ('https://github.com/' + $SKRepo + '/releases/latest') } catch {}
        }
        return
    }
    $script:SKUpdate = $null
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + ([char]0x221A) + ' Tu as déjà la dernière version (v' + $SKVersion + ').' + $R)
    TL ''
    Wait-Return
}

# ===== plus d'outils (les fonctions bonus) =====
# le but ici : offrir gratos ce que les gros logiciels font payer.
# tout passe par une 2e page de menu (touche +) pour pas surcharger l'ecran.

# petits helpers reutilises par les outils du dessous
function Ask-YN([string]$q) {
    TL ($S.TPad + '  ' + $C.W + $C.Bold + $q + '    ' + $T.A1 + '[O]' + $C.W + ' oui   ' + $C.D + '[N] non' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    while ($true) {
        $k = [Console]::ReadKey($true); $c = ([string]$k.KeyChar).ToLower()
        if ($c -eq 'o') { return $true }
        if ($c -eq 'n' -or [string]$k.Key -eq 'Escape') { return $false }
    }
}
function Read-Line([string]$q) {
    TL ($S.TPad + '  ' + $C.W + $q + $R)
    $row = $S.TL; $buf = ''
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    while ($true) {
        Put-At $row ($S.TPad + '  ' + $T.A1 + '> ' + $R + $C.W + $buf + $C.D + '_' + $R)
        $k = [Console]::ReadKey($true); $key = [string]$k.Key
        if ($key -eq 'Enter') { return $buf }
        if ($key -eq 'Escape') { return $null }
        if ($key -eq 'Backspace') { if ($buf.Length -gt 0) { $buf = $buf.Substring(0, $buf.Length - 1) }; continue }
        $ch = $k.KeyChar
        if ($ch -and [int][char]$ch -ge 32) { $buf = $buf + $ch }
    }
}
# lance un truc long dans son coin pendant qu'un spinner tourne, puis rend le resultat
function Run-Spin([string]$label, [scriptblock]$sb, $arg) {
    $ps = [powershell]::Create()
    [void]$ps.AddScript($sb.ToString())
    if ($PSBoundParameters.ContainsKey('arg')) { [void]$ps.AddArgument($arg) }
    $h = $ps.BeginInvoke()
    $row = $S.TL; $f = 0
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER  -  ' + $label } catch {}
    while (-not $h.IsCompleted) {
        Put-At $row ($S.TPad + '  ' + $T.Fg[($f * 6) % 64] + $Spin[$f % 4] + $R + '  ' + (Grad $label (6400 - (($f * 3) % 6400)) 2) + $R)
        Start-Sleep -Milliseconds 70; $f++
    }
    $out = $null
    try { $out = $ps.EndInvoke($h) } catch {}
    try { $ps.Dispose() } catch {}
    Put-At $row $S.TPad
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
    $out
}
# supprime vers la corbeille (recuperable), pas en dur
function To-Recycle([string]$path) {
    try { Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue } catch {}
    try {
        if (Test-Path -LiteralPath $path -PathType Container) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteDirectory($path, 'OnlyErrorDialogs', 'SendToRecycleBin'); return $true }
        if (Test-Path -LiteralPath $path) { [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($path, 'OnlyErrorDialogs', 'SendToRecycleBin'); return $true }
    } catch {}
    return $false
}

# ------------------------------------------------------------------
#  1. Tout mettre a jour (winget) - le "Software Updater" gratuit
# ------------------------------------------------------------------
function Tool-Update-Apps {
    Task-Header 'TOUT METTRE À JOUR' -NoBar
    $wg = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $wg) {
        TL ($S.TPad + '  ' + $C.Wa + $C.Bold + 'winget n''est pas dispo sur ce PC.' + $R)
        TL ($S.TPad + '  ' + $C.D + 'Il vient avec « App Installer » du Microsoft Store (Windows 10/11 à jour).' + $R)
        TL ''
        if (Ask-YN 'Ouvrir le Store pour l''installer ?') { try { Start-Process 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1' } catch {} }
        TL ''
        Wait-Return; return
    }
    TL ($S.TPad + '  ' + $C.W + 'Met à jour TOUS tes logiciels d''un coup (payant « Software Updater » ailleurs).' + $R)
    TL ''
    TL ($S.TPad + '  ' + $C.D + 'Logiciels avec une mise à jour dispo :' + $R)
    TL ''
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER  -  recherche des maj' } catch {}
    & winget upgrade --include-unknown --accept-source-agreements --disable-interactivity | Out-Host
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
    TL ''
    if (Ask-YN 'Lancer la mise à jour de tout maintenant ?') {
        TL ''
        TL ($S.TPad + '  ' + $C.D + 'Ça peut prendre un moment, laisse tourner...' + $R)
        TL ''
        try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER  -  mise à jour en cours' } catch {}
        & winget upgrade --all --include-unknown --silent --accept-source-agreements --accept-package-agreements --disable-interactivity | Out-Host
        try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
        TL ''
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Terminé. Tes logiciels sont à jour.' + $R)
    }
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  2. Supprimer les bloatwares
# ------------------------------------------------------------------
function Tool-Debloat {
    Task-Header 'SUPPRIMER LES BLOATWARES' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Vire les applis préinstallées inutiles (pubs, jeux de démo, trucs Bing...).' + $R)
    TL ($S.TPad + '  ' + $C.D + 'Réinstallables depuis le Microsoft Store si jamais tu en veux une.' + $R)
    TL ''
    $patterns = @(
        '*BingNews*', '*BingWeather*', '*BingFinance*', '*BingSports*', '*BingTranslator*',
        '*Microsoft.News*', '*Microsoft.Getstarted*', '*Microsoft.GetHelp*', '*MicrosoftOfficeHub*',
        '*MicrosoftSolitaireCollection*', '*Microsoft.People*', '*Microsoft.WindowsMaps*',
        '*WindowsFeedbackHub*', '*MixedReality.Portal*', '*Microsoft.3DBuilder*', '*Microsoft3DViewer*',
        '*Microsoft.Print3D*', '*Microsoft.SkypeApp*', '*Microsoft.Wallet*', '*Microsoft.OneConnect*',
        '*king.com*', '*CandyCrush*', '*Clipchamp*', '*MicrosoftTeams*'
    )
    $found = @(Run-Spin 'Recherche des applis inutiles' {
        param($pats)
        $ErrorActionPreference = 'SilentlyContinue'
        $seen = @{}; $res = New-Object System.Collections.Generic.List[object]
        foreach ($pat in $pats) {
            foreach ($p in @(Get-AppxPackage -AllUsers -Name $pat)) {
                if (-not $seen.ContainsKey([string]$p.PackageFullName)) { $seen[[string]$p.PackageFullName] = $true; $res.Add([pscustomobject]@{ Name = [string]$p.Name; Full = [string]$p.PackageFullName }) }
            }
        }
        $res | Sort-Object Name
    } $patterns)
    if ($found.Count -eq 0) {
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Rien à supprimer, ton PC est déjà propre !' + $R)
        TL ''; Wait-Return; return
    }
    TL ($S.TPad + '  ' + $T.A1 + $C.Bold + $found.Count + $R + $C.W + ' appli(s) inutile(s) trouvée(s) :' + $R)
    TL ''
    foreach ($p in ($found | Select-Object -First 20)) { TL ($S.TPad + '  ' + $C.D + '•  ' + $C.W + (Cut ([string]$p.Name) ($S.TBW - 8)) + $R) }
    TL ''
    if (-not (Ask-YN 'Supprimer toutes ces applis ?')) { return }
    TL ''
    $row = $S.TL; $ok = 0
    for ($i = 0; $i -lt $found.Count; $i++) {
        $p = $found[$i]
        Put-At $row ($S.TPad + '  ' + $T.Fg[($i * 4) % 64] + $Spin[$i % 4] + $R + '  ' + $C.D + 'Suppression : ' + $C.W + (Cut ([string]$p.Name) 40) + $R)
        try { Remove-AppxPackage -Package $p.Full -AllUsers -ErrorAction SilentlyContinue; $ok++ } catch {}
        try { Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -eq $p.Name } | ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue } } catch {}
    }
    Put-At $row $S.TPad
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ ' + $ok + ' appli(s) supprimée(s).' + $R)
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  3. Desinstaller un programme (+ nettoyage des restes)
# ------------------------------------------------------------------
function Tool-Uninstall {
    Task-Header 'DÉSINSTALLER UN PROGRAMME' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Désinstalle un logiciel ET nettoie les dossiers qu''il laisse derrière.' + $R)
    TL ''
    $apps = @(Run-Spin 'Lecture des programmes installés' {
        param($a)
        $ErrorActionPreference = 'SilentlyContinue'
        $keys = @(
            'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
            'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
        )
        $list = foreach ($k in $keys) {
            Get-ItemProperty -Path $k | Where-Object {
                $_.DisplayName -and $_.UninstallString -and -not $_.SystemComponent -and -not $_.ReleaseType -and -not $_.ParentKeyName -and $_.DisplayName -notmatch '^(KB\d|Security Update|Update for|Hotfix|Microsoft Visual C\+\+)'
            } | Select-Object DisplayName, DisplayVersion, Publisher, UninstallString, QuietUninstallString, InstallLocation
        }
        $list | Sort-Object DisplayName -Unique
    })
    if ($apps.Count -eq 0) { TL ($S.TPad + '  ' + $C.Wa + 'Aucun programme trouvé.' + $R); TL ''; Wait-Return; return }
    $q = Read-Line ('Tape un bout du nom du programme (' + $apps.Count + ' installés)   ·   Échap = retour')
    if ($null -eq $q) { return }
    $q = $q.Trim()
    if (-not $q) { return }
    $match = @($apps | Where-Object { $_.DisplayName -like ('*' + $q + '*') })
    TL ''
    if ($match.Count -eq 0) { TL ($S.TPad + '  ' + $C.Wa + 'Aucun programme ne correspond à « ' + $q + ' ».' + $R); TL ''; Wait-Return; return }
    if ($match.Count -gt 9) { TL ($S.TPad + '  ' + $C.Wa + $match.Count + ' résultats. Affine ta recherche (tape plus de lettres).' + $R); TL ''; Wait-Return; return }
    for ($i = 0; $i -lt $match.Count; $i++) {
        $a = $match[$i]; $ver = ''
        if ($a.DisplayVersion) { $ver = $C.D + '  v' + $a.DisplayVersion }
        TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + ($i + 1) + $R + $C.D + ']  ' + $C.W + (Cut ([string]$a.DisplayName) ($S.TBW - 24)) + $ver + $R)
    }
    TL ''
    TL ($S.TPad + '  ' + $C.W + 'Tape le numéro à désinstaller' + $C.D + '   (Échap = retour)' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $idx = -1
    while ($idx -lt 0) {
        $k = [Console]::ReadKey($true)
        if ([string]$k.Key -eq 'Escape') { return }
        $n = 0; if ([int]::TryParse([string]$k.KeyChar, [ref]$n) -and $n -ge 1 -and $n -le $match.Count) { $idx = $n - 1 }
    }
    $app = $match[$idx]
    TL ''
    if (-not (Ask-YN ('Désinstaller « ' + $app.DisplayName + ' » ?'))) { return }
    TL ''
    TL ($S.TPad + '  ' + $C.D + 'Lancement du désinstalleur... (suis ses éventuelles fenêtres)' + $R)
    $us = $app.QuietUninstallString; if (-not $us) { $us = $app.UninstallString }
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER  -  désinstallation' } catch {}
    try { Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c ' + $us) -Wait } catch {}
    try { $Host.UI.RawUI.WindowTitle = 'SK OPTIMIZER' } catch {}
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Désinstallation terminée.' + $R)
    TL ''
    # chasse aux dossiers restants (prudent, et vers la corbeille)
    $leftovers = New-Object System.Collections.Generic.List[string]
    if ($app.InstallLocation -and (Test-Path -LiteralPath $app.InstallLocation)) { $leftovers.Add(([string]$app.InstallLocation).TrimEnd('\')) }
    $core = (([string]$app.DisplayName) -replace '[^A-Za-z0-9 ]', ' ' -replace '\s+', ' ').Trim()
    $words = @(); if ($core.Length -ge 4) { $words += $core }
    $first = ($core -split ' ')[0]
    if ($first.Length -ge 5 -and $first -notmatch '^(Microsoft|Windows|Common|Program|Google|Intel|Nvidia|Realtek)$') { $words += $first }
    $skip = @('Common Files', 'WindowsApps', 'Microsoft', 'Windows', 'Windows Defender', 'WindowsPowerShell', 'Microsoft Office', 'Internet Explorer', 'Microsoft.NET', 'dotnet')
    if ($words.Count -gt 0) {
        $bases = @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:LOCALAPPDATA, $env:APPDATA, $env:ProgramData)
        foreach ($b in $bases) {
            if (-not $b) { continue }
            foreach ($d in @(Get-ChildItem -LiteralPath $b -Directory -ErrorAction SilentlyContinue)) {
                if ($skip -contains $d.Name) { continue }
                foreach ($w in $words) { if ($d.Name -like ('*' + $w + '*')) { if ($leftovers -notcontains $d.FullName) { $leftovers.Add($d.FullName) }; break } }
            }
        }
    }
    $leftovers = @($leftovers | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -Unique | Select-Object -First 8)
    if ($leftovers.Count -eq 0) { TL ($S.TPad + '  ' + $C.D + 'Aucun dossier résiduel trouvé.' + $R); TL ''; Wait-Return; return }
    TL ($S.TPad + '  ' + $C.Wa + $C.Bold + 'Dossiers laissés derrière :' + $R)
    foreach ($l in $leftovers) { TL ($S.TPad + '  ' + $C.D + '•  ' + $C.W + (Cut-Mid ([string]$l) ($S.TBW - 8)) + $R) }
    TL ''
    if (Ask-YN 'Les envoyer à la corbeille ? (récupérables en cas d''erreur)') {
        $n = 0; foreach ($l in $leftovers) { if (To-Recycle $l) { $n++ } }
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ ' + $n + ' dossier(s) nettoyé(s).' + $R)
    }
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  4. Nettoyage automatique planifie
# ------------------------------------------------------------------
function Tool-AutoClean {
    $taskName = 'SK Optimizer - Nettoyage auto'
    Task-Header 'NETTOYAGE AUTOMATIQUE' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Programme un nettoyage régulier (temporaires, corbeille, cache DNS).' + $R)
    TL ($S.TPad + '  ' + $C.D + 'Comme le nettoyage auto des versions « Pro » payantes.' + $R)
    TL ''
    $existing = $null
    try { $existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue } catch {}
    if ($existing) {
        $freq = 'programmé'
        try { $t = @($existing.Triggers)[0]; if ($t.PSObject.Properties['DaysInterval']) { $freq = 'tous les jours' } elseif ($t.PSObject.Properties['DaysOfWeek'] -or $t.PSObject.Properties['WeeksInterval']) { $freq = 'toutes les semaines' } } catch {}
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '● Nettoyage auto ACTIVÉ' + $R + $C.D + ' (' + $freq + ', vers midi)' + $R)
    } else {
        TL ($S.TPad + '  ' + $C.D + '○ Nettoyage auto désactivé.' + $R)
    }
    TL ''
    $k1 = { param($k, $n) TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + $k + $R + $C.D + ']  ' + $C.W + $n + $R) }
    & $k1 '1' 'Activer : tous les jours'
    & $k1 '2' 'Activer : toutes les semaines'
    & $k1 '3' 'Désactiver (supprimer la tâche)'
    & $k1 '0' 'Retour'
    TL ''
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $ch = ''
    while ($ch -notin @('1', '2', '3', '0')) { $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar; if ([string]$k.Key -eq 'Escape') { $ch = '0' } }
    if ($ch -eq '0') { return }
    TL ''
    if ($ch -eq '3') {
        try { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction Stop; TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Nettoyage auto désactivé.' + $R) }
        catch { TL ($S.TPad + '  ' + $C.Er + '× Rien à supprimer (ou action refusée).' + $R) }
        TL ''; Wait-Return; return
    }
    $clean = @'
$ErrorActionPreference = 'SilentlyContinue'
Get-ChildItem -Path $env:TEMP, "$env:SystemRoot\Temp" -Force -Recurse | Remove-Item -Recurse -Force
Clear-RecycleBin -Force
ipconfig /flushdns | Out-Null
'@
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($clean))
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument ('-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -EncodedCommand ' + $enc)
    if ($ch -eq '1') { $trigger = New-ScheduledTaskTrigger -Daily -At '12:00' }
    else { $trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At '12:00' }
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    $ok = $false
    try {
        $principal = New-ScheduledTaskPrincipal -UserId ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Highest
        Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force -ErrorAction Stop | Out-Null
        $ok = $true
    } catch {}
    if ($ok) { TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Nettoyage auto activé !' + $R + $C.D + ' Il tournera tout seul vers midi.' + $R) }
    else { TL ($S.TPad + '  ' + $C.Er + '× Impossible de créer la tâche planifiée.' + $R) }
    TL ''
    Wait-Return
}

# ------------------------------------------------------------------
#  5. Doublons / gros fichiers / analyse disque
# ------------------------------------------------------------------
function Tool-BigFiles-List {
    Task-Header 'LES PLUS GROS FICHIERS' -NoBar
    $root = $env:USERPROFILE
    TL ($S.TPad + '  ' + $C.D + 'Dossier analysé : ' + $C.W + $root + $R)
    TL ''
    $files = @(Run-Spin 'Recherche des plus gros fichiers' {
        param($a)
        $ErrorActionPreference = 'SilentlyContinue'
        Get-ChildItem -LiteralPath $a -Recurse -File -Force | Sort-Object Length -Descending | Select-Object -First 15 | ForEach-Object { [pscustomobject]@{ P = $_.FullName; L = [double]$_.Length } }
    } $root)
    if ($files.Count -eq 0) { TL ($S.TPad + '  ' + $C.Wa + 'Rien trouvé.' + $R); TL ''; Wait-Return; return }
    for ($i = 0; $i -lt $files.Count; $i++) {
        $f = $files[$i]
        TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + ('{0,2}' -f ($i + 1)) + $R + $C.D + ']  ' + $C.W + $C.Bold + ('{0,9}' -f (Fmt ($f.L / 1MB))) + $R + $C.D + '  ' + (Cut-Mid ([string]$f.P) ($S.TBW - 22)) + $R)
    }
    TL ''
    $sel = Read-Line 'Numéro du fichier à gérer (Échap = retour)'
    if ($null -eq $sel) { return }
    $n = 0
    if (-not [int]::TryParse($sel.Trim(), [ref]$n) -or $n -lt 1 -or $n -gt $files.Count) { return }
    $f = $files[$n - 1]
    TL ''
    TL ($S.TPad + '  ' + $C.W + (Cut-Mid ([string]$f.P) ($S.TBW - 6)) + $R)
    TL ($S.TPad + '  ' + $C.D + 'Taille : ' + $C.W + $C.Bold + (Fmt ($f.L / 1MB)) + $R)
    TL ''
    TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + 'O' + $R + $C.D + '] ouvrir le dossier     [' + $C.Er + $C.Bold + 'C' + $R + $C.D + '] corbeille     [Échap] retour' + $R)
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    $k = [Console]::ReadKey($true); $c = ([string]$k.KeyChar).ToLower()
    if ($c -eq 'o') { try { Start-Process explorer.exe -ArgumentList ('/select,"' + $f.P + '"') } catch {} }
    elseif ($c -eq 'c') {
        TL ''
        if (Ask-YN 'Envoyer ce fichier à la corbeille ?') {
            if (To-Recycle $f.P) { TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Envoyé à la corbeille.' + $R) }
            else { TL ($S.TPad + '  ' + $C.Er + '× Échec (fichier verrouillé ?).' + $R) }
        }
    }
    TL ''
    Wait-Return
}
function Tool-Dupes {
    Task-Header 'FICHIERS EN DOUBLE' -NoBar
    $root = $env:USERPROFILE
    TL ($S.TPad + '  ' + $C.D + 'Dossier analysé : ' + $C.W + $root + $R)
    TL ($S.TPad + '  ' + $C.D + '(fichiers de plus de 1 Mo · ça peut prendre un moment)' + $R)
    TL ''
    $groups = @(Run-Spin 'Recherche des doublons' {
        param($a)
        $ErrorActionPreference = 'SilentlyContinue'
        $files = Get-ChildItem -LiteralPath $a -Recurse -File -Force | Where-Object { $_.Length -gt 1MB }
        $out = New-Object System.Collections.Generic.List[object]
        foreach ($sg in ($files | Group-Object Length | Where-Object { $_.Count -gt 1 })) {
            foreach ($hg in ($sg.Group | Group-Object { (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA1).Hash } | Where-Object { $_.Count -gt 1 })) {
                $g = @($hg.Group | Sort-Object FullName)
                $out.Add([pscustomobject]@{ Files = @($g | ForEach-Object { $_.FullName }); Size = [double]$g[0].Length; Count = $g.Count })
            }
        }
        $out | Sort-Object { - ($_.Size * ($_.Count - 1)) }
    } $root)
    if ($groups.Count -eq 0) { TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Aucun doublon trouvé.' + $R); TL ''; Wait-Return; return }
    $reclaim = 0.0
    foreach ($g in $groups) { $reclaim += $g.Size * ($g.Count - 1) }
    TL ($S.TPad + '  ' + $T.A1 + $C.Bold + $groups.Count + $R + $C.W + ' groupe(s) de doublons · récupérable : ' + $C.Bold + (Fmt ($reclaim / 1MB)) + $R)
    TL ''
    foreach ($g in ($groups | Select-Object -First 8)) {
        TL ($S.TPad + '  ' + $C.W + $C.Bold + ('x' + $g.Count) + $R + $C.D + '  ' + $C.W + (Fmt ($g.Size / 1MB)) + $R + $C.D + '  ' + (Cut-Mid ([string]$g.Files[0]) ($S.TBW - 24)) + $R)
    }
    if ($groups.Count -gt 8) { TL ($S.TPad + '  ' + $C.D + '... et ' + ($groups.Count - 8) + ' autres.' + $R) }
    TL ''
    if (Ask-YN 'Garder 1 exemplaire par groupe et envoyer les autres à la corbeille ?') {
        TL ''
        $row = $S.TL; $n = 0; $i = 0
        foreach ($g in $groups) {
            $i++
            Put-At $row ($S.TPad + '  ' + $T.Fg[($i * 4) % 64] + $Spin[$i % 4] + $R + '  ' + $C.D + 'Nettoyage... ' + $i + '/' + $groups.Count + $R)
            for ($j = 1; $j -lt $g.Files.Count; $j++) { if (To-Recycle $g.Files[$j]) { $n++ } }
        }
        Put-At $row $S.TPad
        TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ ' + $n + ' doublon(s) envoyé(s) à la corbeille.' + $R)
    }
    TL ''
    Wait-Return
}
function Tool-DiskMap {
    Task-Header 'ANALYSE DU DISQUE' -NoBar
    $drive = ($env:SystemDrive + '\')
    TL ($S.TPad + '  ' + $C.D + 'Disque analysé : ' + $C.W + $drive + $R)
    TL ($S.TPad + '  ' + $C.D + '(analyse de tout le disque · ça peut prendre une minute)' + $R)
    TL ''
    $dirs = @(Run-Spin 'Calcul de la taille des dossiers' {
        param($a)
        $ErrorActionPreference = 'SilentlyContinue'
        Get-ChildItem -LiteralPath $a -Directory -Force | ForEach-Object {
            $s = (Get-ChildItem -LiteralPath $_.FullName -Recurse -File -Force | Measure-Object -Property Length -Sum).Sum
            [pscustomobject]@{ Name = $_.Name; Size = [double]$s }
        }
    } $drive)
    $dirs = @($dirs | Where-Object { $_.Size -gt 0 } | Sort-Object Size -Descending | Select-Object -First 12)
    if ($dirs.Count -eq 0) { TL ($S.TPad + '  ' + $C.Wa + 'Rien à afficher.' + $R); TL ''; Wait-Return; return }
    $max = $dirs[0].Size
    $bl = [Math]::Max(10, [Math]::Min(30, $S.TBW - 40))
    foreach ($d in $dirs) {
        $pct = 0; if ($max -gt 0) { $pct = $d.Size / $max * 100 }
        TL ($S.TPad + '  ' + $C.W + (Cut ([string]$d.Name) 20).PadRight(21) + $R + (Bar $pct $bl) + '  ' + $C.W + $C.Bold + ('{0,9}' -f (Fmt ($d.Size / 1MB))) + $R)
    }
    TL ''
    try {
        $di = New-Object System.IO.DriveInfo ($env:SystemDrive)
        TL ($S.TPad + '  ' + $C.D + 'Disque ' + $env:SystemDrive + ' : ' + $C.W + ('{0:0.0} Go libres sur {1:0.0} Go' -f ($di.AvailableFreeSpace / 1GB), ($di.TotalSize / 1GB)) + $R)
    } catch {}
    TL ''
    Wait-Return
}
function Tool-BigFiles {
    while ($true) {
        Task-Header 'ESPACE DISQUE' -NoBar
        TL ($S.TPad + '  ' + $C.W + 'Trouve ce qui bouffe ta place (souvent payant chez les autres).' + $R)
        TL ''
        $k1 = { param($k, $n, $d) TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + $k + $R + $C.D + ']  ' + $C.W + $C.Bold + $n.PadRight(22) + $R + $C.D + $d + $R) }
        & $k1 '1' 'Gros fichiers' 'les plus gros fichiers de ton profil'
        & $k1 '2' 'Fichiers en double' 'les doublons qui prennent de la place'
        & $k1 '3' 'Analyse du disque' 'quel dossier prend le plus de place'
        & $k1 '0' 'Retour' ''
        TL ''
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        $ch = ''
        while ($ch -notin @('1', '2', '3', '0')) { $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar; if ([string]$k.Key -eq 'Escape') { $ch = '0' } }
        switch ($ch) {
            '1' { Tool-BigFiles-List }
            '2' { Tool-Dupes }
            '3' { Tool-DiskMap }
            '0' { return }
        }
    }
}

# ------------------------------------------------------------------
#  La 2e page de menu qui regroupe les 5 outils bonus
# ------------------------------------------------------------------
# ------------------------------------------------------------------
#  6. Optimisation carte graphique (NVIDIA / AMD)
#  detection auto + pack max perf par marque, tout reversible
# ------------------------------------------------------------------
function GTick([bool]$ok, [string]$txt) {
    if ($ok) { TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ ' + $R + $C.W + $txt + $R) }
    else { TL ($S.TPad + '  ' + $C.Wa + '· ' + $R + $C.D + $txt + ' (ignoré)' + $R) }
}
# reglages communs aux deux marques : HAGS, anti-crash, mode jeu, plan d'alim perfs max
function Apply-GpuShared {
    $gd = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
    try { Reg $gd 'HwSchMode' 2; Reg $gd 'TdrDelay' 10; GTick $true 'Planification GPU accélérée (HAGS) + anti-crash pilote' }
    catch { GTick $false 'HAGS + anti-crash pilote' }
    try { Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1; Reg 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1 } catch {}
    $pok = $false
    try {
        $ult = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
        powercfg -duplicatescheme $ult 2>$null | Out-Null
        powercfg -setactive $ult 2>$null
        if ($LASTEXITCODE -ne 0) { powercfg -setactive '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' 2>$null }
        $pok = $true
    } catch {}
    GTick $pok 'Plan d''alimentation « performances maximales »'
}
function Apply-GpuNvidia($info) {
    Task-Header 'ESPACE NVIDIA' -NoBar
    TL ($S.TPad + '  ' + (Grad 'N V I D I A' 0 3) + $C.W + $C.Bold + '   réglages max performances' + $R)
    TL ''
    TL ($S.TPad + '  ' + $C.D + 'Ce qui va être appliqué (réversible) :' + $R)
    $li = { param($t) TL ($S.TPad + '  ' + $T.A1 + '•  ' + $R + $C.W + $t + $R) }
    & $li 'Planification GPU accélérée (HAGS) + anti-crash pilote'
    & $li 'Plan d''alimentation « performances maximales »'
    & $li 'Performances GPU forcées au max (PowerMizer)'
    & $li 'Télémétrie NVIDIA coupée (tâches de fond + service)'
    & $li 'Cache de shaders nettoyé (se reconstruit tout seul)'
    TL ''
    if (-not (Ask-YN 'On applique le pack NVIDIA ?')) { return }
    TL ''
    Apply-GpuShared
    $ok = $false
    foreach ($k in @($info.NvKeys)) {
        try { Reg $k 'PowerMizerEnable' 1; Reg $k 'PowerMizerLevel' 1; Reg $k 'PowerMizerLevelAC' 1; Reg $k 'PerfLevelSrc' 8738; $ok = $true } catch {}
    }
    GTick $ok 'Performances GPU forcées au maximum'
    $t = 0
    try {
        foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match 'NvTm|NvDriverUpdateCheck|NvProfileUpdater' })) {
            try { Disable-ScheduledTask -TaskName $tk.TaskName -TaskPath $tk.TaskPath -ErrorAction Stop | Out-Null; $t++ } catch {}
        }
    } catch {}
    try { Stop-Service 'NvTelemetryContainer' -Force -ErrorAction SilentlyContinue; Set-Service 'NvTelemetryContainer' -StartupType Disabled -ErrorAction Stop; $t++ } catch {}
    GTick ($t -gt 0) 'Télémétrie NVIDIA coupée'
    Wipe "$env:LOCALAPPDATA\NVIDIA\DXCache"; Wipe "$env:LOCALAPPDATA\NVIDIA\GLCache"
    Wipe "$env:LOCALAPPDATA\D3DSCache"; Wipe "$env:ProgramData\NVIDIA Corporation\NV_Cache"
    GTick $true 'Cache de shaders nettoyé'
    TL ''
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Pack NVIDIA appliqué.' + $R + $C.D + '  Un redémarrage finalise tout.' + $R)
    TL ''
    Wait-Return -Reboot
}
function Apply-GpuAmd($info) {
    Task-Header 'ESPACE AMD' -NoBar
    TL ($S.TPad + '  ' + (Grad 'A M D' 0 3) + $C.W + $C.Bold + '   réglages max performances' + $R)
    TL ''
    TL ($S.TPad + '  ' + $C.D + 'Ce qui va être appliqué (réversible) :' + $R)
    $li = { param($t) TL ($S.TPad + '  ' + $T.A1 + '•  ' + $R + $C.W + $t + $R) }
    & $li 'Planification GPU accélérée (HAGS) + anti-crash pilote'
    & $li 'Plan d''alimentation « performances maximales »'
    & $li 'ULPS (Ultra Low Power State) coupé → moins de micro-saccades'
    & $li 'Cache de shaders nettoyé (se reconstruit tout seul)'
    TL ''
    if (-not (Ask-YN 'On applique le pack AMD ?')) { return }
    TL ''
    Apply-GpuShared
    $ok = $false
    foreach ($k in @($info.AmdKeys)) {
        try {
            Reg $k 'EnableUlps' 0
            if (Get-ItemProperty -LiteralPath $k -Name 'EnableUlps_NA' -ErrorAction SilentlyContinue) { Reg $k 'EnableUlps_NA' 0 }
            $ok = $true
        } catch {}
    }
    GTick $ok 'ULPS coupé (moins de micro-saccades)'
    Wipe "$env:LOCALAPPDATA\AMD\DxCache"; Wipe "$env:LOCALAPPDATA\AMD\GLCache"; Wipe "$env:LOCALAPPDATA\D3DSCache"
    GTick $true 'Cache de shaders nettoyé'
    TL ''
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Pack AMD appliqué.' + $R + $C.D + '  Un redémarrage finalise tout.' + $R)
    TL ''
    Wait-Return -Reboot
}
function Wrong-Gpu([string]$want, $info) {
    Task-Header ('ESPACE ' + $want) -NoBar
    TL ''
    TL ($S.TPad + '  ' + $C.Er + $C.Bold + '×  Tu es au mauvais endroit !' + $R)
    TL ''
    $other = ''
    if ($want -eq 'NVIDIA' -and $info.HasAmd) { $other = 'AMD' }
    if ($want -eq 'AMD' -and $info.HasNv) { $other = 'NVIDIA' }
    if ($other) {
        TL ($S.TPad + '  ' + $C.W + 'Tes composants sont chez ' + $C.Bold + $other + $R + $C.W + ', pas chez ' + $want + '.' + $R)
        TL ($S.TPad + '  ' + $C.D + 'Reviens au menu et choisis l''espace ' + $other + '.' + $R)
    } else {
        TL ($S.TPad + '  ' + $C.W + 'Je ne détecte pas de carte ' + $want + ' sur ce PC.' + $R)
        TL ($S.TPad + '  ' + $C.D + '(Tu as peut-être une carte Intel, non gérée ici.)' + $R)
    }
    TL ''
    Wait-Return
}
function Restore-Gpu($info) {
    Task-Header 'GPU — REMETTRE PAR DÉFAUT' -NoBar
    TL ($S.TPad + '  ' + $C.W + 'Annule les réglages GPU et remet Windows par défaut.' + $R)
    TL ''
    if (-not (Ask-YN 'On remet tout par défaut ?')) { return }
    TL ''
    $gd = 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
    try { Reg $gd 'HwSchMode' 1; UnReg $gd 'TdrDelay' } catch {}
    GTick $true 'HAGS / anti-crash remis par défaut'
    try { powercfg -setactive '381b4222-f694-41f0-9685-ff5bb260df2e' 2>$null } catch {}
    GTick $true 'Plan d''alimentation : Équilibré'
    foreach ($k in @($info.NvKeys)) { UnReg $k 'PowerMizerEnable'; UnReg $k 'PowerMizerLevel'; UnReg $k 'PowerMizerLevelAC'; UnReg $k 'PerfLevelSrc' }
    foreach ($k in @($info.AmdKeys)) { try { Reg $k 'EnableUlps' 1 } catch {} }
    GTick $true 'Réglages pilote GPU annulés'
    try {
        foreach ($tk in @(Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -match 'NvTm|NvDriverUpdateCheck|NvProfileUpdater' })) {
            try { Enable-ScheduledTask -TaskName $tk.TaskName -TaskPath $tk.TaskPath -ErrorAction Stop | Out-Null } catch {}
        }
    } catch {}
    try { Set-Service 'NvTelemetryContainer' -StartupType Automatic -ErrorAction SilentlyContinue } catch {}
    GTick $true 'Télémétrie NVIDIA réactivée'
    TL ''
    TL ($S.TPad + '  ' + $C.Ok + $C.Bold + '√ Réglages GPU remis par défaut.' + $R)
    TL ''
    Wait-Return -Reboot
}
function Tool-GPU {
    $det = {
        $base = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
        $nv = @(); $amd = @(); $names = @()
        foreach ($s in @(Get-ChildItem -LiteralPath $base -ErrorAction SilentlyContinue)) {
            if ($s.PSChildName -notmatch '^\d{4}$') { continue }
            $pr = Get-ItemProperty -LiteralPath $s.PSPath -ErrorAction SilentlyContinue
            $hay = [string]$pr.DriverDesc + ' ' + [string]$pr.ProviderName
            if ($hay -match 'NVIDIA') { $nv += $s.PSPath; if ($pr.DriverDesc) { $names += [string]$pr.DriverDesc } }
            elseif ($hay -match 'AMD|Radeon|Advanced Micro Devices|ATI') { $amd += $s.PSPath; if ($pr.DriverDesc) { $names += [string]$pr.DriverDesc } }
        }
        $ctrl = @(); try { $ctrl = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { [string]$_.Name }) } catch {}
        $all = ($ctrl -join ' ') + ' ' + ($names -join ' ')
        [pscustomobject]@{
            NvKeys  = $nv
            AmdKeys = $amd
            HasNv   = ($nv.Count -gt 0) -or ($all -match 'NVIDIA')
            HasAmd  = ($amd.Count -gt 0) -or ($all -match 'AMD|Radeon')
            Names   = @(($names + $ctrl) | Where-Object { $_ } | Select-Object -Unique)
        }
    }
    while ($true) {
        Task-Header 'OPTIMISATION CARTE GRAPHIQUE' -NoBar
        TL ($S.TPad + '  ' + $C.W + 'Réglages max perf pour ta carte — NVIDIA d''un côté, AMD de l''autre.' + $R)
        TL ($S.TPad + '  ' + $C.D + 'Tout est réversible, et la sécurité thermique n''est jamais touchée.' + $R)
        TL ''
        $info = @(Run-Spin 'Détection de la carte graphique...' $det)[0]
        if (-not $info) { $info = [pscustomobject]@{ NvKeys = @(); AmdKeys = @(); HasNv = $false; HasAmd = $false; Names = @() } }
        $dn = (@($info.Names) | Select-Object -First 2) -join ', '
        if (-not $dn) { $dn = 'carte inconnue' }
        TL ($S.TPad + '  ' + $C.D + 'Détecté : ' + $C.W + (Cut $dn ($S.TBW - 14)) + $R)
        TL ''
        $mk = { param($on) if ($on) { $C.Ok + $C.Bold + '●' + $R } else { $C.D + '○' + $R } }
        if ($info.HasNv) { $dNv = (& $mk $true) + $C.D + ' ta carte — optimiser' } else { $dNv = (& $mk $false) + $C.D + ' aucune carte NVIDIA' }
        if ($info.HasAmd) { $dAmd = (& $mk $true) + $C.D + ' ta carte — optimiser' } else { $dAmd = (& $mk $false) + $C.D + ' aucune carte AMD' }
        $k1 = { param($k, $n, $d) TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + $k + $R + $C.D + ']  ' + $C.W + $C.Bold + $n.PadRight(22) + $R + $d + $R) }
        & $k1 '1' 'Espace NVIDIA' $dNv
        & $k1 '2' 'Espace AMD' $dAmd
        & $k1 '3' 'Remettre par défaut' ($C.D + 'annule les réglages GPU')
        & $k1 '0' 'Retour' ''
        TL ''
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        $ch = ''
        while ($ch -notin @('1', '2', '3', '0')) { $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar; if ([string]$k.Key -eq 'Escape') { $ch = '0' } }
        switch ($ch) {
            '1' { if ($info.HasNv) { Apply-GpuNvidia $info } else { Wrong-Gpu 'NVIDIA' $info } }
            '2' { if ($info.HasAmd) { Apply-GpuAmd $info } else { Wrong-Gpu 'AMD' $info } }
            '3' { Restore-Gpu $info }
            '0' { return }
        }
    }
}

function Show-Tools {
    while ($true) {
        Task-Header 'PLUS D''OUTILS' -NoBar
        TL ($S.TPad + '  ' + $C.W + 'Des outils bonus — souvent payants ailleurs, gratuits ici.' + $R)
        TL ''
        $k1 = { param($k, $n, $d) TL ($S.TPad + '  ' + $C.D + '[' + $T.A1 + $C.Bold + $k + $R + $C.D + ']  ' + $C.W + $C.Bold + $n.PadRight(26) + $R + $C.D + $d + $R) }
        & $k1 '1' 'Tout mettre à jour' 'met à jour tous tes logiciels (winget)'
        & $k1 '2' 'Supprimer les bloatwares' 'vire les applis préinstallées inutiles'
        & $k1 '3' 'Désinstaller un programme' 'désinstalle + nettoie les restes'
        & $k1 '4' 'Nettoyage automatique' 'programme un nettoyage régulier'
        & $k1 '5' 'Doublons / gros fichiers' 'trouve ce qui prend de la place'
        & $k1 '6' 'Optimisation GPU' 'réglages max pour NVIDIA / AMD'
        & $k1 '0' 'Retour' ''
        TL ''
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        $ch = ''
        while ($ch -notin @('1', '2', '3', '4', '5', '6', '0')) { $k = [Console]::ReadKey($true); $ch = [string]$k.KeyChar; if ([string]$k.Key -eq 'Escape') { $ch = '0' } }
        switch ($ch) {
            '1' { Tool-Update-Apps }
            '2' { Tool-Debloat }
            '3' { Tool-Uninstall }
            '4' { Tool-AutoClean }
            '5' { Tool-BigFiles }
            '6' { Tool-GPU }
            '0' { return }
        }
    }
}

# ===== boucle principale =====
# le coeur du truc : on affiche le menu, on attend un choix, on lance
# le bon truc, et on recommence. voila cest tout en vrai lol
$Info = Show-Intro
# petit check discret des maj au lancement (echoue en silence si pas de net)
try { $lv = Get-LatestVersion; if ($lv -and (Is-Newer $lv $SKVersion)) { $SKUpdate = $lv } } catch {}
while ($true) {
    Draw-Main
    $act = Wait-Menu
    if ($act -eq '__redraw') { continue }
    switch ($act) {
        '1' { Do-Task 'OPTIMISATION COMPLÈTE' ($StRestore + $StClean + $StGaming + $StRam + $StNet) -Space -Ram -Reboot }
        '2' { Do-Task 'BOOST FPS / GAMING' ($StRestore + $StGaming) -Reboot }
        '3' { Do-Task 'LIBÉRER LA RAM' $StRam -Ram }
        '4' { Do-Task 'NETTOYAGE DES FICHIERS' $StClean -Space }
        '5' { Do-Task 'OPTIMISER LE RÉSEAU' $StNet -Reboot }
        '6' { Do-Task 'POINT DE RESTAURATION' $StRestore }
        'A' { Show-Scan }
        'H' { Show-Offline }
        '7' { Do-Task 'RÉPARER WINDOWS' $StRepair -Reboot -Extra @($C.D + 'Détails complets : C:\Windows\Logs\CBS\CBS.log' + $R) }
        '8' { Show-Startup }
        '9' { Do-Task 'CONFIDENTIALITÉ' $StPrivacy -Reboot }
        'D' { Show-Dns }
        'P' { Show-Ping }
        'B' { Do-Task 'DISQUE AVANCÉ' $StDisk -Space -Reboot }
        'J' { Show-Game }
        'T' { Show-Themes }
        'R' { Do-Task 'ANNULER LES OPTIMISATIONS' $StUndo -Reboot }
        'M' { Show-Update }
        '+' { Show-Tools }
        '0' { Quit }
    }
}

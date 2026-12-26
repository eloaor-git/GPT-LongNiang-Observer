# Run with Windows PowerShell 5.1 -NoProfile -STA. No installation required.
# Never start widget.ps1: even its -CheckOnly path inspects desktop windows.
$ErrorActionPreference = 'Stop'
if ([Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    throw 'Run this check in an STA PowerShell process.'
}
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$script:appDir = Split-Path $PSScriptRoot -Parent
$script:dataDir = Join-Path ([IO.Path]::GetTempPath()) ('longniang-check-' + [Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $script:dataDir -ErrorAction Stop

function Assert-VisibleSprite($Image, [string]$Label) {
    if ($Image -isnot [Windows.Media.Imaging.BitmapSource] -or !$Image.IsFrozen -or
        $Image.PixelWidth -lt 1 -or $Image.PixelHeight -lt 1) {
        throw "Invalid bitmap for $Label"
    }
    # Sample the alpha channel of the decoded crop, including standalone poses.
    $scale = [Windows.Media.ScaleTransform]::new(32.0 / $Image.PixelWidth, 32.0 / $Image.PixelHeight)
    $probe = [Windows.Media.Imaging.TransformedBitmap]::new($Image, $scale)
    $stride = $probe.PixelWidth * 4
    $pixels = [byte[]]::new($stride * $probe.PixelHeight)
    $probe.CopyPixels($pixels, $stride, 0)
    for ($i = 3; $i -lt $pixels.Length; $i += 4) {
        if ($pixels[$i] -gt 10) { return }
    }
    throw "Empty or fully transparent sprite for $Label"
}

function Test-LowQuotaRules {
    # Snapshot age is in milliseconds, reset timestamps in seconds.
    $now = 1000000L
    $row = @{ remaining = 10; resetsAt = 1001 }
    $sample = @{ ok = $true; queryOk = $true; observedAt = $now; windows = @($row) }
    foreach ($left in 10, 0, 10.01) {
        $row.remaining = $left
        if ((Test-ObserverLowQuota $sample $now) -ne ($left -le 10)) {
            throw "Wrong low-quota result for $left percent remaining."
        }
    }
    $second = @{ remaining = 0; resetsAt = 1000 }
    $sample.windows = @($row, $second)
    if (Test-ObserverLowQuota $sample $now) { throw 'A reset window must be ignored.' }
    $second.resetsAt = 1001
    if (!(Test-ObserverLowQuota $sample $now)) { throw 'A low second window must trigger the portrait.' }
    $sample.queryOk = $false
    if (Test-ObserverLowQuota $sample $now) { throw 'A failed refresh must not trigger the portrait.' }
    $sample.queryOk = $true
    $sample.observedAt = $now - 180001L
    if (Test-ObserverLowQuota $sample $now) { throw 'A stale snapshot must not trigger the portrait.' }
}

function Test-LowQuotaPortrait {
    $id = $script:characterId
    $original = $script:ui.Girl.Source
    $previous = $script:status
    $row = @{ remaining = 10 }
    try {
        $script:status = @{ ok = $true; queryOk = $true; windows = @($row)
                            observedAt = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
        Tick-ObserverFace
        $image = $script:ui.Girl.Source
        $box = $script:lowQuotaArt.$id.box
        if ($script:obsFrame -ne -10 -or $script:obsFace -ne 'dazed' -or
            $image -isnot [Windows.Media.Imaging.CroppedBitmap] -or
            $image.SourceRect -ne [Windows.Int32Rect]::new($box[0], $box[1], $box[2], $box[3])) {
            throw "Wrong low-quota portrait for $id"
        }
        Assert-VisibleSprite $image "$id low quota"
        Stop-SpriteBlend
        $row.remaining = 11
        Tick-ObserverFace
        if ($script:obsFrame -ne -1 -or $script:characterId -ne $id -or $script:ui.Girl.Source -ne $original) {
            throw "Quota recovery did not restore the original portrait for $id"
        }
    } finally {
        $script:status = $previous
        Stop-SpriteBlend
    }
}

function Assert-SpriteRegistration([string]$Id, [int]$Count) {
    $expected = @(-1, -5, -6, -7, -8, -9) + (0..($Count - 1))
    if ($Id -eq 'white-main') { $expected += @(-2, -3, -4) }
    $table = $script:registration.$Id
    if (!$table -or @($table.PSObject.Properties.Name).Count -ne $expected.Count) {
        throw "Unexpected number of sprite alignments for $Id"
    }
    foreach ($index in $expected) {
        $row = $table.([string]$index)
        if ($row.Count -ne 4 -or $row[0] -le 0 -or $row[1] -le 0) {
            throw "Missing or invalid alignment for $Id slot $index"
        }
        foreach ($value in $row) {
            if ($null -eq $value -or [double]::IsInfinity($value) -or [double]::IsNaN($value)) {
                throw "Non-finite alignment for $Id slot $index"
            }
        }
    }
    if (($table.'-8' -join ',') -ne ($table.'-9' -join ',')) {
        throw "Cover and peek must share the same registration for $Id"
    }
}

function Assert-DefenseFrame([string]$Pose, [int]$Slot, [int]$Left) {
    $id = $script:characterId
    $image = $script:ui.Girl.Source
    if ($script:def.Pose -ne $Pose -or $script:obsFrame -ne $Slot -or
        $image -isnot [Windows.Media.Imaging.CroppedBitmap] -or
        $image.SourceRect -ne [Windows.Int32Rect]::new($Left, 0, 400, 400) -or
        $script:motionKey -notlike "$Pose|$Pose|$Slot|$id|*") {
        throw "Wrong sheet crop or pose for $id $Pose"
    }
    Assert-VisibleSprite $image "$id $Pose"
    $reg = $script:registration.$id.([string]$Slot)
    $parts = $script:ui.Girl.RenderTransform.Children
    $unit = $script:ui.Girl.Width / 208.0
    if ($parts.Count -ne 3 -or $parts[0].ScaleX -ne $reg[0] -or $parts[0].ScaleY -ne $reg[1] -or
        $parts[1].X -ne ($reg[2] * $unit) -or $parts[1].Y -ne ($reg[3] * $unit) -or
        !$script:obsSquash.HasAnimatedProperties -or $script:def.Hit.RenderTransform.HasAnimatedProperties) {
        throw "Wrong alignment or moving hit target for $id $Pose"
    }
    # Advance past the discrete image handoff without pumping a live dispatcher.
    Stop-SpriteBlend
}

function Test-DefenseSequence {
    $id = $script:characterId
    $d = $script:def
    $script:collapsed = $true
    $script:obsFirstTap = $true
    $script:testNow = 100000L
    $script:spring.ReleasingUntil = 0L
    $pair = $script:dragonWords.$id.cover[0]
    if ($pair.Count -ne 2 -or !$pair[0] -or !$pair[1]) { throw "Missing defense dialogue for $id" }
    Invoke-DragonClick
    $script:testNow += 830L
    Invoke-DragonClick
    if ($d.Hits -ne 1) { throw 'An 830 ms gap must reset the chain.' }
    Touch-Dragon $script:testNow -BreakChain
    if ($d.Hits) { throw 'A non-character interaction must break the chain.' }
    for ($n = 1; $n -le 9; $n++) {
        $script:testNow += 829L
        Invoke-DragonClick
    }
    if ($d.Hits -ne 9 -or $d.Until -or $d.Meter.Visibility -ne 'Visible') {
        throw "Defense started before the tenth tap for $id"
    }
    $script:testNow += 100L
    Invoke-DragonClick
    $started = $script:testNow
    if ($d.Until -ne ($started + 60000L) -or $d.Hits -or $d.Meter.Visibility -ne 'Collapsed' -or
        $script:testCaption -ne $pair[0] -or $d.Peek -ne ($d.Dots + 410L)) {
        throw "Incorrect defense entry or first line for $id"
    }
    Assert-DefenseFrame 'cover' -8 400
    $script:testNow = $d.Dots
    Sync-DragonTime $script:testNow
    if ($d.Pose -ne 'cover' -or $d.Dots) { throw 'The pause must preserve cover.' }
    $script:testNow = $d.Peek
    Sync-DragonTime $script:testNow
    Assert-DefenseFrame 'peek' -9 0
    if ($script:testCaption -ne $pair[1] -or $d.RetreatAt -ne ($script:sceneStartedAt + 3800L)) {
        throw "Wrong retort or duration for $id"
    }
    Sync-DragonTime ($d.RetreatAt - 1L)
    if ($d.Pose -ne 'peek') { throw 'Retreated too early.' }
    $script:testNow = $d.RetreatAt
    Sync-DragonTime $script:testNow
    if (!$script:collapsed -or !$d.Until -or $d.RetreatAt) { throw 'Retreat must keep defense active.' }
    Assert-DefenseFrame 'cover' -8 400
    $script:testNow = $started + 50000L
    Invoke-DragonClick
    if ($script:bubbleMode -ne 'quota' -or $d.Until -ne ($started + 110000L)) {
        throw 'A fresh interaction must show quota and extend defense.'
    }
    Sync-DragonTime ($started + 60000L)
    Sync-DragonTime ($started + 109999L)
    if ($d.Until -ne ($started + 110000L)) { throw 'Timer checks changed the idle deadline.' }
    $script:testNow = $started + 110000L
    Sync-DragonTime $script:testNow
    $mix = $script:spring
    if ($d.Until -or $d.Pose -or $script:obsFrame -ne -1 -or $mix.ReleasingUntil -ne ($script:testNow + 920L) -or
        $mix.Old.Tag.Slot -ne -8 -or $mix.Bridge.Tag.Slot -ne -9 -or
        $mix.Bridge.Source -ne $script:obsFaces['-9'].image -or $mix.Bridge.IsHitTestVisible -or
        !$script:obsDrift.HasAnimatedProperties) {
        throw "Expected a non-blocking cover-to-peek-to-idle rebound for $id"
    }
    Stop-SpriteBlend
    if ($mix.Old.Source -or $mix.Bridge.Source -or $script:ui.Girl.Opacity -ne 1) {
        throw 'Completed transitions must release old images.'
    }
}

try {
    $script:quoteLayoutHints = @{}
    $script:quoteLayoutMap = @{}
    foreach ($name in 'characters', 'observer', 'observer-face', 'observer-motion', 'observer-dialogue') {
        $file = Join-Path $script:appDir "runtime\$name.ps1"
        . ([scriptblock]::Create([IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)))
    }
    . (Join-Path $script:appDir 'runtime\observer-defense.ps1')
    # Load only the actual scene deadline calculation, never the app entry point.
    $tokens = $errors = $null
    $tree = [Management.Automation.Language.Parser]::ParseInput(
        [IO.File]::ReadAllText((Join-Path $script:appDir 'widget.ps1')), [ref]$tokens, [ref]$errors)
    $ttl = $tree.Find({ param($node)
        $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Restart-SceneTtl'
    }, $false)
    if ($errors.Count -or !$ttl) { throw 'Cannot load the scene clock.' }
    . ([scriptblock]::Create($ttl.Extent.Text))
    # Simulate only the bubble boundary. No system events, account or worker.
    function Get-DragonNow { return $script:testNow }
    function Set-ResetTimeMode {}
    function Show-Quota { $script:collapsed = $false; $script:bubbleMode = 'quota' }
    function Click-Character { Show-Quota }
    function Show-Quote {
        $script:collapsed = $false
        $script:bubbleMode = 'quote'
        $script:testCaption = Get-ObserverQuote
        Restart-SceneTtl 120 $script:testNow
    }
    function Hide-Quota { Cancel-DragonSpeech; $script:collapsed = $true }
    # Build real controls and event bindings without starting the session reader.
    function Sync-Observer {}
    function Write-ObserverError($Record) { throw $Record }
    $xaml = [IO.File]::ReadAllText((Join-Path $script:appDir 'widget.xaml'), [Text.Encoding]::UTF8)
    $mainWindow = [Windows.Markup.XamlReader]::Parse($xaml)
    $script:window = $mainWindow
    $script:ui = @{}
    foreach ($control in 'Girl', 'Root', 'MenuButton', 'Bubble') {
        $script:ui[$control] = $mainWindow.FindName($control)
    }
    Initialize-Dragon
    $script:def.Timer.Stop()
    $script:def.Timer = $null
    Initialize-Observer
    New-ObserverWindow
    $detailsWindow = $script:obsWin
    if (!$script:ui.Girl -or !$detailsWindow -or $mainWindow.IsVisible -or $detailsWindow.IsVisible) {
        throw 'Expected two hidden WPF windows and the character control.'
    }
    $null = [Windows.Markup.XamlReader]::Parse($script:limitXaml)
    Test-LowQuotaRules
    $builtins = @(Get-WidgetCharacters $script:appDir $script:dataDir | Where-Object { $_.kind -eq 'built-in' })
    $outfits = @($builtins | Where-Object { $_.id -like 'white-*' })
    if ($builtins.Count -ne 13 -or $builtins.id -notcontains 'gpt-dragon' -or
        (Compare-Object $builtins.id @($script:lowQuotaArt.PSObject.Properties.Name))) {
        throw 'Expected a low-quota portrait for each of the 13 built-in characters.'
    }
    $layoutIds = @($script:obsLayouts.PSObject.Properties.Name)
    if ($outfits.Count -ne 12 -or $layoutIds.Count -ne 12 -or
        $outfits.id -notcontains 'white-main' -or $outfits.id -notcontains 'white-tassel' -or
        (Compare-Object $layoutIds $outfits.id)) {
        throw 'The built-in wardrobe and atlas layout IDs must contain the same 12 outfits.'
    }
    # Only the animation visibility gate is synthetic. All transforms target the
    # real Image element, which remains detached from the desktop.
    $script:window = @{ IsVisible = $true }
    $script:obsMotion = $true
    $script:widgetMusic = @{ Enabled = $false }
    $atlasFrames = $actions = $bonus = $defenseFrames = 0
    foreach ($outfit in $builtins) {
        Reset-ObserverFace
        $id = $script:characterId = $outfit.id
        $script:bitmap = Read-WidgetCharacterImage $outfit.path
        $script:ui.Girl.Source = $script:bitmap
        Set-DragonBase
        Assert-VisibleSprite $script:bitmap "$id idle"
        Set-ObserverFace 'idle'
        if ($script:obsSkin -ne $id -or $script:ui.Girl.Source -ne $script:bitmap) {
            throw "Wrong idle image for $id"
        }
        Test-LowQuotaPortrait
        if ($id -eq 'gpt-dragon') { continue }
        $boxes = $script:obsLayouts.$id
        if ($boxes.Count -notin 4, 6) { throw "Unexpected atlas layout for $id" }
        Assert-SpriteRegistration $id $boxes.Count
        for ($slot = 0; $slot -lt $boxes.Count; $slot++) {
            $image = Get-ObserverSprite $slot
            $x, $y, $width, $height = $boxes[$slot]
            if ($x -lt 0 -or $y -lt 0 -or $width -lt 1 -or $height -lt 1 -or
                $x + $width -gt $script:obsAtlas.PixelWidth -or $y + $height -gt $script:obsAtlas.PixelHeight -or
                $image.PixelWidth -ne $width -or $image.PixelHeight -ne $height) {
                throw "Out-of-bounds or mismatched crop for $id, slot $slot"
            }
            Assert-VisibleSprite $image "$id atlas $slot"
            $atlasFrames++
        }
        if ($id -eq 'white-main') {
            foreach ($slot in -2, -3, -4) {
                Assert-VisibleSprite (Get-ObserverSprite $slot) "$id bonus $slot"
                $bonus++
            }
        }
        if ($id -eq 'white-tassel') {
            Set-ObserverMotion 'idle'
            if (!$script:spring.LoopTilt.HasAnimatedProperties) { throw 'Missing tassel idle head tilt.' }
            $bag = [Collections.ArrayList]::new()
            $null = $bag.Add(1)
            $script:obsPools["$id.think"] = $bag
            $before = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            Set-ObserverFace 'eat'
            $after = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
            Set-ObserverMotion 'eat'
            if ($script:obsFrame -ne 1 -or !$script:spring.LoopTilt.HasAnimatedProperties -or
                !$script:spring.LoopScale.HasAnimatedProperties -or $script:spring.LoopDrift.HasAnimatedProperties -or
                $script:obsThinkUntil -lt ($before + 1850L) -or $script:obsThinkUntil -gt ($after + 1850L)) {
                throw 'Expected a short tassel yawn in slot 1 with an 1850 ms deadline.'
            }
            Stop-SpriteBlend
            # Expire the yawn without sleeping so the next draw can select tea.
            $script:obsThinkUntil = 0L
        }
        # Force the tea draw, then simulate the second and third clicks.
        $bag = [Collections.ArrayList]::new()
        $null = $bag.Add(-5)
        $script:obsPools["$id.think"] = $bag
        foreach ($pose in 'tea', 'guard', 'prize') {
            $state, $slot, $combo = switch ($pose) {
                'tea'   { 'eat',  -5, 0 }
                'guard' { 'poke', -6, 2 }
                'prize' { 'poke', -7, 3 }
            }
            $script:obsCombo = $combo
            $script:obsPokeSerial++
            Set-ObserverFace $state
            Set-ObserverMotion $state
            $animated = if ($pose -eq 'tea') {
                $script:spring.LoopDrift.HasAnimatedProperties -and $script:spring.LoopTilt.HasAnimatedProperties
            } else { $script:obsDrift.HasAnimatedProperties -and $script:obsSquash.HasAnimatedProperties }
            if ($script:obsFrame -ne $slot -or $script:motionKey -notlike "$state|$pose|*" -or !$animated) {
                throw "Wrong frame or animation for $id $pose"
            }
            Assert-VisibleSprite $script:ui.Girl.Source "$id $pose"
            Stop-SpriteBlend
            $actions++
        }
        Test-DefenseSequence
        $defenseFrames += 2
    }
    Set-ObserverMotion 'off'
    if ($atlasFrames -ne 62 -or $actions -ne 36 -or $bonus -ne 3 -or $defenseFrames -ne 24) {
        throw 'Incomplete sprite coverage.'
    }
    Write-Output "WPF OK: 2 hidden windows, 12 outfits, $atlasFrames atlas frames, $actions action poses, $bonus bonus frames, $defenseFrames defense frames, 13 low-quota portraits and recovery, tassel idle/yawn, tap/retort/retreat/release timing."
} finally {
    if ($script:obsPokeTimer) { $script:obsPokeTimer.Stop() }
    if ($script:spring.Cleanup) { $script:spring.Cleanup.Stop() }
    if ($detailsWindow) { $detailsWindow.Close() }
    if ($mainWindow) { $mainWindow.Close() }
    # The empty directory doubles as an assertion that no state was persisted.
    [IO.Directory]::Delete($script:dataDir, $false)
}

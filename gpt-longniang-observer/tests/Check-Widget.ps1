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

try {
    foreach ($name in 'characters', 'observer', 'observer-face', 'observer-motion') {
        $file = Join-Path $script:appDir "runtime\$name.ps1"
        . ([scriptblock]::Create([IO.File]::ReadAllText($file, [Text.Encoding]::UTF8)))
    }
    # Build real controls and event bindings without starting the session reader.
    function Sync-Observer {}
    function Write-ObserverError($Record) { throw $Record }
    $xaml = [IO.File]::ReadAllText((Join-Path $script:appDir 'widget.xaml'), [Text.Encoding]::UTF8)
    $mainWindow = [Windows.Markup.XamlReader]::Parse($xaml)
    $script:window = $mainWindow
    $script:ui = @{ Girl = $mainWindow.FindName('Girl') }
    Initialize-Observer
    New-ObserverWindow
    $detailsWindow = $script:obsWin
    if (!$script:ui.Girl -or !$detailsWindow -or $mainWindow.IsVisible -or $detailsWindow.IsVisible) {
        throw 'Expected two hidden WPF windows and the character control.'
    }
    $null = [Windows.Markup.XamlReader]::Parse($script:limitXaml)
    $outfits = @(Get-WidgetCharacters $script:appDir $script:dataDir | Where-Object { $_.id -like 'white-*' })
    $layoutIds = @($script:obsLayouts.PSObject.Properties.Name)
    if ($outfits.Count -ne 11 -or $layoutIds.Count -ne 11 -or $outfits.id -notcontains 'white-main' -or
        (Compare-Object $layoutIds $outfits.id)) {
        throw 'The built-in wardrobe and atlas layout IDs must contain the same 11 outfits.'
    }
    # Only the animation visibility gate is synthetic. All transforms target the
    # real Image element, which remains detached from the desktop.
    $script:window = @{ IsVisible = $true }
    $script:obsMotion = $true
    $script:widgetMusic = @{ Enabled = $false }
    $atlasFrames = $actions = $bonus = 0
    foreach ($outfit in $outfits) {
        Reset-ObserverFace
        $id = $script:characterId = $outfit.id
        $script:bitmap = Read-WidgetCharacterImage $outfit.path
        Assert-VisibleSprite $script:bitmap "$id idle"
        Set-ObserverFace 'idle'
        if ($script:obsSkin -ne $id -or $script:ui.Girl.Source -ne $script:bitmap) {
            throw "Wrong idle image for $id"
        }
        $boxes = $script:obsLayouts.$id
        if ($boxes.Count -notin 4, 6) { throw "Unexpected atlas layout for $id" }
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
            if ($script:obsFrame -ne $slot -or $script:motionKey -notlike "$state|$pose|*" -or
                !$script:obsDrift.HasAnimatedProperties) {
                throw "Wrong frame or animation for $id $pose"
            }
            Assert-VisibleSprite $script:ui.Girl.Source "$id $pose"
            $actions++
        }
    }
    Set-ObserverMotion 'off'
    if ($atlasFrames -ne 56 -or $actions -ne 33 -or $bonus -ne 3) { throw 'Incomplete sprite coverage.' }
    Write-Output "WPF OK: 2 hidden windows, 11 outfits, $atlasFrames atlas frames, $actions action poses, $bonus bonus frames."
} finally {
    if ($detailsWindow) { $detailsWindow.Close() }
    if ($mainWindow) { $mainWindow.Close() }
    # The empty directory doubles as an assertion that no state was persisted.
    [IO.Directory]::Delete($script:dataDir, $false)
}

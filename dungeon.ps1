# dungeon game

$MapW = 60
$MapH = 19
$MaxLevel = 3
$ScoreFile = Join-Path $PSScriptRoot 'highscores.csv'

function Get-Cell($x,$y) { $script:Map[$x, $y] }
function Set-Cell($x,$y, $c) { $script:Map[$x, $y] = [char]$c }

function Get-FreeCell($room) {
    for ($i = 0; $i -lt 200; $i++) {
        $x = Get-Random -Minimum $room.X -Maximum ($room.X + $room.W)
        $y = Get-Random -Minimum $room.Y -Maximum ($room.Y + $room.H)
        $taken = ($x -eq $script:PX -and $y -eq $script:PY) -or (Get-Enemy $x $y)
        if(-not $taken -and (Get-Cell $x $y) -eq [char]'.') { return @{ X = $x; Y = $y } }
    }
    return $null
}

function Get-Enemy($x, $y) {
    foreach ($e in $script:Enemies) {if ($e.X -eq $x -and $e.Y -eq $y) { return $e } }
    return $null
}

function New-Level {
    $script:Map = New-Object 'char[,]' $MapW, $MapH
    for ($x = 0; $x -lt $MapW; $x++) {
        for ($y = 0; $y -lt $MapH; $y++) { Set-Cell $x $y '#' }
    }
    $rooms = @()
    for ($try = 0; $try -lt 300 -and $rooms.Count -lt 8; $try++) {
        $w = Get-Random -Minimum 5 -Maximum 11
        $h = Get-Random -Minimum 3 -Maximum 6
        $r = @{ X = (Get-Random -Minimum 1 -Maximum ($MapW - $w - 1))
                Y = (Get-Random -Minimum 1 -Maximum ($MapH - $h - 1))
                W = $w; H = $h 
        }

        $overlap = $false
        foreach ($o in $rooms) {
            if ($r.X -le $o.X + $o.W -and $o.X -le $r.X + $r.W -and 
                $r.Y -le $o.Y + $o.H -and $o.Y -le $r.Y + $r.H) { $overlap = $true; break }
        }
        if (-not $overlap) { $rooms += $r }
    }
    if ($rooms.Count -lt 4) { New-Level; return }

    foreach ($r in $rooms) {
        for ($x = $r.X; $x -lt $r.X + $r.W; $x++){
            for ($y = $r.Y; $y -lt $r.Y + $r.H; $y++) { Set-Cell $x $y '.' }
        }
    }

    #Now we connect the room to prev one 
    for ($i = 1; $i -lt $rooms.Count; $i++) {
        $x = $rooms[$i - 1].X + [math]::Floor($rooms[$i - 1].W / 2)
        $y = $rooms[$i - 1].Y + [math]::Floor($rooms[$i - 1].H / 2)
        $tx = $rooms[$i].X + [math]::Floor($rooms[$i].W / 2)
        $ty = $rooms[$i].Y + [math]::Floor($rooms[$i].H / 2)
        while ($x -ne $tx) { Set-Cell $x $y '.'; $x += [math]::Sign($tx - $x) }
        while ($y -ne $ty) { Set-Cell $x $y '.'; $y += [math]::Sign($ty - $y) }
    }

    $script:Enemies = @()
    $script:HasKey = $false
    $script:PX = [int]($rooms[0].X + [math]::Floor($rooms[0].W /2)) 
    $script:PY = [int]($rooms[0].Y + [math]::Floor($rooms[0].H /2)) 

    $others = $rooms[1..($rooms.Count - 1)]
    $p = Get-FreeCell $rooms[-1];           Set-Cell $p.X $p.Y 'E'
    $p = Get-FreeCell ($others | Get-Random);         Set-Cell $p.X $p.Y 'K'

    for ($i = 0; $i -lt 6; $i++) {
        $p = Get-FreeCell ($rooms | Get-Random)
        if ($p) { Set-Cell $p.X $p.Y '$' }
    }
    for ($i = 0; $i -lt 2; $i++) {
        $p = Get-FreeCell ($others | Get-Random)
        if ($p) { Set-Cell $p.X $p.Y '+' }
    }
    #enemy never starts in players room
    for ($i =0; $i -lt 2 + $script:Level * 2; $i++) {
        $p = Get-FreeCell ($others | Get-Random)
        if ($p) { $script:Enemies += @{ X = $p.X; Y = $p.Y; HP = 2 + $script:Level } }
    }
  }

# ------- Game Logic ------

function Move-Player($dx, $dy) {
    $nx = $Script:PX + $dx
    $ny = $Script:PY + $dy
    if ((Get-Cell $nx $ny) -eq [char]'#') { $script:Message = 'You bump into a wall.'; return $false }

    $enemy = Get-Enemy $nx $ny

    if ($enemy) {
        $dmg = Get-Random -Minimum 2 -Maximum 5
        $enemy.HP -= $dmg
        if($enemy.HP -le 0) {
            $script:Enemies = @($script:Enemies | Where-Object { $_.HP -gt 0 })
            $script:Score += 50
            $script:Message = 'You defeated a monster! +50'
        } else {
            $script:Message = "You hit the monster for $dmg."
        }
        return $true
    }

    $script:PX = $nx
    $script:PY = $ny
    switch ([string](Get-Cell $nx $ny)) {
        '$' { $script:Gold++; $script:Score += 100; Set-Cell $nx $ny '.'; $script:Message = 'Treasure! +100' }
        'K' { $script:HasKey = $true; Set-Cell $nx $ny '.'; $script:Message = 'You find a key.' }
        '+' { $script:Potions++; Set-Cell $nx $ny '.'; $script:Message = 'Picked up a health potion (press H to drink).' }
        'E' {
            if (-not $script:HasKey) { $script:Message = 'The exit is locked. Find the key (K).' }
            else {
                $script:Score += 500 * $script:Level
                if ($script:Level -ge $MaxLevel) { $script:Won = $true }
                else {
                    $script:Level++
                    New-Level
                    $script:Message = "You descend to level $($script:Level)."
                    return $false #enemies get no free turn on a new level
                }
            }
        }
        default { $script:Message = '' }
    }
    return $true
}

function Use-Potion {
    if ($script:Potions -le 0) { $script:Message = 'You have no potions.'; return $false }
    if ($script:HP -ge $script:MaxHP) { $script:Message = 'Your health is already full.'; return $false }
    $script:Potions--
    $script:HP = [math]::Min($script:MaxHP, $script:HP + 8)
    $script:Message = 'You drink a potion and feel better.'
    return $true
}

function Get-Distances {
    #bfs 
    $dist = New-Object 'int[,]' $MapW, $MapH
    $queue = New-Object System.Collections.Queue
    $dist[$script:PX, $script:PY] = 1
    $queue.Enqueue(@($script:PX, $script:PY))
    while ($queue.Count -gt 0) {
        $x, $y = $queue.Dequeue()
        $d = $dist[$x, $y]
        if ($d -gt 12) { continue } #enemies sense me
        foreach ($s in @(@(1,0), @(-1,0), @(0,1), @(0,-1))) {
            $nx = $x + $s[0]
            $ny = $y + $s[1]
            if ($dist[$nx, $ny] -eq 0 -and $script:Map[$nx, $ny] -ne [char]'#') {
                $dist[$nx, $ny] = $d + 1
                $queue.Enqueue(@($nx, $ny))
            }
        }
    }
    return , $dist
}

function Move-Enemies {
    $dist = Get-Distances
    foreach ($e in $script:Enemies) {
        if(([math]::Abs($e.X - $script:PX) + [math]::Abs($e.Y - $script:PY)) -eq 1) {
            $dmg = Get-Random -Minimum 1 -Maximum (2 + $script:Level)
            $script:HP -= $dmg
            $script:Message = "$($script:Message) A monster hits you for $dmg!".Trim()
            continue
        }
        #sometimes hesitate 
        if((Get-Random -Maximum 100) -lt 30) { continue }

        $here = $dist[$e.X, $e.Y]
        $steps = @(@(1,0),@(-1,0),@(0,1),@(0,-1)) | Sort-Object { Get-Random }
        foreach ($s in $steps) {
            $nx = $e.X + $s[0]
            $ny = $e.Y + $s[1]

            if($script:Map[$nx,$ny] -ne [char]'.' -or (Get-Enemy $nx $ny)) { continue }
            if($nx -eq $script:PX -and $ny -eq $script:PY ) { continue }
            $there = $dist[$nx , $ny] 
            if ($here -gt 0 -and ($there -eq 0 -or $there -ge $here)) { continue} 
            $e.X = $nx
            $e.Y = $ny
            break
        }
    }
}

$Colors = @{ '#' = 'DarkGray'; '.' = 'DarkGray'; '@' = 'Green'; 'M' = 'Red'
             '$' = 'Yellow'; 'K' = 'Cyan'; 'E' = 'Magenta'; '+' = 'Red' }

function Write-Line($row , $text , $color) {
    [console]::SetCursorPosition(0,$row)
    Write-Host $text.PadRight($MapW).Substring(0,$MapW) -ForegroundColor $color -NoNewline
}

function Get-Glyph($x, $y) {
    if ($x -eq $script:PX -and $y -eq $script:PY) { return '@' }
    if (Get-Enemy $x $y) { return 'M' }
    $c = [string]$script:Map[$x, $y]
    if ($c -ne '#') { return $c }
    # Only draw walls that touch a floor tile; leave solid rock blank
    for ($i = [math]::Max(0, $x - 1); $i -le [math]::Min($MapW - 1, $x + 1); $i++) {
        for ($j = [math]::Max(0, $y - 1); $j -le [math]::Min($MapH - 1, $y + 1); $j++) {
            if ($script:Map[$i, $j] -ne [char]'#') { return '#' }
        }
    }
    return ' '
}

function Write-Part($text, $color) { Write-Host $text -ForegroundColor $color -NoNewline }

function Show-Game {
    [Console]::SetCursorPosition(0, 0)
    $title = " DUNGEON ESCAPE".PadRight(34) + "Level $($script:Level)/$MaxLevel   Score $($script:Score)"
    Write-Host $title.PadRight($MapW) -ForegroundColor White -BackgroundColor DarkBlue -NoNewline

    for ($y = 0; $y -lt $MapH; $y++) {
        for ($x = 0; $x -lt $MapW; $x++) {
            $c = Get-Glyph $x $y
            # Redraw only cells that changed, which avoids flicker
            if ($script:Screen["$x,$y"] -ne $c) {
                [Console]::SetCursorPosition($x, $y + 1)
                switch ($c) {
                    '#'     { Write-Part ([string][char]0x2592) 'DarkCyan' }
                    '.'     { Write-Part ([string][char]0x00B7) 'DarkGray' }
                    ' '     { Write-Part ' ' 'Gray' }
                    default { Write-Part $c $Colors[$c] }
                }
                $script:Screen["$x,$y"] = $c
            }
        }
    }

    # Status bar with a coloured health meter
    $hp = [math]::Max(0, $script:HP)
    $filled = [int][math]::Ceiling($hp * 10 / $script:MaxHP)
    $hpColor = 'Green'
    if ($hp -le 10) { $hpColor = 'Yellow' }
    if ($hp -le 5) { $hpColor = 'Red' }
    $key = 'no'
    if ($script:HasKey) { $key = 'YES' }

    Write-Line ($MapH + 1) '' 'Gray'
    [Console]::SetCursorPosition(0, $MapH + 1)
    Write-Part ' HP ' 'White'
    Write-Part (([string][char]0x2588) * $filled) $hpColor
    Write-Part (([string][char]0x2591) * (10 - $filled)) 'DarkGray'
    Write-Part " $hp/$($script:MaxHP)" $hpColor
    Write-Part "   Gold $($script:Gold)" 'Yellow'
    Write-Part "   Potions $($script:Potions)" 'Red'
    Write-Part "   Key $key" 'Cyan'

    Write-Line ($MapH + 2) " > $($script:Message)" 'White'

    Write-Line ($MapH + 3) '' 'Gray'
    [Console]::SetCursorPosition(0, $MapH + 3)
    foreach ($item in @(@('@','You'), @('M','Monster'), @('$','Gold'), @('K','Key'), @('E','Exit'), @('+','Potion'))) {
        Write-Part " $($item[0])" $Colors[$item[0]]
        Write-Part " $($item[1]) " 'Gray'
    }
    Write-Line ($MapH + 4) ' WASD/arrows: move/attack  H: potion  Space: wait  Q: quit' 'DarkGray'
}

# ---------------High Score ---------------
function Get-HighScores {
    if ( Test-Path $ScoreFile) {
        Import-Csv $ScoreFile | Sort-Object { [int]$_.Score } -Descending | Select-Object -First 5
    }
}

function Save-HighScore($name, $score) {
    $all = @(Get-HighScores) + [PSCustomObject]@{
        Name = $name; Score = $score; Date = (Get-Date -Format 'yyyy-MM-dd')
    }
    $all | Sort-Object { [int]$_.Score } -Descending  | Select-Object -First 5 | Export-Csv $ScoreFile -NoTypeInformation
}

function Show-EndScreen {
    Clear-Host
    [Console]::CursorVisible = $true
    if ($script:Won) { Write-Host "`n *** VICTORY! You escaped the dungeon. ***`n" -ForegroundColor Green }
    elseif ($script:HP -le 0) { Write-Host "`n *** GAME OVER. The monsters got you. ***`n" -ForegroundColor Red }
    else { Write-Host "`n You left the dungeon early.`n" -ForegroundColor Yellow }

    Write-Host " Final score: $($script:Score)"
    if ($script:Score -gt 0) {
        $name = Read-Host ' Your name for the high score table'
        if(-not $name) { $name = 'Player' }
        Save-HighScore $name $script:Score
    }
    Write-Host "`n HIGH SCORES" -ForegroundColor Cyan
    foreach ($s in Get-HighScores) { Write-Host ('  {0,-15} {1,6}   {2}' -f $s.Name, $s.Score, $s.Date) }
}

#----------- Main Loop ----------

function Start-Game {
    $script:MaxHP = 20; $script:HP = 20
    $script:Level = 1; $script:Score = 0; $script:Gold = 0; $script:Potions = 1
    $script:Won = $false
    $script:Message = 'Find the key (K), then reach the exit (E).'
    New-Level
}


function Invoke-Main {
    if ([Console]::WindowWidth -lt $MapW -or [Console]::WindowHeight -lt ($MapH + 6)) {
        Write-Host "Please enlarge the terminal to at least $MapW x $($MapH + 6), then run again."
        return
    }
    Start-Game 
    try {
        [console]::CursorVisible = $false
        Clear-Host
        $Script:Screen = @{} 
        while ($script:HP -gt 0 -and -not $script:Won) {
            Show-Game
            $key = [Console]::ReadKey($true).Key.ToString()
            $acted = $false
            switch ($key) {
                { $_ -in 'W', 'UpArrow' } { $acted = Move-Player 0 -1 } 
                { $_ -in 'S', 'DownArrow' } { $acted = Move-Player 0 1 } 
                { $_ -in 'A', 'LeftArrow' } { $acted = Move-Player -1 0 } 
                { $_ -in 'D', 'RightArrow' } { $acted = Move-Player 1 0 } 
                'H'         { $acted = Use-Potion }
                'Spacebar'  { $acted = $true; $script:Message = 'You wait.' }
                'Q'         { Show-EndScreen; return }
            }
            if ($acted -and -not $script:Won) { Move-Enemies }
        }
        Show-Game
        Start-Sleep -Seconds 1
        Show-EndScreen
    }

    finally {
        [Console]::CursorVisible = $true
        [Console]::ResetColor()
    }
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-Main }
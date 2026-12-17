param(
    [Parameter(Mandatory=$true)][string]$Projet,
    [Parameter(Mandatory=$true)][string]$Rapport,
    [Parameter(Mandatory=$true)][string]$Profil
)
$ErrorActionPreference='Stop'
$env:BNW_MESURES=$Rapport
$env:APPDATA=$Profil
$env:LOCALAPPDATA=$Profil
$env:BNW_NODE=Join-Path $Projet 'moteur/node.exe'
$env:PLAYWRIGHT_BROWSERS_PATH=Join-Path $Projet 'moteur/chromium'
$env:BNW_MONDE=Join-Path $Projet 'moteur/monde'
$env:NODE_PATH=''
$env:NODE_OPTIONS=''
$env:BNW_COOP=''
$env:BNW_CONTROLE_40=''
$godot=Join-Path $Projet 'moteur/godot.exe'
New-Item -ItemType Directory -Path $Rapport,$Profil -Force | Out-Null
foreach ($n in 1,2,3) {
    $env:BNW_PASSAGE=[string]$n
    $ordre=@('godot','web')
    if ($n -eq 2) {$ordre=@('web','godot')}
    foreach ($moteur in $ordre) {
        $sortie=Join-Path $Rapport "$moteur-$n"
        if (Test-Path -LiteralPath "$Rapport/$moteur-temps-$n.json") { continue }
        if ($moteur -eq 'web') {
            $exe=$env:BNW_NODE
            $options=@('outils/reference.cjs')
        } else {
            $exe=$godot
            $options=@('--path','.', '--position','-30000,-30000','--resolution','1600x900',
                '--single-window','--audio-driver','Dummy','--disable-crash-handler',
                '--log-file',('"' + $sortie + '.log"'),'--','--cadences')
        }
        "$(Get-Date -Format o) $moteur $n" | Add-Content -Path "$Rapport/sequence.txt"
        $chrono=[System.Diagnostics.Stopwatch]::StartNew()
        $p=Start-Process -FilePath $exe -ArgumentList $options -WorkingDirectory $Projet -PassThru -WindowStyle Hidden -RedirectStandardOutput "$sortie.stdout" -RedirectStandardError "$sortie.stderr"
        $enfants=@($p.Id)
        $memoires=@()
        while (-not $p.WaitForExit(7000)) {
            if ($chrono.Elapsed.TotalSeconds -gt 410) {throw "Delai anormal $moteur-$n"}
            try {
                if ($memoires.Count -lt 4) {
                    $fideles=@($enfants)
                    foreach ($idCourant in $fideles) {
                        $enfants+=@(Get-CimInstance -ClassName Win32_Process -Filter "ParentProcessId=$idCourant" -Property ProcessId -OperationTimeoutSec 3 | Select-Object -ExpandProperty ProcessId)
                    }
                    $enfants=@($enfants | Sort-Object -Unique)
                }
                $proces=@(Get-Process -Id $enfants -ErrorAction SilentlyContinue)
                $memoire=($proces | Measure-Object -Property WorkingSet64 -Sum).Sum
                $memoires+=[PSCustomObject]@{s=[Math]::Round($chrono.Elapsed.TotalSeconds,2);processus=$proces.Count;mio=[Math]::Round($memoire/1MB,1)}
            } catch {
                "Mesure memoire indisponible" | Add-Content -Path "$Rapport/sequence.txt"
            }
        }
        $memoires | ConvertTo-Json -Compress | Set-Content -LiteralPath "$sortie-memoire.json" -Encoding ascii
        "Fin $moteur $n ($($p.ExitCode))" | Add-Content -Path "$Rapport/sequence.txt"
        Get-Content "$sortie.stdout" -Tail 6
        Get-Content "$sortie.stderr" -First 10
        if ($p.ExitCode -ne 0) {throw "Controle en echec $moteur-$n"}
    }
}

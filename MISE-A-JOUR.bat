<# :
@echo off
set "MCP_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ((Get-Content -LiteralPath $env:MCP_BAT) -join [Environment]::NewLine)"
echo.
pause
exit /b
#>
# Installe ou met a jour MineColonies+ dans le dossier "mods" qui contient deja MineColonies.
# Telecharge uniquement le mod depuis la derniere version publiee, et verifie son empreinte.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$depot = 'ohmyglobe666-pixel/minecolonies-plus-telechargement'

function Install-Mod {
    $racines = @(
        "$env:APPDATA\.minecraft\mods",
        "$env:APPDATA\.minecraft\versions\*\mods",
        "$env:APPDATA\.minecraft\home\*\mods",
        "$env:USERPROFILE\curseforge\minecraft\Instances\*\mods",
        "$env:APPDATA\PrismLauncher\instances\*\.minecraft\mods",
        "$env:APPDATA\PrismLauncher\instances\*\minecraft\mods",
        "$env:APPDATA\ModrinthApp\profiles\*\mods",
        "$env:USERPROFILE\.lunarclient\profiles\*\mods"
    )
    if ($env:MCP_RACINES) { $racines = $env:MCP_RACINES -split ';' }

    $dossiers = @(@(foreach ($r in $racines) {
        Get-Item -Path $r -ErrorAction SilentlyContinue |
            Where-Object { Get-ChildItem -LiteralPath $_.FullName -Filter 'minecolonies-*.jar' }
    }) | Sort-Object FullName -Unique)

    if ($dossiers.Count -eq 0) {
        Write-Host "Je n'ai pas trouve de dossier mods avec MineColonies."
        $chemin = "$(Read-Host 'Glisse ton dossier mods ici puis appuie sur Entree')".Trim('"', ' ')
        if (-not $chemin -or -not (Test-Path -LiteralPath $chemin -PathType Container)) { Write-Host "Ce n'est pas un dossier. Rien n'a ete change."; return }
        $choix = Get-Item -LiteralPath $chemin
    } elseif ($dossiers.Count -eq 1) {
        $choix = $dossiers[0]
    } else {
        Write-Host "Plusieurs installations trouvees :"
        for ($i = 0; $i -lt $dossiers.Count; $i++) { Write-Host "  $($i + 1). $($dossiers[$i].FullName)" }
        $n = 0
        if (-not [int]::TryParse((Read-Host "Tape le numero de celle pour le serveur"), [ref]$n) -or $n -lt 1 -or $n -gt $dossiers.Count) {
            Write-Host "Numero inconnu. Rien n'a ete change."; return
        }
        $choix = $dossiers[$n - 1]
    }

    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $version = Invoke-RestMethod -UseBasicParsing "https://api.github.com/repos/$depot/releases/latest"
    $fichier = @($version.assets | Where-Object name -like 'minecoloniesplus-*.jar')[0]
    if (-not $fichier) { Write-Host "Aucun mod dans la derniere version. Rien n'a ete change."; return }

    $temp = Join-Path $env:TEMP $fichier.name
    Invoke-WebRequest -UseBasicParsing $fichier.browser_download_url -OutFile $temp
    $empreinte = 'sha256:' + (Get-FileHash -Algorithm SHA256 -LiteralPath $temp).Hash.ToLower()
    if ($empreinte -ne $fichier.digest) { Remove-Item -LiteralPath $temp; Write-Host "Telechargement abime. Rien n'a ete change, relance."; return }

    $cible = Join-Path $choix.FullName $fichier.name
    $anciens = @(Get-ChildItem -LiteralPath $choix.FullName -Filter 'minecoloniesplus-*.jar' | Where-Object Name -ne $fichier.name)
    if ($anciens) {
        $garde = Join-Path $choix.Parent.FullName 'coloniesplus-anciens'
        New-Item -ItemType Directory -Force -Path $garde | Out-Null
        foreach ($a in $anciens) { Move-Item -LiteralPath $a.FullName -Destination (Join-Path $garde $a.Name) -Force }
    }
    if ((Test-Path -LiteralPath $cible) -and (Get-FileHash -LiteralPath $cible).Hash -eq (Get-FileHash -LiteralPath $temp).Hash) {
        Write-Host "Deja a jour : $($fichier.name)"
    } else {
        Copy-Item -LiteralPath $temp -Destination $cible -Force
        Write-Host "C'est installe : $($fichier.name)"
    }
    Remove-Item -LiteralPath $temp
    Write-Host "Dossier : $($choix.FullName)"
    Write-Host "Tu peux lancer Minecraft."
}

try { Install-Mod } catch { Write-Host "Echec. Ferme Minecraft, verifie ta connexion puis relance. Detail : $($_.Exception.Message)" }

param([string]$Source="Jiesheng-NAS.tex")
$ErrorActionPreference="Stop"
Push-Location $PSScriptRoot
try {
    $tex = Get-Command xelatex.exe -ErrorAction SilentlyContinue
    if (-not $tex) {
        $tex = Get-ChildItem "C:\texlive\*\bin\windows\xelatex.exe" -ErrorAction SilentlyContinue |
            Sort-Object -Property FullName -Descending | Select-Object -First 1
    }
    if (-not $tex) { throw "Install XeLaTeX or add it to PATH." }
    if ($tex -is [System.IO.FileInfo]) { $exe = $tex.FullName } else { $exe = $tex.Source }
    & $exe -no-shell-escape -halt-on-error -interaction=nonstopmode $Source
    if ($LASTEXITCODE -ne 0) { throw "XeLaTeX failed" }
    $svg = [System.IO.Path]::ChangeExtension($Source, ".svg")
    [xml]$doc = Get-Content -Raw -LiteralPath $svg -Encoding UTF8
    if ($doc.DocumentElement.LocalName -ne "svg") { throw "Bad SVG" }
    Write-Output "Ready: $svg"
} finally {
    Pop-Location
}

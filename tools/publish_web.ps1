# Builds the web version and puts it on the gh-pages branch, which GitHub Pages
# serves. Run it from anywhere:
#
#   powershell -ExecutionPolicy Bypass -File tools\publish_web.ps1            # build, commit, push
#   powershell -ExecutionPolicy Bypass -File tools\publish_web.ps1 -NoPush    # stop before the push
#
# It builds the files as they are on disk, committed or not. Your checked-out
# branch and staged changes are left alone: the commit is made through a
# temporary index, so gh-pages is never checked out.
param(
    [string]$Godot = 'C:\dev\eng\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe',
    [switch]$NoPush
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$web = Join-Path $repo 'build\web'
$branch = 'gh-pages'

function Invoke-Git {
    $out = & git -C $repo @args
    if ($LASTEXITCODE -ne 0) { throw "git $($args -join ' ') failed" }
    $out
}

# An old build must not be published as if it were new, so start empty.
if (Test-Path $web) { Remove-Item "$web\*" -Recurse -Force }
New-Item -ItemType Directory -Force $web | Out-Null
& $Godot --path $repo --headless --export-release Web build/web/index.html
if ($LASTEXITCODE -ne 0) { throw 'The Godot export failed.' }
foreach ($file in 'index.html', 'index.js', 'index.wasm', 'index.pck') {
    if (-not (Test-Path (Join-Path $web $file))) { throw "The export did not produce $file." }
}
# Tells GitHub to serve the files as they are.
New-Item -ItemType File -Force (Join-Path $web '.nojekyll') | Out-Null

# Build on what is already published, so the push never needs force.
$parent = $null
if (Invoke-Git ls-remote --heads origin $branch) {
    Invoke-Git fetch --quiet origin "refs/heads/${branch}:refs/remotes/origin/$branch"
    $parent = Invoke-Git rev-parse "refs/remotes/origin/$branch"
}

$env:GIT_INDEX_FILE = Join-Path $repo '.git\publish-web-index'
try {
    Invoke-Git read-tree --empty
    Invoke-Git -c core.autocrlf=false "--work-tree=$web" add --all
    $tree = Invoke-Git write-tree
} finally {
    Remove-Item $env:GIT_INDEX_FILE -ErrorAction SilentlyContinue
    Remove-Item Env:GIT_INDEX_FILE
}

if ($parent -and (Invoke-Git rev-parse "$parent^{tree}") -eq $tree) {
    Write-Host 'Nothing changed since the last publish.'
    exit 0
}
$message = "Web build of $(Invoke-Git rev-parse --short HEAD)"
if ($parent) { $commit = Invoke-Git commit-tree $tree -p $parent -m $message }
else { $commit = Invoke-Git commit-tree $tree -m $message }
Invoke-Git update-ref "refs/heads/$branch" $commit

if ($NoPush) {
    Write-Host "Committed to the local $branch branch. Not pushed."
} else {
    Invoke-Git push origin $branch
    Write-Host 'Pushed. GitHub usually needs a few minutes to update the page.'
}

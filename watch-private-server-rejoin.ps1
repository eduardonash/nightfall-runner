[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string] $Workspace,

    [ValidateRange(1, 480)]
    [int] $TimeoutMinutes = 60
)

$ErrorActionPreference = 'Stop'
$workspaceFolder = Get-Item -LiteralPath $Workspace
if (-not $workspaceFolder.PSIsContainer -or $workspaceFolder.PSProvider.Name -ne 'FileSystem') {
    throw 'Workspace must be the executor folder that stores Nightfall files.'
}

$requestPath = Join-Path $workspaceFolder.FullName 'nightfall-private-server-rejoin.txt'
$startedAt = [DateTime]::UtcNow
$deadline = $startedAt.AddMinutes($TimeoutMinutes)
Write-Host 'Waiting for a new Nightfall rejoin request. Start the one-raid test now.'

while ([DateTime]::UtcNow -lt $deadline) {
    $request = Get-Item -LiteralPath $requestPath -ErrorAction SilentlyContinue
    if ($request -and -not $request.PSIsContainer -and $request.LastWriteTimeUtc -ge $startedAt) {
        $accountId = [IO.File]::ReadAllText($request.FullName).Trim()
        if ($accountId -cmatch '\A[0-9]{1,20}\z') {
            $invitePath = Join-Path $workspaceFolder.FullName "nightfall-private-server-$accountId.txt"
            $invite = [IO.File]::ReadAllText($invitePath).Trim()
            if ($invite -cmatch '\Ahttps://www\.roblox\.com/games/([0-9]+)\?privateServerLinkCode=([A-Za-z0-9_-]+)\z') {
                $target = "roblox://placeId=$($Matches[1])&linkCode=$($Matches[2])"
            } elseif ($invite -cmatch '\Ahttps://www\.roblox\.com/share\?code=[A-Za-z0-9_-]+&type=Server\z') {
                $target = $invite
            } else {
                throw 'The saved invite is missing or invalid. Save a Roblox private server link in Nightfall and rerun the test.'
            }
            if ($PSCmdlet.ShouldProcess('the saved Roblox private server invite', 'Open')) {
                try {
                    Start-Process -FilePath $target
                } catch {
                    if ($target -eq $invite) { throw 'Windows could not open the saved Roblox invite.' }
                    Start-Process -FilePath $invite
                }
                Write-Host 'Rejoin launched. Roblox or your browser may ask you to continue.'
            }
            return
        }
    }
    Start-Sleep -Milliseconds 500
}

throw 'No rejoin request arrived. Check the workspace path and start the helper before the one-raid test.'

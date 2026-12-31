# Which users may connect to Racket's sockets and pipes. Makes a second user, so run it only on a machine of GitHub's.
param($racket)
$ErrorActionPreference = 'Continue'
$pub = 'C:\ls-pub'; New-Item -ItemType Directory -Force $pub | Out-Null
icacls $pub /grant 'Everyone:(OI)(CI)M' | Out-Null
@'
param($out)
function Attempt($name, $stream) {
  try {
    $c = & $stream; $b = [Text.Encoding]::ASCII.GetBytes("hi`n"); $c.Write($b, 0, $b.Length); $c.Flush()
    "$name " + [IO.StreamReader]::new($c).ReadLine()
  } catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; "$name refused: " + $e.GetType().Name }
}
function Pipe($n) { $c = [IO.Pipes.NamedPipeClientStream]::new('.', $n, 'InOut'); $c.Connect(3000); $c }
$r = @(
  Attempt 'socket' { $s = [Net.Sockets.Socket]::new('Unix', 'Stream', 'Unspecified'); $s.Connect([Net.Sockets.UnixDomainSocketEndPoint]::new('C:\ls-mine\s')); [Net.Sockets.NetworkStream]::new($s, $true) }
  Attempt 'rkt-mine' { Pipe 'rkt-mine' }
  Attempt 'rkt-all' { Pipe 'rkt-all' }
  # posing as the server
  try { [void][IO.Pipes.NamedPipeServerStream]::new('rkt-all', 'InOut', -1); 'instance made' } catch { 'instance refused' }
)
Set-Content $out $r
'@ | Set-Content "$pub\client.ps1"
$me = whoami
New-Item -ItemType Directory -Force 'C:\ls-mine' | Out-Null
icacls 'C:\ls-mine' /inheritance:r /grant:r "${me}:(OI)(CI)F" | Out-Null
$server = Start-Process $racket -ArgumentList "`"$PSScriptRoot\interop.rkt`"", 'serve' -PassThru -RedirectStandardOutput "$pub\server.txt" -RedirectStandardError "$pub\server-err.txt"
for ($i = 0; $i -lt 300 -and -not ((Get-Content "$pub\server.txt" -ErrorAction Ignore) -match 'ready'); $i++) { Start-Sleep -Milliseconds 200 }
Get-Content "$pub\server-err.txt"
$pass = 'Tr1-' + [guid]::NewGuid().ToString('N').Substring(0, 9)
net user lsother $pass /add | Out-Null
$cred = [pscredential]::new("$env:COMPUTERNAME\lsother", (ConvertTo-SecureString $pass -AsPlainText -Force))
$pwsh = (Get-Command pwsh).Source
& $pwsh -NoProfile -File "$pub\client.ps1" "$pub\same.txt"
$p = Start-Process $pwsh -Credential $cred -WorkingDirectory $pub -ArgumentList '-NoProfile', '-File', "$pub\client.ps1", "$pub\other.txt" -PassThru
[void]$p.WaitForExit(60000)
Stop-Process $server -Force
net user lsother /delete | Out-Null
$same = Get-Content "$pub\same.txt"; $other = Get-Content "$pub\other.txt" -ErrorAction Ignore
'same user:'; $same; 'other user:'; $other
$ok = ($same[0] -eq 'socket got hi') -and ($same[1] -eq 'rkt-mine got hi') -and ($same[2] -eq 'rkt-all got hi') -and
      ($other[0] -like 'socket refused*') -and ($other[1] -like 'rkt-mine refused*') -and ($other[2] -eq 'rkt-all got hi') -and ($other[3] -eq 'instance refused')
if ($ok) { 'ok'; exit 0 } else { 'FAIL'; exit 1 }

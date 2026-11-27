param(
    [string]$JmeterBin = "C:\apache-jmeter-5.6.3\bin\jmeter.bat",
    [string]$HostName = "localhost",
    [int]$Port = 8080,
    [string]$LoginPath = "/faveo/public/auth/login",
    [string]$TicketPath = "/faveo/public/create-ticket"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$plan = Join-Path $root "CP-010-plan.jmx"
$results = Join-Path $root "results"
New-Item -ItemType Directory -Force -Path $results | Out-Null

$scenarios = @(
    @{ Name = "01-25u";  Threads = 25;  Ramp = 5  },
    @{ Name = "02-50u";  Threads = 50;  Ramp = 10 },
    @{ Name = "03-100u"; Threads = 100; Ramp = 10 },
    @{ Name = "04-200u"; Threads = 200; Ramp = 15 }
)

foreach ($s in $scenarios) {
    $jtl = Join-Path $results "$($s.Name).jtl"
    $html = Join-Path $results "html-$($s.Name)"
    if (Test-Path $jtl) { Remove-Item $jtl -Force }
    if (Test-Path $html) { Remove-Item $html -Recurse -Force }

    Write-Host "== Escenario $($s.Name): $($s.Threads) usuarios / ramp-up $($s.Ramp) s / 2 iteraciones =="
    & $JmeterBin -n -t $plan -l $jtl -e -o $html `
        "-Jhost=$HostName" "-Jport=$Port" `
        "-JloginPath=$LoginPath" "-JticketPath=$TicketPath" `
        "-Jthreads=$($s.Threads)" "-Jramp=$($s.Ramp)" "-Jloops=2"
}

Write-Host "Listo. Resultados en $results"

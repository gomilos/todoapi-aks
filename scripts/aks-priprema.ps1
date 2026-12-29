<#
.SYNOPSIS
  Priprema za AKS vezbu: koraci 1-3 iz docs/AKS_vezba.md.

.DESCRIPTION
  1. Proverava da li je ime za ACR slobodno.
  2. Registruje provider-e koji nedostaju i ceka da budu Registered.
  3. Proverava vCPU kvotu u regionu.
  Ne pravi resurse i ne kosta nista. Jedina izmena na nalogu je registracija provider-a.
  Izlazni kod je 0 kad je sve spremno za korak 4, inace 1.

.EXAMPLE
  .\scripts\aks-priprema.ps1 -AcrName <ime-acr> -WhatIf
  Samo provere, bez registracije.

.EXAMPLE
  .\scripts\aks-priprema.ps1 -AcrName <ime-acr>
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    # Ime registry-ja: 5-50 znakova, samo mala slova i brojevi.
    [Parameter(Mandatory = $true)]
    [ValidateScript({ $_ -cmatch '^[a-z0-9]{5,50}$' })]
    [string]$AcrName,

    [string]$ResourceGroup = 'rg-aks-vezbe',
    [string]$ClusterName = 'aks-todoapi',
    [string]$Location = 'westeurope',

    # Porodica VM-ova (za Standard_D4als_v6) i potreban broj vCPU-a: 2 noda x 4.
    [string]$VmFamily = 'standardDalv6Family',
    [ValidateRange(1, 1000)]
    [int]$RequiredVCpu = 8,

    # Koliko najduze da ceka registraciju provider-a.
    [ValidateRange(1, 60)]
    [int]$TimeoutMinutes = 15
)

$ErrorActionPreference = 'Stop'

# Pokrece az i prekida skriptu ako komanda ne uspe.
# PowerShell sam ne prekida rad kad spoljni program vrati gresku.
function Invoke-Az {
    param([string[]]$Arguments)
    $output = & az @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "Komanda nije uspela: az $($Arguments -join ' ')"
    }
    return $output
}

# Jedan poziv za sve provider-e, jer je svako pokretanje az-a sporo.
function Get-ProviderStates {
    param([string[]]$Namespaces)
    $filter = ($Namespaces | ForEach-Object { "namespace=='$_'" }) -join ' || '
    $json = (Invoke-Az @('provider', 'list', '--query', "[?$filter].{ns:namespace, state:registrationState}", '-o', 'json')) -join "`n"
    $states = @{}
    foreach ($item in ($json | ConvertFrom-Json)) { $states[$item.ns] = $item.state }
    return $states
}

$problems = @()

$subscription = Invoke-Az @('account', 'show', '--query', 'name', '-o', 'tsv')
Write-Host "Pretplata: $subscription"

Write-Host "`n1. Ime za ACR"
$check = (Invoke-Az @('acr', 'check-name', '--name', $AcrName, '-o', 'json')) -join "`n" | ConvertFrom-Json
if ($check.nameAvailable) {
    Write-Host "   OK: '$AcrName' je slobodno."
} else {
    Write-Host "   NIJE SLOBODNO: $($check.message)"
    $problems += "Ime '$AcrName' nije slobodno (u redu je samo ako je to vec tvoj ACR)."
}

Write-Host "`n2. Provider-i"
$waiting = @()
$namespaces = 'Microsoft.ContainerRegistry', 'Microsoft.ContainerService', 'Microsoft.Compute', 'Microsoft.Network'
$states = Get-ProviderStates $namespaces
foreach ($ns in $namespaces) {
    $state = $states[$ns]
    Write-Host "   ${ns}: $state"
    if ($state -eq 'Registered') { continue }
    if ($PSCmdlet.ShouldProcess($ns, 'Registracija provider-a')) {
        Invoke-Az @('provider', 'register', '--namespace', $ns) | Out-Null
        $waiting += $ns
    } else {
        $problems += "$ns nije registrovan."
    }
}

$deadline = (Get-Date).AddMinutes($TimeoutMinutes)
while ($waiting.Count -gt 0 -and (Get-Date) -lt $deadline) {
    Write-Host "   Cekam: $($waiting -join ', ')"
    Start-Sleep -Seconds 15
    $states = Get-ProviderStates $waiting
    $waiting = @($waiting | Where-Object { $states[$_] -ne 'Registered' })
}
foreach ($ns in $waiting) {
    $problems += "$ns nije registrovan posle $TimeoutMinutes min. Pokreni skriptu ponovo."
}

Write-Host "`n3. Kvota u regionu $Location (potrebno $RequiredVCpu slobodnih vCPU-a)"
$query = "[?name.value=='cores' || name.value=='$VmFamily'].{key:name.value, used:currentValue, limit:limit}"
$json = (Invoke-Az @('vm', 'list-usage', '--location', $Location, '--query', $query, '-o', 'json')) -join "`n"
# Prvo u promenljivu: PowerShell 5.1 inace ceo niz salje kao jedan objekat.
$usage = $json | ConvertFrom-Json
foreach ($key in 'cores', $VmFamily) {
    $row = $usage | Where-Object { $_.key -eq $key }
    if (-not $row) {
        Write-Host "   ${key}: nema podataka"
        $problems += "Nema podataka o kvoti '$key'. Proveri da li je Microsoft.Compute registrovan."
        continue
    }
    $free = [int]$row.limit - [int]$row.used
    Write-Host "   ${key}: limit $($row.limit), zauzeto $($row.used), slobodno $free"
    if ($free -lt $RequiredVCpu) {
        $problems += "Kvota '$key' nije dovoljna: slobodno $free, potrebno $RequiredVCpu."
    }
}

if ($problems.Count -gt 0) {
    Write-Host "`nNIJE SPREMNO za korak 4:" -ForegroundColor Yellow
    $problems | ForEach-Object { Write-Host " - $_" -ForegroundColor Yellow }
    exit 1
}

# Skripta ne moze da ostavi promenljive u terminalu, pa ih ispisuje za kopiranje.
Write-Host "`nSPREMNO za korak 4. Promenljive za ovaj terminal:" -ForegroundColor Green
Write-Host "`$RG  = `"$ResourceGroup`""
Write-Host "`$AKS = `"$ClusterName`""
Write-Host "`$LOC = `"$Location`""
Write-Host "`$ACR = `"$AcrName`""
exit 0

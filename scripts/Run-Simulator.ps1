param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('venu3', 'venu2', 'venu2plus', 'venusq2', 'fr265', 'fr245')]
    [string]$Device,
    [switch]$SmokeTest,
    [switch]$Journey
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $project

function Find-Java {
    $settings = Get-Content -LiteralPath '.vscode/settings.json' -Raw -ErrorAction SilentlyContinue
    if ($settings) {
        try {
            $configuredJava = ($settings | ConvertFrom-Json).'monkeyC.javaPath'
            if ($configuredJava) {
                $javaFile = Join-Path $configuredJava 'bin/java.exe'
                if (Test-Path -LiteralPath $javaFile) { return $javaFile }
            }
        } catch {
            # Fall back to a Java installation available to the shell.
        }
    }
    $javaCommand = Get-Command java.exe -ErrorAction SilentlyContinue
    if ($javaCommand) { return $javaCommand.Source }
    if ($env:JAVA_HOME) {
        $javaFile = Join-Path $env:JAVA_HOME 'bin/java.exe'
        if (Test-Path -LiteralPath $javaFile) { return $javaFile }
    }
    throw 'Java was not found. Set Monkey C: Java Path in the workspace settings or configure JAVA_HOME.'
}

function Wait-SimulatorExit($processId, $started, $seconds) {
    $deadline = [DateTime]::UtcNow.AddSeconds($seconds)
    do {
        $current = Get-Process -Id $processId -ErrorAction SilentlyContinue
        if (-not $current -or $current.StartTime -ne $started) { return $true }
        Start-Sleep -Milliseconds 250
    } while ([DateTime]::UtcNow -lt $deadline)
    return $false
}

function Stop-Simulator($process) {
    if ($process.HasExited) { return }
    $processId = $process.Id
    $started = $process.StartTime
    if ($process.CloseMainWindow() -and (Wait-SimulatorExit $processId $started 4)) { return }
    $current = Get-Process -Id $processId -ErrorAction SilentlyContinue
    if (-not $current -or $current.StartTime -ne $started) { return }
    Stop-Process -InputObject $current -Force
    if (-not (Wait-SimulatorExit $processId $started 15)) { throw 'The Garmin simulator did not close.' }
}

$garmin = Join-Path $env:APPDATA 'Garmin/ConnectIQ'
$activeSdk = Join-Path $garmin 'current-sdk.cfg'
if (-not (Test-Path -LiteralPath $activeSdk)) {
    throw 'Open Garmin Connect IQ SDK Manager and select an active SDK.'
}
$sdk = (Get-Content -LiteralPath $activeSdk -Raw).Trim()
$sdkBin = Join-Path $sdk 'bin'
$simulatorExe = Join-Path $sdkBin 'simulator.exe'
$shellExe = Join-Path $sdkBin 'shell.exe'
$compiler = Join-Path $sdkBin 'monkeybrains.jar'
foreach ($sdkFile in @($simulatorExe, $shellExe, $compiler)) {
    if (-not (Test-Path -LiteralPath $sdkFile -PathType Leaf)) {
        throw "The active Garmin SDK is incomplete. Missing file $sdkFile"
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $garmin "Devices/$Device/simulator.json"))) {
    throw "Install the $Device device profile in Garmin SDK Manager and run the launcher again."
}
$java = Find-Java
$appName = 'Stopp Norge'
$programName = 'StoppNorge.prg'
$buildPath = "bin/simulator/$Device"
$sessionPath = ".local/simulator/$Device"
$jungle = 'monkey.jungle'
$readyText = 'Stopp Norge: home screen drawn'
$inputs = Get-ChildItem -Path 'source','resources' -Recurse -File
$inputs += Get-Item -LiteralPath 'manifest.xml','monkey.jungle'
if ($Journey) {
    $appName = 'Stopp Journey'
    $programName = 'StoppJourney.prg'
    $jungle = 'journey/watch/monkey.jungle'
    $buildPath = "bin/journey/simulator/$Device"
    $sessionPath = ".local/simulator/journey/$Device"
    $readyText = 'Stopp Journey: home screen drawn'
    $inputs += Get-ChildItem -Path 'journey/watch/source','journey/watch/resources' -Recurse -File
    $inputs += Get-Item -LiteralPath 'journey/watch/manifest.xml',$jungle
}
$buildDir = New-Item -Path $buildPath -ItemType Directory -Force
$program = Join-Path $buildDir.FullName $programName
$latestInput = ($inputs | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1).LastWriteTimeUtc
if (-not (Test-Path -LiteralPath $program) -or (Get-Item -LiteralPath $program).LastWriteTimeUtc -lt $latestInput) {
    $key = '.local/demo-key.der'
    if (-not (Test-Path -LiteralPath $key)) {
        throw 'The local demo key is missing. See the watch setup section of README.md.'
    }
    Write-Host "Building $appName for $Device..."
    & $java '-Dfile.encoding=UTF-8' -jar $compiler -f $jungle -d ($Device + '_sim') -o $program -y $key
    if ($LASTEXITCODE -ne 0) { throw "The Garmin build failed for $Device." }
}

# Garmin uses a single local simulator connection. Restart the active SDK's simulator
# when switching models and keep this project's emulated storage separate.
$running = @(Get-Process -Name simulator -ErrorAction SilentlyContinue)
foreach ($instance in $running) {
    $instancePath = $instance.Path
    if ($instance.HasExited) { continue }
    if ($instancePath -ne $simulatorExe) {
        throw 'A different simulator is running. Close that window before opening this preview.'
    }
    Stop-Simulator $instance
}

$sessionFolder = New-Item -Path $sessionPath -ItemType Directory -Force
$runtime = New-Item -Path (Join-Path $sessionFolder.FullName 'runtime') -ItemType Directory -Force
$output = Join-Path $sessionFolder.FullName 'loader.log'
$errors = Join-Path $sessionFolder.FullName 'loader-errors.log'
$originalTmp = $env:TMP
$originalTemp = $env:TEMP
$originalTmpDir = $env:TMPDIR
$simulator = $null

try {
    $env:TMP = $runtime.FullName
    $env:TEMP = $runtime.FullName
    $env:TMPDIR = $runtime.FullName
    Write-Host "Opening $appName on $Device..."
    $simulator = Start-Process -FilePath $simulatorExe -WorkingDirectory $sdkBin -WindowStyle Normal -PassThru

    $ready = $false
    $listenerPattern = ':1234\s+\S+\s+\S+\s+' + $simulator.Id + '\s*$'
    for ($attempt = 0; $attempt -lt 35; $attempt += 1) {
        if ($simulator.HasExited) { throw 'Garmin simulator closed while starting.' }
        if (netstat.exe -ano -p tcp | Select-String -Pattern $listenerPattern -Quiet) {
            $ready = $true
            break
        }
        Start-Sleep -Milliseconds 300
    }
    if (-not $ready) {
        throw 'Garmin simulator did not open its local connection. Check the simulator window and close any other simulator.'
    }

    # These are the same arguments Garmin passes from its monkeydo.bat.
    $arguments = @('-classpath', ('"{0}"' -f $compiler),
        'com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux',
        '-f', ('"{0}"' -f $program), '-d', $Device, '-s', ('"{0}"' -f $shellExe))
    $loader = Start-Process -FilePath $java -ArgumentList $arguments -WorkingDirectory $sdkBin -WindowStyle Hidden -RedirectStandardOutput $output -RedirectStandardError $errors -PassThru

    for ($attempt = 0; $attempt -lt 48; $attempt += 1) {
        if (Select-String -LiteralPath $output -SimpleMatch $readyText -Quiet) {
            Write-Host "$Device passed: $appName drew its home screen."
            if (-not $SmokeTest) {
                Write-Host 'Use the Garmin simulator window. Close it to end this preview.'
                $simulator.WaitForExit()
            }
            return
        }
        if ($simulator.HasExited -or $loader.HasExited) { break }
        Start-Sleep -Milliseconds 500
    }

    foreach ($file in @($output, $errors)) {
        Get-Content -LiteralPath $file -Tail 8
    }
    $crashLog = Join-Path $runtime.FullName 'com.garmin.connectiq/GARMIN/APPS/LOGS/CIQ_LOG.YML'
    if ((Test-Path -LiteralPath $crashLog) -and (Get-Item -LiteralPath $crashLog).LastWriteTime -ge $simulator.StartTime) {
        Get-Content -LiteralPath $crashLog -Tail 16
    }
    throw "$appName did not confirm startup on $Device. See the logs in $($sessionFolder.FullName)."
} finally {
    $env:TMP = $originalTmp
    $env:TEMP = $originalTemp
    $env:TMPDIR = $originalTmpDir
    if ($SmokeTest -and $simulator) { Stop-Simulator $simulator }
}

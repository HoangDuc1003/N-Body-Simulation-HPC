param(
    [int]$N = 10000, [int]$Steps = 10, [int]$Warmup = 1, [int]$Runs = 5,
    [int]$Threads = 4, [int]$Ranks = 4, [switch]$SkipMPI, [switch]$SkipCUDA
)
$ErrorActionPreference = 'Stop'
function Invoke-CheckedProgram {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed ($LASTEXITCODE)" }
}
$folders = [ordered]@{seq='phase1_sequential'; omp='phase2_openmp'; mpi='phase3_mpi'; cuda='phase4_cuda'}
$names = @{seq='nbody_sim'; omp='nbody_sim_2'; mpi='nbody_mpi'; cuda='nbody_cuda'}
$previous = @{}
Push-Location (Join-Path $PSScriptRoot '..')
try {
    $options = @()
    $phases = @()
    foreach ($phase in $folders.Keys) {
        $key = "NBODY_$($phase.ToUpperInvariant())"
        $previous[$key] = [Environment]::GetEnvironmentVariable($key)
        [Environment]::SetEnvironmentVariable($key, $null)
        if (($phase -eq 'mpi' -and $SkipMPI) -or ($phase -eq 'cuda' -and $SkipCUDA)) { continue }
        $src = $folders[$phase]
        $build = "$src/build"
        $config = @('-S', $src, '-B', $build, '-DCMAKE_BUILD_TYPE=Release')
        if ($phase -eq 'cuda') { $config += '-DCMAKE_CUDA_ARCHITECTURES=native' }
        Invoke-CheckedProgram cmake $config
        Invoke-CheckedProgram cmake @('--build', $build, '--config', 'Release')
        $binary = "$build/Release/$($names[$phase]).exe"
        if (!(Test-Path $binary)) { $binary = "$build/$($names[$phase]).exe" }
        $exe = (Resolve-Path $binary).Path
        [Environment]::SetEnvironmentVariable($key, $exe)
        $options += @("--$phase", $exe)
        $phases += $phase
    }
    $out = 'phase1_sequential/build'
    Invoke-CheckedProgram cl @('/nologo', '/EHsc', '/std:c++17', '/O2', 'bench/test_reference.cpp',
        "/Fo$out/reference.obj", "/Fe$out/reference.exe")
    Invoke-CheckedProgram "$out/reference.exe" @()
    Invoke-CheckedProgram py @('-3', '-B', 'bench/test_compare.py', '-v')
    $report = "$out/fp64-$N-$Steps-$(Get-Date -Format yyyyMMdd-HHmmss).json"
    $arguments = @('-3', '-B', 'bench/compare.py', '--n', $N, '--steps', $Steps,
        '--warmup', $Warmup, '--runs', $Runs, '--threads', $Threads, '--ranks', $Ranks,
        '--output', $report) + $options + @('--phases') + $phases
    Invoke-CheckedProgram py $arguments
    Write-Host "Saved $report"
} finally {
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key]) }
    Pop-Location
}

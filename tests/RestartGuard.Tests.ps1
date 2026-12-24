# i3T4AN (Ethan Blair)
# Project: Rename-ADComputerClient
# File: tests/RestartGuard.Tests.ps1
# First tracked: 2026-12-31

# Parse and extract only the function. Every OS-affecting operation is mocked.
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
    (Join-Path $PSScriptRoot '../Rename-ADComputerClient.ps1'), [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw ($errors -join "`n") }
if ($null -eq $ast.ParamBlock) { throw 'Missing entrypoint parameters.' }
$fn = $ast.Find({ param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Rename-ComputerClient'
}, $true)
. ([scriptblock]::Create($fn.Extent.Text))
$config = @{ CCMExecPath='fixture.exe'; TriggerPolicyGUIDs=@('fixture-guid'); RestartDelaySeconds=0 }
$script:calls = 0
$script:failure = ''
function Rename-Computer {
    [CmdletBinding()] param($NewName, [switch]$Force)
    if ($script:failure -eq 'rename') { throw 'synthetic rename failure' }
}
function Start-Process {
    [CmdletBinding()] param($FilePath, $ArgumentList, [switch]$Wait, [switch]$PassThru)
    [pscustomobject]@{ ExitCode=if ($script:failure -eq 'refresh') { 1 } else { 0 } }
}
function Invoke-WmiMethod {
    [CmdletBinding()] param($Namespace, $Class, $Name, $ArgumentList)
    [pscustomobject]@{ ReturnValue=if ($script:failure -eq 'schedule') { 1 } else { 0 } }
}
function Restart-Computer {
    [CmdletBinding()] param()
    $script:calls++
}
function Start-Sleep { param($Seconds) }
Rename-ComputerClient -Name 'Fixture'
if ($script:calls -ne 0) { throw 'Default invocation must not restart.' }
foreach ($failure in @('rename','refresh','schedule')) {
    $script:failure = $failure
    $threw = $false
    try { Rename-ComputerClient -Name 'Fixture' -Restart } catch { $threw = $true }
    if (-not $threw -or $script:calls -ne 0) { throw "Failure '$failure' did not prevent restart." }
}
$script:failure = ''
Rename-ComputerClient -Name 'Fixture' -Restart
if ($script:calls -ne 1) { throw 'Explicit successful request should call the mock restart once.' }
Write-Output 'Restart guard fixtures passed.'

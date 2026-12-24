# i3T4AN (Ethan Blair)
# Project: Rename-ADComputerClient
# File: Rename-ADComputerClient.ps1
# First tracked: 2025-10-21

param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [ValidateLength(1,15)]
    [ValidatePattern('^[A-Za-z0-9-]+$')]
    [string]$NewComputerName,

    [switch]$Restart
)

# CONFIG BLOCK
$config = @{
    TriggerPolicyGUIDs = @(
        '{00000000-0000-0000-0000-000000000001}',
        # Machine Policy Retrieval
        '{00000000-0000-0000-0000-000000000002}',
        # Machine Policy Evaluation
        '{00000000-0000-0000-0000-000000000003}' # Hardware Inventory
    )
    CCMExecPath = "$env:ProgramFiles\CCM\ccmexec.exe" # Default SCCM client executable
    RestartDelaySeconds = 10
}

function Rename-ComputerClient {
    param([string]$Name, [switch]$Restart)

    Write-Host "Renaming computer to '$Name'..."
    Rename-Computer -NewName $Name -Force -ErrorAction Stop

    # A failed SCCM refresh must not lead to a system reboot.
    $process = Start-Process -FilePath $config.CCMExecPath -ArgumentList '/restart' -Wait -PassThru -ErrorAction Stop
    if ($process.ExitCode -ne 0) {
        throw "SCCM client refresh failed (exit code $($process.ExitCode))."
    }

    foreach ($guid in $config.TriggerPolicyGUIDs) {
        $result = Invoke-WmiMethod -Namespace 'root\ccm' -Class 'SMS_Client' -Name 'TriggerSchedule' -ArgumentList $guid -ErrorAction Stop
        if ($null -eq $result -or $result.ReturnValue -ne 0) {
            throw "Failed to trigger schedule $guid."
        }
    }

    if ($Restart) {
        Start-Sleep -Seconds $config.RestartDelaySeconds
        Restart-Computer -ErrorAction Stop
    }
    else {
        Write-Host 'Rename and policy refresh completed. Restart the computer when convenient.'
    }
}

try {
    Rename-ComputerClient -Name $NewComputerName -Restart:$Restart
}
catch {
    Write-Error "Computer rename or refresh failed: $_. Review the current computer name before retrying."
    exit 1
}

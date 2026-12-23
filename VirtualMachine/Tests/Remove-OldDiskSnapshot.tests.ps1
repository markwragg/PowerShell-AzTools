Describe 'Remove-OldDiskSnapshot' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Remove-OldDiskSnapshot.ps1

        Mock Write-Host { }
        Mock Remove-AzSnapshot { }
        Mock Get-AzSnapshot {
            [PSCustomObject]@{ Name = 'old'; ResourceGroupName = 'testrg'; TimeCreated = (Get-Date).AddDays(-50) }
            [PSCustomObject]@{ Name = 'new'; ResourceGroupName = 'testrg'; TimeCreated = (Get-Date).AddDays(-5) }
        }
    }

    It 'Should ask for confirmation by default' {
        $Binding = (Get-Command Remove-OldDiskSnapshot).ScriptBlock.Attributes | Where-Object { $_ -is [System.Management.Automation.CmdletBindingAttribute] }
        $Binding.ConfirmImpact | Should -Be 'High'
    }

    It 'Should only remove old snapshots with -Confirm:$false' {
        Remove-OldDiskSnapshot -Confirm:$false
        Should -Invoke Remove-AzSnapshot -Exactly 1
    }

    It 'Should remove nothing with -WhatIf' {
        Remove-OldDiskSnapshot -WhatIf
        Should -Invoke Remove-AzSnapshot -Exactly 0
    }
}

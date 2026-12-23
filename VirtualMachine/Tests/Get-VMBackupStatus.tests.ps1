Describe 'Get-VmBackupStatus' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Get-VMBackupStatus.ps1
        . $PSScriptRoot\..\..\Shared\Invoke-PerSubscription.ps1
        Mock Get-AzContext { }

        Mock Get-AzSubscription { [PSCustomObject]@{ Name = 'fakesubscription1' } }
        Mock Select-AzSubscription { }
        Mock Get-AzVM {
            [PSCustomObject]@{ Name = 'vm1'; ResourceGroupName = 'testrg'; Location = 'uksouth' }
            [PSCustomObject]@{ Name = 'vm2'; ResourceGroupName = 'testrg'; Location = 'uksouth' }
        }
        Mock Get-AzRecoveryServicesVault { [PSCustomObject]@{ Name = 'vault1'; ID = '/vaults/vault1' } }
        Mock Get-AzRecoveryServicesBackupStatus {
            if ($Name -eq 'vm1') { [PSCustomObject]@{ BackedUp = $true; VaultId = '/vaults/vault1' } }
            else { [PSCustomObject]@{ BackedUp = $false; VaultId = $null } }
        }
        Mock Get-AzRecoveryServicesBackupContainer { [PSCustomObject]@{ Name = 'container1' } }
        Mock Get-AzRecoveryServicesBackupItem -RemoveParameterType Container {
            [PSCustomObject]@{ ProtectionPolicyName = 'policy1'; LastBackupStatus = 'Completed' }
        }

        $Result = Get-VmBackupStatus
    }

    It 'Should return the backup details of a VM that is backed up' {
        $Result[0].Name | Should -Be 'vm1'
        $Result[0].RecoveryVaultName | Should -Be 'vault1'
        $Result[0].RecoveryVaultPolicy | Should -Be 'policy1'
        $Result[0].LastBackupStatus | Should -Be 'Completed'
    }

    It 'Should not return the previous vault for a VM that is not backed up' {
        $Result[1].Name | Should -Be 'vm2'
        $Result[1].BackedUp | Should -BeFalse
        $Result[1].RecoveryVaultName | Should -BeNullOrEmpty
        $Result[1].RecoveryVaultPolicy | Should -BeNullOrEmpty
    }
}

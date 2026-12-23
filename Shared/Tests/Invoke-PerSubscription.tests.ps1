Describe 'Invoke-PerSubscription' {

    BeforeDiscovery {
        $Cmdlets = @(
            @{ Module = 'Azure'; Command = 'Get-APIManagementExpiringCertificate' }
            @{ Module = 'Azure'; Command = 'Get-AppGatewayExpiringCertificate' }
            @{ Module = 'Azure'; Command = 'Get-AppServiceCertificate' }
            @{ Module = 'Azure'; Command = 'Get-NSGIPWhitelist' }
            @{ Module = 'Azure'; Command = 'Get-VNETAddressSpace' }
            @{ Module = 'VirtualMachine'; Command = 'Get-DiskEncryptionStatus' }
            @{ Module = 'VirtualMachine'; Command = 'Get-OldDiskSnapshot' }
            @{ Module = 'VirtualMachine'; Command = 'Get-VMBackupStatus' }
            @{ Module = 'VirtualMachine'; Command = 'Get-VMDiskEncryptionStatus' }
        )
    }

    BeforeAll {
        . $PSScriptRoot\..\Invoke-PerSubscription.ps1

        # Tracks the current subscription as the context is changed
        $State = @{ Current = 'original'; Selected = @() }

        Mock Get-AzContext { [PSCustomObject]@{ Name = $State.Current } }
        Mock Get-AzSubscription {
            'sub1', 'sub2', 'sub3' | Where-Object { -not $SubscriptionName -or $_ -eq $SubscriptionName } | ForEach-Object { [PSCustomObject]@{ Name = $_ } }
        }
        Mock Set-AzContext -RemoveParameterType Context, SubscriptionObject {
            $Target = if ($Context) { $Context.Name } else { $SubscriptionObject.Name }
            if ($Target -eq $State.Fail) { throw 'Access denied' }
            $State.Current = $Target
            $State.Selected += $Target
        }
    }

    BeforeEach {
        $State.Current = 'original'
        $State.Selected = @()
        $State.Fail = $null
    }

    It 'Should run in every subscription, then return to the original' {
        $Result = Invoke-PerSubscription -ScriptBlock { param($Subscription) "$($Subscription.Name) in $($State.Current)" }

        $Result | Should -Be 'sub1 in sub1', 'sub2 in sub2', 'sub3 in sub3'
        $State.Selected | Should -Be 'sub1', 'sub2', 'sub3', 'original'
    }

    It 'Should only run in the named subscription' {
        Invoke-PerSubscription -SubscriptionName 'sub2' -ScriptBlock { $State.Current } | Should -Be 'sub2'
        $State.Current | Should -Be 'original'
    }

    It 'Should return to the original subscription when the script block fails' {
        { Invoke-PerSubscription -ScriptBlock { throw 'Failed' } } | Should -Throw 'Failed'
        $State.Selected | Should -Be 'sub1', 'original'
    }

    It 'Should return to the original subscription when the pipeline is stopped early' {
        Invoke-PerSubscription -ScriptBlock { $State.Current } | Select-Object -First 1 | Should -Be 'sub1'
        $State.Selected | Should -Be 'sub1', 'original'
    }

    It 'Should skip a subscription that cannot be selected' {
        $State.Fail = 'sub2'
        $Result = Invoke-PerSubscription -ScriptBlock { $State.Current } -ErrorVariable Errors -ErrorAction SilentlyContinue

        $Result | Should -Be 'sub1', 'sub3'
        "$Errors" | Should -Match 'Skipped subscription sub2'
        $State.Current | Should -Be 'original'
    }

    It 'Should warn when it cannot return to the original subscription' {
        $State.Fail = 'original'
        Invoke-PerSubscription -ScriptBlock { } -WarningVariable Warnings -WarningAction SilentlyContinue

        "$Warnings" | Should -Match 'Could not return to the original subscription'
    }

    Context '<Command>' -ForEach $Cmdlets {

        BeforeAll {
            . "$PSScriptRoot\..\..\$Module\Public\$Command.ps1"

            Mock Get-AzApiManagement { }
            Mock Get-AzApplicationGateway { }
            Mock Get-AzResource { }
            Mock Get-AzNetworkSecurityGroup { }
            Mock Get-AzVirtualNetwork { }
            Mock Get-AzDisk { }
            Mock Get-AzSnapshot { }
            Mock Get-AzVM { }
            Mock Get-AzRecoveryServicesVault { }
        }

        It 'Should check every subscription, then return to the original' {
            & $Command
            $State.Selected | Should -Be 'sub1', 'sub2', 'sub3', 'original'
        }
    }

    Context 'Modules' {

        It 'Should be available in the <_> module without being exported' -ForEach 'Azure', 'VirtualMachine' {
            $Module = Import-Module "$PSScriptRoot\..\..\$_\$_.psm1" -Force -PassThru
            try {
                & $Module { Get-Command Invoke-PerSubscription -ErrorAction SilentlyContinue } | Should -Not -BeNullOrEmpty
                $Module.ExportedFunctions.Keys | Should -Not -Contain 'Invoke-PerSubscription'
            }
            finally {
                Remove-Module $Module
            }
        }
    }
}

Describe 'Cmdlet output' {

    BeforeAll {
        . $PSScriptRoot\..\Invoke-PerSubscription.ps1
        . $PSScriptRoot\..\..\Azure\Public\Get-AppServiceCertificate.ps1
        . $PSScriptRoot\..\..\VirtualMachine\Public\Get-OldDiskSnapshot.ps1

        Mock Get-AzContext { }
        Mock Set-AzContext { }
        Mock Get-AzSubscription { [PSCustomObject]@{ Name = 'sub1' } }
    }

    It 'Should return the subscription name and use parameters inside the script block' {
        Mock Get-AzSnapshot {
            [PSCustomObject]@{ Name = 'old'; TimeCreated = (Get-Date).AddDays(-20) }
            [PSCustomObject]@{ Name = 'new'; TimeCreated = (Get-Date).AddDays(-5) }
        }
        $Result = @(Get-OldDiskSnapshot -DaysOlderThan 10)

        $Result.Name | Should -Be 'old'
        $Result.Subscription | Should -BeOfType [string]
        $Result.Subscription | Should -Be 'sub1'
    }

    It 'Should filter certificates by expiry' {
        Mock Get-AzResource {
            foreach ($Days in 10, 100) {
                [PSCustomObject]@{ Name = "cert$Days"; Properties = [PSCustomObject]@{ expirationTime = (Get-Date).AddDays($Days) } }
            }
        }

        (Get-AppServiceCertificate -ExpiresInDays 30).Name | Should -Be 'cert10'
        (Get-AppServiceCertificate).Name | Should -Be 'cert10', 'cert100'
    }
}

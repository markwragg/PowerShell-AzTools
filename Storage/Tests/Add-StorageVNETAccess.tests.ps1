Describe 'Add-StorageVNETAccess' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Add-StorageVNETAccess.ps1
        Import-Module Az.Network

        $Models = 'Microsoft.Azure.Commands.Network.Models'
        $Params = @{ RGName = 'testrg'; Name = 'teststorage'; VNETRGName = 'vnetrg'; VNETName = 'testvnet' }

        Mock Get-AzStorageAccountNetworkRuleSet { [PSCustomObject]@{ DefaultAction = 'Deny'; VirtualNetworkRules = @() } }
        Mock Add-AzStorageAccountNetworkRule { }
        Mock Set-AzVirtualNetwork { }
        Mock Get-AzVirtualNetwork { $TestVNET }
    }

    BeforeEach {
        $TestVNET = New-Object "$Models.PSVirtualNetwork"
        $TestVNET.Subnets = New-Object "System.Collections.Generic.List[$Models.PSSubnet]"
    }

    It 'Should keep existing service endpoints and their locations' {
        $Subnet = New-AzVirtualNetworkSubnetConfig -Name 's1' -AddressPrefix '10.0.0.0/24' -ServiceEndpoint 'Microsoft.Sql'
        $Subnet.ServiceEndpoints[0].Locations = [System.Collections.Generic.List[string]]@('uksouth')
        $Subnet.Id = '/subnets/s1'
        $TestVNET.Subnets.Add($Subnet)

        Add-StorageVNETAccess @Params

        $Subnet.ServiceEndpoints.Service | Should -Be 'Microsoft.Sql', 'Microsoft.Storage'
        $Subnet.ServiceEndpoints[0].Locations | Should -Be 'uksouth'
        Should -Invoke Set-AzVirtualNetwork -Exactly 1
        Should -Invoke Add-AzStorageAccountNetworkRule -Exactly 1
    }

    It 'Should add the endpoint to a subnet that has none' {
        $Subnet = New-AzVirtualNetworkSubnetConfig -Name 's1' -AddressPrefix '10.0.0.0/24'
        $Subnet.ServiceEndpoints = $null
        $Subnet.Id = '/subnets/s1'
        $TestVNET.Subnets.Add($Subnet)

        Add-StorageVNETAccess @Params

        $Subnet.ServiceEndpoints.Service | Should -Be 'Microsoft.Storage'
        Should -Invoke Set-AzVirtualNetwork -Exactly 1
    }

    It 'Should not update a subnet that already has the storage endpoint' {
        $Subnet = New-AzVirtualNetworkSubnetConfig -Name 's1' -AddressPrefix '10.0.0.0/24' -ServiceEndpoint 'Microsoft.Storage'
        $Subnet.Id = '/subnets/s1'
        $TestVNET.Subnets.Add($Subnet)

        Add-StorageVNETAccess @Params

        Should -Invoke Set-AzVirtualNetwork -Exactly 0
        Should -Invoke Add-AzStorageAccountNetworkRule -Exactly 1
    }

    It 'Should change nothing with -WhatIf' {
        $Subnet = New-AzVirtualNetworkSubnetConfig -Name 's1' -AddressPrefix '10.0.0.0/24' -ServiceEndpoint 'Microsoft.Sql'
        $Subnet.Id = '/subnets/s1'
        $TestVNET.Subnets.Add($Subnet)

        Add-StorageVNETAccess @Params -WhatIf

        $Subnet.ServiceEndpoints.Service | Should -Be 'Microsoft.Sql'
        Should -Invoke Set-AzVirtualNetwork -Exactly 0
        Should -Invoke Add-AzStorageAccountNetworkRule -Exactly 0
    }
}

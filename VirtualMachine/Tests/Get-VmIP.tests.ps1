Describe 'Get-VmIP' {

    BeforeAll {
        . $PSScriptRoot\..\Public\Get-VmIP.ps1

        Mock Get-AzNetworkInterface {
            [PSCustomObject]@{
                ResourceGroupName = 'nicrg'
                VirtualMachine    = [PSCustomObject]@{ Id = '/subscriptions/x/resourceGroups/vmrg/providers/Microsoft.Compute/virtualMachines/vm1' }
                IpConfigurations  = @(
                    [PSCustomObject]@{
                        PrivateIpAddress = '10.0.0.4'
                        PublicIpAddress  = [PSCustomObject]@{ Id = '/subscriptions/x/resourceGroups/piprg/providers/Microsoft.Network/publicIPAddresses/pip1' }
                    }
                )
            }
            [PSCustomObject]@{
                ResourceGroupName = 'nicrg'
                VirtualMachine    = [PSCustomObject]@{ Id = '/subscriptions/x/resourceGroups/vmrg/providers/Microsoft.Compute/virtualMachines/vm2' }
                IpConfigurations  = @([PSCustomObject]@{ PrivateIpAddress = '10.0.0.5'; PublicIpAddress = $null })
            }
        }
        Mock Get-AzPublicIpAddress { [PSCustomObject]@{ IpAddress = '203.0.113.10' } }

        $Result = Get-VmIP
    }

    It 'Should return the public IP, looked up in its own resource group' {
        $Result[0].VMName | Should -Be 'vm1'
        $Result[0].PublicIP | Should -Be '203.0.113.10'
        Should -Invoke Get-AzPublicIpAddress -Scope Describe -Exactly 1 -ParameterFilter { $Name -eq 'pip1' -and $ResourceGroupName -eq 'piprg' }
    }

    It 'Should return no public IP for a VM without one' {
        $Result[1].VMName | Should -Be 'vm2'
        $Result[1].PrivateIP | Should -Be '10.0.0.5'
        $Result[1].PublicIP | Should -BeNullOrEmpty
    }
}

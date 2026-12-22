function Get-VmIP {
    <#
    .SYNOPSIS
        Returns the private IP addresses for all VMs in the current subscription.
    #>
    [cmdletbinding()]
    param()

    $Interfaces = Get-AzNetworkInterface

    foreach ($Interface in $Interfaces) {

        if ($Interface.VirtualMachine) {
            $VMName = $Interface.VirtualMachine.Id.split('/')[-1]
            $PrivateIP = $Interface.IpConfigurations.PrivateIpAddress
            
            # The public IP can be in a different resource group to the interface, so get both names from its resource ID
            $PublicIP = foreach ($PublicIPId in ($Interface.IpConfigurations.PublicIpAddress.Id | Where-Object { $_ })) {
                $IdParts = $PublicIPId.Split('/')
                (Get-AzPublicIpAddress -ResourceGroupName $IdParts[4] -Name $IdParts[-1]).IpAddress
            }
        
            [PSCustomObject]@{
                VMName    = $VMName
                RGName    = $Interface.ResourceGroupName
                PrivateIP = $PrivateIP
                PublicIP  = $PublicIP
            }
        }
    }
}
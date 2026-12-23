function Get-VmDiskEncryptionStatus {
    <#
    .SYNOPSIS
        Retrieve disk encryption status for all VMs.
    #>
    [CmdletBinding()]
    param (
        [string]
        $SubscriptionName,

        [int]
        $DaysOlderThan = 45    
    )

    Invoke-PerSubscription -SubscriptionName $SubscriptionName -ScriptBlock {
        param($Subscription)

        $VMs = Get-AzVM

        foreach ($VM in $VMs) {

            $Status = Get-AzVMDiskEncryptionStatus -ResourceGroupName $VM.ResourceGroupName -VMName $VM.Name
            
            [PSCustomObject]@{
                Subscription         = $Subscription.Name
                ResourceGroupName    = $VM.ResourceGroupName
                Name                 = $VM.Name
                OSVolumeEncrypted    = $Status.OSVolumeEncrypted
                DataVolumesEncrypted = $Status.DataVolumesEncrypted
            }
        }
    }
}
function Get-DiskEncryptionStatus {
    <#
    .SYNOPSIS
        Retrieve disk encryption status for all disks.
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

        $Disks = Get-AzDisk

        foreach ($Disk in $Disks) {
            [PSCustomObject]@{
                Subscription      = $Subscription.Name
                ResourceGroupName = $Disk.ResourceGroupName
                Name              = $Disk.Name
                EncryptionEnabled = $Disk.EncryptionSettingsCollection.Enabled
                DiskSizeGB        = $Disk.DiskSizeGB
            }
        }
    }
}
function Get-OldDiskSnapshot {
    <#
    .SYNOPSIS
        Retrieve disk snapshots older than the specified number of days.
    #>
    [CmdletBinding()]
    param (
        [string]
        $SubscriptionName,

        [int]
        $DaysOlderThan = 45    
    )

    $AllSnapshots = Invoke-PerSubscription -SubscriptionName $SubscriptionName -ScriptBlock {
        param($Subscription)

        $Snapshots = Get-AzSnapshot | Where-Object { $_.TimeCreated -le (Get-Date).AddDays(-$DaysOlderThan) } | Sort-Object TimeCreated

        foreach ($Snapshot in $Snapshots) {
            [PSCustomObject]@{
                Subscription      = $Subscription.Name
                ResourceGroupName = $Snapshot.ResourceGroupName
                Name              = $Snapshot.Name
                TimeCreated       = $Snapshot.TimeCreated
                DiskSizeGB        = $Snapshot.DiskSizeGB
                AgeInDays         = ((Get-Date) - $Snapshot.TimeCreated).Days
            }
        }
    }

    $AllSnapshots | Sort-Object TimeCreated
}
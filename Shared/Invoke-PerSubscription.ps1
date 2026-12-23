function Invoke-PerSubscription {
    <#
    .SYNOPSIS
        Runs a script block in one or all subscriptions, then returns to the original subscription.

    .DESCRIPTION
        Used by the cmdlets that have a -SubscriptionName parameter. The script block is passed the subscription as its first
        argument. Subscriptions that can't be selected are skipped with an error. The original Azure context is restored
        afterwards, including when the script block fails or the pipeline is stopped early.

    .EXAMPLE
        Invoke-PerSubscription -SubscriptionName $SubscriptionName -ScriptBlock {
            param($Subscription)
            Get-AzVM | Select-Object Name, @{ Name = 'Subscription'; Expression = { $Subscription.Name } }
        }
    #>
    [CmdletBinding()]
    param(
        # Name of the subscription to use. If not provided then all subscriptions are used.
        [string]
        $SubscriptionName,

        # The commands to run in each subscription.
        [Parameter(Mandatory)]
        [scriptblock]
        $ScriptBlock
    )

    $OriginalContext = Get-AzContext

    $Subscriptions = if ($SubscriptionName) {
        Get-AzSubscription -SubscriptionName $SubscriptionName
    }
    else {
        Get-AzSubscription
    }

    try {
        foreach ($Subscription in $Subscriptions) {

            # If the subscription can't be selected, running the script block would return results from the wrong subscription
            try {
                $Subscription | Set-AzContext -ErrorAction Stop | Out-Null
            }
            catch {
                Write-Error "Skipped subscription $($Subscription.Name) as it could not be selected: $_"
                continue
            }

            & $ScriptBlock $Subscription
        }
    }
    finally {
        if ($OriginalContext) {
            try {
                Set-AzContext -Context $OriginalContext -Force -ErrorAction Stop | Out-Null
            }
            catch {
                Write-Warning "Could not return to the original subscription. Check the current one with Get-AzContext. $_"
            }
        }
    }
}

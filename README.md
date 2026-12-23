# PowerShell-AzTools

[![Tests](https://github.com/markwragg/PowerShell-AzTools/actions/workflows/tests.yml/badge.svg)](https://github.com/markwragg/PowerShell-AzTools/actions/workflows/tests.yml)

A set of tools wrapped around various Az module commands that make them more useful. For example, you can use them to find certificates that are about to expire, VMs that aren't backed up or old disk snapshots across all of your Azure subscriptions.

## Getting started

The tools are split into four modules: `ARM`, `Azure`, `Storage` and `VirtualMachine`. You can import just the ones you need.

1. Install [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) and the Az module:

   ```powershell
   Install-Module Az -Scope CurrentUser
   ```

2. Clone this repository and import a module:

   ```powershell
   git clone https://github.com/markwragg/PowerShell-AzTools.git
   cd PowerShell-AzTools
   Import-Module ./VirtualMachine/VirtualMachine.psm1
   ```

3. Sign in to Azure and run a command:

   ```powershell
   Connect-AzAccount
   Get-VMBackupStatus | Where-Object { -not $_.BackedUp }
   ```

Two cmdlets need an extra module:

| Cmdlet                          | Requires                                                    |
| ------------------------------- | ----------------------------------------------------------- |
| `Get-VNETAddressSpace`          | [Subnet](https://www.powershellgallery.com/packages/Subnet) |
| `Set-EnvVariablesFromADORelease` | [VSTeam](https://www.powershellgallery.com/packages/VSTeam) |

If `Subnet` isn't installed, importing the `Azure` module shows an error for `Get-VNETAddressSpace`, but the other cmdlets still work.

## Cmdlets

Cmdlets marked ⚠️ create, change or delete something. See [Making changes safely](#making-changes-safely).

### ARM

| Cmdlet                              | Description                                                                                                         |
| ----------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `Invoke-ARMDeployment` ⚠️           | Validates an ARM template and shows its What-If result, or deploys it if you use `-RunDeployment`.                  |
| `Set-EnvVariablesFromADORelease` ⚠️ | Creates local environment variables from the variables of an Azure DevOps release pipeline.                          |

### Azure

| Cmdlet                                 | Description                                                                                            |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `Get-APIManagementExpiringCertificate` | Lists the SSL certificates used by API Management resources.                                           |
| `Get-AppGatewayExpiringCertificate`    | Lists the SSL certificates used by App Gateways. Certificates linked to Key Vault are skipped with a warning. |
| `Get-AppInsightsUsage`                 | Shows the retention, daily cap and last 24 hours of usage for App Insights resources.                  |
| `Get-AppServiceCertificate`            | Lists App Service Certificates.                                                                        |
| `Get-NSGIPWhitelist`                   | Lists the source addresses allowed by inbound NSG rules for port 80 or 443.                            |
| `Get-VNETAddressSpace`                 | Lists the address spaces of VNETs and their IP ranges.                                                 |

### Storage

| Cmdlet                     | Description                                                                                                     |
| -------------------------- | --------------------------------------------------------------------------------------------------------------- |
| `Add-StorageVNETAccess` ⚠️ | Allows all of a VNET's subnets to access a storage account, adding the storage service endpoint where needed.   |
| `Compare-StorageBlobs`     | Shows which blobs under one prefix also exist under another prefix in the same container.                       |
| `Get-StorageBlobs`         | Lists the name, size and last modified date of the most recent blobs in one or all containers.                  |
| `Move-StorageBlobs` ⚠️     | Moves blobs from one prefix to another in the same container, removing those already in the destination.        |

### VirtualMachine

| Cmdlet                       | Description                                                                            |
| ---------------------------- | -------------------------------------------------------------------------------------- |
| `Get-DiskEncryptionStatus`   | Shows whether Azure Disk Encryption is enabled for each disk.                          |
| `Get-OldDiskSnapshot`        | Lists disk snapshots older than a number of days (45 by default).                      |
| `Get-VMBackupStatus`         | Shows the backup status, vault and policy of each VM.                                  |
| `Get-VmCertificateExists`    | Checks whether a certificate exists on one or more VMs, using PowerShell remoting.     |
| `Get-VMDiskEncryptionStatus` | Shows whether the OS and data volumes of each VM are encrypted.                        |
| `Get-VmIP`                   | Lists the private and public IP addresses of VMs.                                      |
| `New-VMDiskSnapshot` ⚠️      | Creates a snapshot of every disk of each VM, or of the VMs that match a partial name.  |
| `Remove-OldDiskSnapshot` ⚠️  | Deletes disk snapshots older than a number of days (45 by default).                    |

## Which subscriptions are used

Cmdlets with a `-SubscriptionName` parameter check **all** the subscriptions you have access to, unless you name one. They return you to your original subscription when they finish, and skip any subscription they can't select with an error.

All other cmdlets use your current subscription, which you can set with `Set-AzContext`.

## Examples

Find certificates that expire in the next 30 days:

```powershell
Get-AppGatewayExpiringCertificate -ExpiresInDays 30
Get-AppServiceCertificate -ExpiresInDays 30
```

Export the backup status of the VMs in one subscription:

```powershell
Get-VMBackupStatus -SubscriptionName 'My Subscription' | Export-Csv ./backups.csv
```

List the 20 most recent blobs under a prefix. By default, `Get-StorageBlobs` returns up to 10 blobs per container, with the prefix `FULL`:

```powershell
Get-StorageBlobs -StorageAccountName 'mystorageaccount' -Container 'backups' -Prefix 'daily/' -Limit 20
```

Check an ARM template, then deploy it:

```powershell
Invoke-ARMDeployment -ResourceGroupName 'my-rg' -TemplateFile ./main.json
Invoke-ARMDeployment -ResourceGroupName 'my-rg' -TemplateFile ./main.json -RunDeployment
```

For each template parameter, `Invoke-ARMDeployment` uses the first value it finds in this order:

1. `-TemplateParams`
2. An environment variable with the same name
3. A Key Vault secret, using `-KVName` and `-SecretParams`
4. The parameter file (`-ParamFile`, or `main.parameters.json` for a template named `main.json`)
5. The template's default value

It then prints the values it found. `securestring` values are hidden, but any others are shown in full.

Create environment variables from an Azure DevOps release. The personal access token must be a secure string:

```powershell
$PAT = Read-Host 'Personal access token' -AsSecureString
Set-EnvVariablesFromADORelease -Account 'myorg' -ProjectName 'myproject' -ReleaseName 'myrelease' -Environment 'Test' -PAT $PAT
```

## Making changes safely

Most cmdlets that make changes support `-WhatIf`, which shows what would happen without doing it:

```powershell
Remove-OldDiskSnapshot -DaysOlderThan 90 -WhatIf
New-VMDiskSnapshot -VMName 'web' -WhatIf
```

`Remove-OldDiskSnapshot` also asks you to confirm each deletion. To run it unattended, add `-Confirm:$false`.

`Invoke-ARMDeployment` only deploys if you use `-RunDeployment`. If you add `-WhatIf` as well, it shows the What-If result instead.

`Set-EnvVariablesFromADORelease` has no preview. It only changes environment variables in your current session.

## Checking Terraform variables

[terraform.variables.checks.ps1](Terraform/terraform.variables.checks.ps1) checks that the input variables of a Terraform project exist in an Azure DevOps variable group, so you can find missing ones before a deployment fails. It only reads from Azure DevOps.

It's for projects with a `main.tfvars.json` file whose values are all placeholders, each naming a variable in the group:

```json
{
  "location": "${LOCATION}",
  "sql_password": "${SQL_PASSWORD}"
}
```

For each placeholder, it checks that the variable exists in the group and, unless it's a secret, that it has a value. Azure DevOps doesn't return the values of secrets, so it can't tell you if a secret is empty.

You need Pester 5 or later, and the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) with its Azure DevOps extension. Sign in and set your organization and project first:

```powershell
az extension add --name azure-devops
az login
az devops configure --defaults organization=https://dev.azure.com/myorg project=myproject
```

Then run the checks with the folder that contains `main.tfvars.json` and the name of the variable group:

```powershell
$Checks = New-PesterContainer -Path ./Terraform/terraform.variables.checks.ps1 -Data @{
    TfVarsPath        = 'C:/repos/my-project/terraform'
    VariableGroupName = 'my-project-*'
}
Invoke-Pester -Container $Checks -Output Detailed
```

The group name can include `*` to check several groups at once, such as one for each environment.

## Running the tests

The tests use [Pester](https://pester.dev) 5 or later. They mock all calls to Azure, so you don't need to sign in:

```powershell
Invoke-Pester
```

They also run automatically on every pull request.

# Windows laptop. Consolidated diagnostics from the client runbook.
# Activate the existing BatchLab tunnel before testing.
$StorageHost = "batchstorage007.blob.core.windows.net"
$VmUser = "azureuser"
$SshKey = "C:\FULL-PATH\YOUR-SSH-PRIVATE-KEY.pem"

Test-Path -LiteralPath $SshKey
Resolve-DnsName $StorageHost -Server 172.27.240.1 -Type A
Resolve-DnsName $StorageHost -Type A
Test-NetConnection $StorageHost -Port 443 -InformationLevel Detailed
Test-NetConnection 10.20.1.4 -Port 22
Test-NetConnection 10.30.1.4 -Port 22

# Verify each host fingerprint before accepting a first SSH connection.
ssh -i "$SshKey" -o IdentitiesOnly=yes -o ConnectTimeout=15 "${VmUser}@10.20.1.4" "hostname; whoami"
ssh -i "$SshKey" -o IdentitiesOnly=yes -o ConnectTimeout=15 "${VmUser}@10.30.1.4" "hostname; whoami"

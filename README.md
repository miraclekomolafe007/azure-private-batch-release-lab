# Azure Private Batch Release Lab

An Azure networking lab where a storage account that holds **vaccine batch release records** (sample data only) is reachable **only over a private path**. Admins get in through a WireGuard VPN. The storage account is reached through a private endpoint and private DNS. Access to the data uses a **managed identity**, with no keys or passwords.

I built this as AZ-700 (Azure Network Engineer) preparation.

## What I built

```mermaid
flowchart LR
    ADM[Admin laptop<br/>WireGuard client<br/>172.27.240.0/24] -->|UDP 51820| ACC
    subgraph HUB["VNET-BATCH-HUB 10.10.0.0/16"]
        ACC["VM-BATCH-ACCESS 10.10.2.4<br/>WireGuard server, IP forwarding"]
    end
    subgraph Q["VNET-BATCH-QUALITY 10.20.0.0/16"]
        QV["VM-QUALITY 10.20.1.4<br/>(SNET-QUALITY)"]
        PE["Private endpoint 10.20.2.4<br/>(SNET-PRIVATE-ENDPOINT)"]
    end
    subgraph W["VNET-BATCH-WAREHOUSE 10.30.0.0/16"]
        WV["VM-WAREHOUSE 10.30.1.4"]
    end
    ST[("Storage account batchstorage007<br/>public access disabled<br/>container: release-records")]
    ACC <-->|peering| Q
    ACC <-->|peering| W
    QV -->|HTTPS 443| PE --> ST
    WV -. denied by NSG-BATCH-PE .-> PE
    DNS[["Private DNS zone<br/>privatelink.blob.core.windows.net"]] -.- PE
```

| Piece | What it does |
|---|---|
| Hub VNet and `VM-BATCH-ACCESS` | WireGuard entry point. Has the only public IP. WireGuard (UDP 51820) is open only to the admin's IP. |
| Quality VNet | Holds the quality VM and the private endpoint for the storage account. |
| Warehouse VNet and `VM-WAREHOUSE` | A second workload that must **not** reach the batch records. |
| Peerings | Hub to quality and hub to warehouse. There is no peering between quality and warehouse. |
| Route table `RT-BATCH-VPN-RETURN` | Sends traffic for the VPN range `172.27.240.0/24` back through `VM-BATCH-ACCESS`. |
| Private endpoint and private DNS | `batchstorage007.blob.core.windows.net` resolves to `10.20.2.4` inside the VNets. |
| Storage account | Public network access off, shared key access off, default network rule Deny. |
| NSGs | Each subnet has its own NSG that ends in a `DENY-OTHER` rule. `NSG-BATCH-PE` allows the quality subnet to reach the endpoint on 443 and explicitly denies the warehouse range `10.30.0.0/16`. |
| Managed identity | The VMs use their system-assigned identity to get a token and call the Blob service. No keys. |

## Test scripts

Both scripts are shell scripts with an embedded Python check. They are written to be run from the Azure Portal on the quality VM (Run command, RunShellScript).

| Script | What it checks |
|---|---|
| [`scripts/seed_batch_release_data.sh`](scripts/seed_batch_release_data.sh) | Confirms the storage name resolves **only** to the private endpoint IP `10.20.2.4`. Gets a managed identity token. Uploads a small sample `batch-release.csv` (without overwriting an existing blob) and verifies it by SHA-256. |
| [`scripts/test_blob_access.sh`](scripts/test_blob_access.sh) | `MODE=read` expects a successful authenticated read. `MODE=write-denial` expects the read to work and a write to be refused with HTTP 403 `AuthorizationPermissionMismatch` (a read-only role). |

Both scripts stop if the DNS answer is anything other than `10.20.2.4`, so a wrong DNS setup cannot silently pass.

## Terraform

[`terraform/batch-storageproject-main.tf`](terraform/batch-storageproject-main.tf) is an export of the lab from the Azure portal (azurerm 4.80.0). Please note:

- **It is an export, not hand-written code, and it has not been validated or applied.** Expect small fixes before it applies cleanly.
- **Placeholders.** The subscription ID, the SSH public key, the private endpoint GUID and the public IPs in the NSG rules are replaced with `<…>` markers. Use your own values.
- **Not everything is in the export.** It contains two VMs (`VM-BATCH-ACCESS` and `VM-WAREHOUSE`). `VM-QUALITY`, which the scripts and NSG rules refer to, is not in this file. Role assignments (such as Storage Blob Data Reader) are not in it either.
- **Two `TEMP-VPN-SSH-TEST` rules** on `NSG-BATCH-ACCESS` are leftovers from testing the VPN. Remove them in real use.
- The resources are tagged `DeleteBy` and `Project = AZ700-Batch`. The lab runs in Spain Central.

## Repository layout

```
terraform/   Exported Terraform for the lab
scripts/     Test scripts run on the quality VM
LICENSE      MIT
```

## Related

Another lab of mine: [Azure Virtual WAN with Entra group-based VPN pools](https://github.com/miraclekomolafe007/vwan-p2s-entra-group-pools).

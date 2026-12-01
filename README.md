# Azure Private Batch Release Lab

An Azure networking lab where a storage account that holds **vaccine batch release records** (sample data only) is reachable **only over a private path**. Admins get in through a WireGuard VPN. The storage account is reached through a private endpoint and private DNS. Access to the data uses a **managed identity**, with no keys or passwords.

I built this as AZ-700 (Azure Network Engineer) preparation.

**Full write-up on Medium:** [Secure Azure Cloud Network Infrastructure for Private Access to Vaccine Batch-Release Records](https://medium.com/@miraclekomolafe007/secure-azure-cloud-network-infrastructure-for-private-access-to-vaccine-batch-release-records-c6b02ef0cc49)

The scenario: a vaccine distributor's quality officers must review batch-release records remotely, reviewers must be read-only, and warehouse workloads must not be able to reach the records.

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
| Hub VNet and `VM-BATCH-ACCESS` | Ubuntu VM that acts as the WireGuard server, DNS forwarder (dnsmasq) and firewall (nftables). It has the only public IP. WireGuard (UDP 51820) is open only to the tester's IP. |
| Quality VNet | Holds the quality VM and the private endpoint for the storage account. |
| Warehouse VNet and `VM-WAREHOUSE` | A second workload that must **not** reach the batch records. |
| Peerings | Hub to quality and hub to warehouse. There is no peering between quality and warehouse. |
| Route table `RT-BATCH-VPN-RETURN` | Sends traffic for the VPN range `172.27.240.0/24` back through `VM-BATCH-ACCESS`. |
| Private endpoint and private DNS | `batchstorage007.blob.core.windows.net` resolves to `10.20.2.4` inside the VNets. |
| Storage account | Public network access off, shared key access off, default network rule Deny. |
| NSGs | Each subnet has its own NSG that ends in a `DENY-OTHER` rule. `NSG-BATCH-PE` allows the quality subnet to reach the endpoint on 443 and explicitly denies the warehouse range `10.30.0.0/16`. |
| Managed identity and roles | The VMs use their system-assigned identity to call the Blob service, with no keys. The quality VM was given Storage Blob Data Contributor temporarily to upload the sample data, then kept only Storage Blob Data Reader. A separate Entra guest identity with Reader on the container represents the remote quality officer. |

## Results (as reported in the article)

| Test | Result |
|---|---|
| Quality VM reads the batch CSV | HTTP 200 |
| Quality VM tries to write a new blob | HTTP 403 `AuthorizationPermissionMismatch`. The original CSV was unchanged. |
| Upload of the sample CSV through the private endpoint | HTTP 201, read-back HTTP 200, matching SHA-256 hashes |
| Storage name from the Windows laptop over the VPN | Resolves to `10.20.2.4`, HTTPS works from tunnel address `172.27.240.2`, SSH works to both workload VMs |
| VPN off, then on | TCP to `10.20.2.4:443` fails with the VPN off and works with it on |
| Warehouse isolation test: deny, temporary allow, deny again | Request timed out, then read succeeded (HTTP 200), then timed out again. The temporary quality-to-warehouse peering and allow rule were removed after the test. |
| Reboot of the access VM | Startup-order problem found and fixed. Afterwards nftables, WireGuard and dnsmasq came back active and enabled, forwarding stayed on, and DNS returned `10.20.2.4`. |

The access server is a single point of failure. A production version would need an availability and monitoring plan, patching and key management. The article also covers the $30 monthly budget and alerts I set for the lab.

## Scripts

The test scripts below are shell scripts with an embedded Python check, written to run from the Azure Portal (Run command, RunShellScript). The upload script is an archived equivalent of the one used, as noted in the article.

| Script | What it checks |
|---|---|
| [`scripts/seed_batch_release_data.sh`](scripts/seed_batch_release_data.sh) | Confirms the storage name resolves **only** to the private endpoint IP `10.20.2.4`. Gets a managed identity token. Uploads a small sample `batch-release.csv` (without overwriting an existing blob) and verifies it by SHA-256. |
| [`scripts/test_blob_access.sh`](scripts/test_blob_access.sh) | `MODE=read` expects a successful authenticated read. `MODE=write-denial` expects the read to work and a write to be refused with HTTP 403 `AuthorizationPermissionMismatch` (a read-only role). |

Both scripts stop if the DNS answer is anything other than `10.20.2.4`, so a wrong DNS setup cannot silently pass.

**Access server setup** is in [`scripts/access-server/`](scripts/access-server/), in the order I ran it with Azure Run Command on `VM-BATCH-ACCESS`: packages, IP forwarding, WireGuard keys and config, nftables filtering with a narrow source NAT, a timed firewall rollback helper, dnsmasq, and read-only state checks. Script `12` is a **reconstructed** equivalent of the startup-order repair (the original was not recoverable) and has not been run in Azure. Numbers `04`, `08` and `12` match the references inside the scripts, and there is no script `11` here.

**Windows client** files are in [`scripts/windows-client/`](scripts/windows-client/): a sanitized WireGuard config template with placeholders for the keys and the server address, and the diagnostics script (DNS, HTTPS and SSH checks).

## Terraform

[`terraform/batch-storageproject-main.tf`](terraform/batch-storageproject-main.tf) is an export of the lab from the Azure portal (azurerm 4.80.0). Please note:

- **It is an export, not hand-written code, and it has not been validated or applied.** Expect small fixes before it applies cleanly.
- **Placeholders.** The subscription ID, the SSH public key, the private endpoint GUID and the public IPs in the NSG rules are replaced with `<…>` markers. Use your own values.
- **Not everything is in the export.** It contains two VMs (`VM-BATCH-ACCESS` and `VM-WAREHOUSE`). `VM-QUALITY`, which the scripts and NSG rules refer to, is not in this file. The article mentions exports from two resource groups, and this repo holds one file. Role assignments (such as Storage Blob Data Reader) are not in it either, because I created them in the portal.
- **Two `TEMP-VPN-SSH-TEST` rules** on `NSG-BATCH-ACCESS` are leftovers from testing the VPN. Remove them in real use.
- The resources are tagged `DeleteBy` and `Project = AZ700-Batch`. The lab ran in Spain Central, and the resource group has since been deleted.

## Repository layout

```
terraform/   Exported Terraform for the lab
scripts/     Test scripts, access-server setup, Windows client files
LICENSE      MIT
```

## Related

Another lab of mine: [Azure Virtual WAN with Entra group-based VPN pools](https://github.com/miraclekomolafe007/vwan-p2s-entra-group-pools).

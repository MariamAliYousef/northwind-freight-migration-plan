# Northwind Freight – Migration Plan

## 1. Identity & Administrative Access
The existing on-premises Active Directory environment will be assessed and remediated before migration. The current physical server hosts AD DS, Exchange, and shared file services.
-	Review AD DS health, DNS, replication, privileged accounts, GPOs, and application dependencies.
-	Create individual administrative accounts for IT staff and eliminate shared Administrator account.
-	Apply role-based access control (RBAC), least privilege, and separate standard user accounts from privileged accounts.
-	Configure Microsoft Entra ID integration using Entra Connect Sync on a dedicated member server. Synchronization will maintain identity consistency; it will not replace AD DS.
-	Enable MFA for users, with stronger controls for privileged accounts.
-	Review group membership and remove unnecessary permissions.

## 2. Email Migration – Exchange Online

### Migration Method:
A Cutover Migration is the initial option to evaluate, considering the relatively small environment of 75 mailboxes. The final method will depend on the existing Exchange version, build, server health, migration prerequisites, and acceptable business downtime.
Hybrid Remote Move will be taken into consideration as an alternative if a supported hybrid deployment is acceptable and a gradual migration with coexistence is required.

### Migration Steps:
1.	Assess Exchange version, build, mailbox sizes, mail flow, certificates, public folders, and dependencies.
2.	Verify the selected migration method requirements.
3.	Prepare the Microsoft 365 tenant and verify the company domain.
4.	Migrate a pilot group where supported and validate Outlook connectivity, mail flow, calendars, and permissions.
5.	Migrate remaining mailboxes using the approved migration method.
6.	Validate external and internal mail flow, Autodiscover, DNS, and mailbox data integrity before decommissioning the legacy server.
**Key risks:** Unsupported Exchange configuration, DNS or certificate issues, authentication failures, mail-flow interruption, and incomplete mailbox or permission migration.

### Rollback Plan:
-	In case of migration failure, suspend further mailbox migrations and retain the on-premises Exchange environment to maintain service availability.
-	Investigate and resolve the identified issues before resuming migration.
-	If rollback is required, the supported used to mailbox move-back or recovery procedure for the selected migration method. 
-	Reconcile messages received during the migration window to prevent missing or duplicated mail.
-	Decommission the on-premises Exchange server only after successful migration validation, confirmed mail flow, and formal business acceptance.

## 3. File Migration – OneDrive & SharePoint Online

### Proposed structure:
-	**OneDrive:** Individual employee files.
-	**SharePoint:** Separate departmental sites or libraries for HR, Finance, Operations, and other business departments.
-	**Access:** Map existing NTFS permissions to appropriate Microsoft 365 security groups and SharePoint permissions.

### Migration steps:
1.	Assess file volume, ownership, folder structure, existing permissions, and stale data.
2.	Define SharePoint sites, libraries, and security groups based on departmental requirements.
3.	Configure permissions using least privilege, ensuring HR and Finance data is restricted to authorized users.
4.	Migrate a pilot dataset and validate file integrity, ownership, and access.
5.	Migrate the remaining data in batches and obtain business-owner approval.

## 4. Azure Infrastructure & Network
The Azure environment will host the Internal Portal and SQL Server workloads.

### Azure Infrastructure:
-	Deploy a Production Virtual Network with separate Application and Database subnets, protected by Network Security Groups.
-	Deploy an Azure Virtual Machine for the IIS Internal Portal and enforce HTTPS.
-	Deploy two SQL Server Virtual Machines in the Database subnet to support a High Availability design, subject to SQL edition, application compatibility, and RPO/RTO requirements.
-	Configure Azure Backup to protect the approved virtual machines and SQL databases.
-	Use Azure Monitor for infrastructure, application, and database monitoring.
-	Assess the need for Site-to-Site VPN connectivity between the on-premises environment and Azure.

The warehouse application will remain on Huawei Cloud as required by the client. Its RDP exposure, administrative access, backup, and monitoring will be remediated.

## 5. Monthly Azure Cost Estimation
**Estimated Monthly Azure Cost (USD):**

  Component                Assumption                                 Monthly Estimate
  ------------------------ ---------------------------------------- ------------------
  Internal Portal VM       1 × D2s v5, Windows                                   \$153
  SQL Server VMs           2 × D4s v5, Windows                                   \$612
  Managed Disks            OS, SQL data and log disks                            \$160
  Azure Backup             Estimated protected data and retention                \$150
  Azure Monitor            Logs, alerts and monitoring                            \$30
  Network Transfer         Estimated data transfer                                \$30
  **Estimated Subtotal**                                                   **\$1,135**
  Optional VPN Gateway     Site-to-Site connectivity, if required                \$140
  **Total with VPN**                                                       **\$1,275**

The estimate assumes UAE North, Pay-as-you-go pricing, and 730 operating hours per month. VM compute estimates include Windows licensing but exclude SQL Server licensing.
The estimate excludes Microsoft 365 licenses, Huawei Cloud charges, SQL Server licensing, taxes, and negotiated discounts.

### Estimation Assumptions:
The proposed Azure resources, compute sizing, and monthly cost are preliminary estimates based on the assumptions stated above. Final resource sizing, architecture, and costs will be validated through the technical assessment and finalized subject to client approval. Any required changes will be reflected in the final design and cost estimate before implementation.

## 6. Operations -– Backup, Patching & Monitoring
After migration, establish operational controls to maintain service availability and security.
-	**Backup & Recovery:** Configure backup policies for approved Azure workloads and SQL databases. Monitor backup jobs and perform scheduled restore tests to validate recovery.
-	**Patching:** Establish regular patching schedules for Windows Server, SQL-related components, and Huawei ECS workloads, with testing and maintenance windows.
-	**Monitoring:** Monitor service availability, resource utilization, disk capacity, SQL health, backup status, and critical application alerts.
-	**Access Reviews:** Periodically review privileged accounts, MFA enforcement, security groups, and administrative permissions.
-	**Documentation:** Maintain the approved architecture, configuration records, backup and recovery procedures, and operational instructions.

Operational handover will take place after successful validation, resolution of critical issues, and client acceptance.

## 7. Senior Bonus:
**Requirement:** After six months, shipment documents must only be accessible from company-managed devices, with an auditable record of user access.

### Proposed solution:
1.	**Microsoft Intune:** Enroll company devices and apply compliance policies requiring controls such as BitLocker encryption, supported OS versions and so on.
2.	**Microsoft Entra Conditional Access:** Create a policy requiring compliant devices for authorized shipment-document users accessing SharePoint Online. Deploy in Report-only mode first, validate the impact, then enforce it. Exclude emergency access accounts appropriately.
3.	**SharePoint Online:** Store shipment documents in a dedicated restricted site. Grant access through approved security groups, apply least privilege, and restrict access from unmanaged devices.
4.	**Microsoft Purview Audit:** Enable and review audit events such as file access, modification, download, and sharing activities.

**Access flow:** A user authenticates → Entra Conditional Access evaluates identity and device compliance → SharePoint checks document permissions → access is allowed or blocked → Purview records supported audit activities.

### Validation and limitations:
-	Test access from compliant, unmanaged, and non-compliant devices before enforcement.



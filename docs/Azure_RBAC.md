# Azure RBAC: ko, šta i gde sme

RBAC (role-based access control) određuje ko sme šta da radi sa Azure resursima.
Koristi se u fazama 3 i 4 iz fajla [Steps TODO.md](../Steps%20TODO.md): za push image-a u ACR i za povlačenje image-a na AKS.

## Šta definiše role assignment

Role assignment (dodela uloge) spaja tri stvari:

- **Principal:** ko dobija pristup.
- **Role:** šta sme da radi.
- **Scope:** gde to važi.

```mermaid
flowchart TB
    ra["Role assignment<br/>dodela uloge"]
    ra --- scope["Scope<br/>GDE važi"]
    ra --- role["Role<br/>ŠTA sme"]
    ra --- principal["Principal<br/>KO dobija pristup"]

    scope -.- mg["Management group"]
    mg --> sub["Subscription"]
    sub --> rg["Resource group"]
    rg --> res["Resource<br/>npr. jedan ACR"]

    role -.- owner["Owner"]
    role -.- contributor["Contributor"]
    role -.- acr["AcrPush, AcrPull<br/>i mnoge druge"]

    principal -.- user["User"]
    principal -.- group["Group"]
    principal -.- sp["Service principal"]

    classDef assignment fill:#6d28d9,stroke:#4c1d95,color:#ffffff
    classDef scopeBox fill:#ffedd5,stroke:#c2410c,color:#431407
    classDef roleBox fill:#fce7f3,stroke:#be185d,color:#500724
    classDef principalBox fill:#e0f2fe,stroke:#0369a1,color:#082f49
    class ra assignment
    class scope,mg,sub,rg,res scopeBox
    class role,owner,contributor,acr roleBox
    class principal,user,group,sp principalBox
```

Strelice kod scope-a pokazuju nasleđivanje: uloga dodeljena na subscription-u važi i za sve resource group-e i resurse u njemu.
Zato se bira najuži scope i najmanja uloga koja je dovoljna.
Ako principal ima više uloga, prava se sabiraju. Pristup se oduzima brisanjem role assignment-a.

## Vrste uloga: control plane i data plane

- **Control plane:** upravljanje samim resursom (napravi, podesi, obriši).
- **Data plane:** rad sa onim što je u resursu (image-i, fajlovi, poruke).

Poređenje: control plane je upravnik zgrade koji pravi i ruši magacin, a data plane je magacioner koji unosi i iznosi robu.

| Resurs | Control plane u praksi | Data plane u praksi |
| --- | --- | --- |
| ACR | Napravi ili obriši registry, promeni nivo (`Contributor`) | Push i pull image-a (`AcrPush`, `AcrPull`) |
| AKS | Napravi klaster, dodaj nodove, uradi upgrade (`Contributor`) | Čitaj i menjaj podove i Deployment-e (`Azure Kubernetes Service RBAC Reader`, `Writer`) |
| Storage | Napravi ili obriši storage account (`Contributor`) | Čitaj i upisuj fajlove (`Storage Blob Data Reader`, `Storage Blob Data Contributor`) |

Uloge za AKS data plane važe samo ako je na klasteru uključena Entra ID autorizacija. Inače prava u klasteru određuje Kubernetes RBAC.

**Zamka:** `Owner` nad storage account-om po pravilu ne može da čita fajlove kroz svoj Entra ID nalog, jer mu treba i data plane uloga. Može, međutim, da preuzme pristupne ključeve ili da sebi dodeli tu ulogu.

**Izuzetak kod ACR-a:** `AcrPush` i `AcrPull` po nameni pripadaju data plane-u, ali su im prava upisana u `Actions`, a ne u `DataActions`. Zato na običnom registry-ju (bez ABAC režima) i `Contributor` može push i pull. Pipeline ipak dobija samo `AcrPush`, da ne bi mogao da obriše registry.

## Šta može biti service principal

Service principal je identitet za program (aplikaciju, pipeline, klaster), a ne za čoveka.

```mermaid
flowchart LR
    app["App registration"] -->|"pravi"| spa["Service principal<br/>tip Application"]
    mi["Managed identity"] -->|"pravi"| spm["Service principal<br/>tip ManagedIdentity"]
    spa --> ra["Role assignment"]
    spm --> ra

    ext["Spoljni program<br/>Azure DevOps, GitHub Actions"] -.->|"token"| fed["Federated identity credential<br/>prijava bez lozinke"]
    fed -.->|"podešava se na"| app
    fed -.->|"podešava se na<br/>(samo user-assigned)"| mi

    classDef principalBox fill:#e0f2fe,stroke:#0369a1,color:#082f49
    classDef fedBox fill:#dcfce7,stroke:#15803d,color:#052e16
    classDef assignment fill:#6d28d9,stroke:#4c1d95,color:#ffffff
    class app,mi,spa,spm principalBox
    class ext,fed fedBox
    class ra assignment
```

| Pojam | Šta je | Kako se prijavljuje | Kad se koristi |
| --- | --- | --- | --- |
| **App registration** | Opis aplikacije u Entra ID-u; registracijom u portalu nastaje i service principal | Secret, sertifikat ili federated credential | Program van Azure-a, npr. pipeline |
| **Managed identity** | Identitet za resurs u Azure-u; service principal nastaje sam, bez app registration-a | Azure sam čuva i menja kredencijale | Program u Azure-u, npr. AKS |
| **Federated identity** | Poverenje u token spoljnog servisa | Token spoljnog servisa menja se za Azure token | Kad program van Azure-a treba da uđe bez secreta |

**Važno:** federated identity nije treća vrsta service principal-a, nego način prijave koji se dodaje na app registration ili na user-assigned managed identity.
Uloga se zato dodeljuje service principal-u, a ne federated credential-u.

Postoji i tip `Legacy`, za stare aplikacije nastale pre app registration-a. Nama ne treba.

## Primer: ACR i AKS

| Ko (principal) | Šta (role) | Gde (scope) | Zašto |
| --- | --- | --- | --- |
| Service principal pipeline-a, sa federated prijavom | `AcrPush` | Naš ACR | Pipeline šalje image i sme da ga povuče |
| Managed identity AKS nodova (kubelet) | `AcrPull` | Naš ACR | Klaster samo povlači image |

Drugi red pravi `--attach-acr` kad se klaster poveže sa registry-jem.

Azure RBAC i Kubernetes RBAC nisu isto: prvi uređuje pristup Azure resursima, a drugi (`Role`, `RoleBinding`) pristup objektima u klasteru.

## Kurs

Prvi dijagram je napravljen prema slajdu sa kursa, uz naše dopune:

- [Azure IAM: Core Concepts](https://app.pluralsight.com/ilx/video-courses/azure-iam-core-concepts/course-overview) (Pluralsight)

## Izvori

- [Šta je Azure RBAC](https://learn.microsoft.com/azure/role-based-access-control/overview)
- [Scope](https://learn.microsoft.com/azure/role-based-access-control/scope-overview)
- [Control plane i data plane](https://learn.microsoft.com/azure/azure-resource-manager/management/control-plane-and-data-plane)
- [Definicije uloga: Actions i DataActions](https://learn.microsoft.com/azure/role-based-access-control/role-definitions)
- [Uloge za ACR](https://learn.microsoft.com/azure/container-registry/container-registry-rbac-built-in-roles-overview)
- [Autorizacija na AKS-u](https://learn.microsoft.com/azure/aks/concepts-cluster-authorization)
- [App registration i service principal](https://learn.microsoft.com/entra/identity-platform/app-objects-and-service-principals)
- [Workload identity federation](https://learn.microsoft.com/entra/workload-id/workload-identity-federation)
- [Povezivanje ACR-a i AKS-a](https://learn.microsoft.com/azure/aks/cluster-container-registry-integration)

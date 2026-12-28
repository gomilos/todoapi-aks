# AKS vežba: TodoApi na klasteru u Azure-u

Cilj: napraviti AKS klaster, povući image iz ACR-a bez lozinke, pokrenuti TodoApi i na kraju sve obrisati.
Komande pokreće korisnik, u PowerShell-u, iz korena repoa. Javni pristup (Gateway API) je zasebna, sledeća vežba.

Uloge su objašnjene u fajlu [Azure RBAC](Azure_RBAC.md#primer-acr-i-aks), a cene u [Osnovama Kubernetesa](Kubernetes_osnove.md#šta-se-naplaćuje-acr-i-aks).

## Šta pravimo i koliko košta

| Stavka | Izbor | Cena u USD na sat |
| --- | --- | --- |
| Control plane | Free nivo | 0 |
| Nodovi | 2 × `Standard_D4als_v6` (4 vCPU, 8 GB) | 0,388 |
| Diskovi nodova | 2 × 64 GB (Premium P6) | oko 0,03 |
| Load Balancer i javna IP adresa | AKS ih pravi za izlazni saobraćaj | 0,03 |
| **Ukupno** | | **oko 0,45** |

- Tri sata su oko **1,35 USD**, a ceo dan oko **11 USD**, što je više od mesečnog budžeta. Zato se klaster briše istog dana.
- Procena ne uključuje ACR (0,1666 dnevno) ni prenos podataka. Nejasna stavka `FreeTierInfrastructureCost` bi, ako se naplaćuje, dodala 0,05 na sat.
- Budžet samo šalje email. Ne zaustavlja potrošnju.
- Cene su za West Europe, proverene 2026-12-28.

## Priprema

Koraci 1–3 su besplatni. U koraku 4 počinje naplata ACR-a (0,1666 USD dnevno), a u koraku 5 i klastera.

### 1. Promenljive

Važe samo u otvorenom terminalu. Ako otvoriš novi, pokreni ih ponovo.

```powershell
$RG  = "rg-aks-vezbe"
$AKS = "aks-todoapi"
$LOC = "westeurope"
$ACR = "<ime-acr>"
az acr check-name --name $ACR -o table
```

Umesto `<ime-acr>` upiši ime registry-ja, samo mala slova i brojevi. Može i staro ime. Očekivano: `NameAvailable` je `True`. Ako nije, izaberi drugo ime.

### 2. Registracija provider-a

Pretplata mora da dozvoli svaki tip resursa pre prvog korišćenja. Registracija se ne naplaćuje.

```powershell
az provider register --namespace Microsoft.ContainerRegistry
az provider register --namespace Microsoft.ContainerService
az provider register --namespace Microsoft.Compute
az provider register --namespace Microsoft.Network
```

Traje nekoliko minuta. Ponavljaj proveru dok sva četiri ne budu `Registered`:

```powershell
az provider show --namespace Microsoft.ContainerRegistry --query registrationState -o tsv
az provider show --namespace Microsoft.ContainerService --query registrationState -o tsv
az provider show --namespace Microsoft.Compute --query registrationState -o tsv
az provider show --namespace Microsoft.Network --query registrationState -o tsv
```

### 3. Provera kvote

Kvota je najveći broj vCPU-a koji pretplata sme da koristi u regionu. Vežbi treba 8.

```powershell
az vm list-usage --location $LOC --query "[?name.value=='cores' || name.value=='standardDalv6Family'].{Naziv:localName, Zauzeto:currentValue, Limit:limit}" -o table
```

Očekivano: u oba reda je `Limit` bar 8. Ako nije, ili se red ne pojavi, stani: bira se druga veličina ili se traži veća kvota.

### 4. Novi ACR i slanje `todoapi:v2`

Registry iz faze 3 je obrisan 2026-12-28, pa se pravi ponovo. AKS ne vidi image-e sa tvog računara, pa TodoApi mora u registry.

```powershell
az group create --name rg-acr-vezbe --location $LOC
az acr create --resource-group rg-acr-vezbe --name $ACR --sku Basic --admin-enabled false
az acr login --name $ACR
docker tag todoapi:v2 "$ACR.azurecr.io/todoapi:v2"
docker push "$ACR.azurecr.io/todoapi:v2"
az acr repository show-tags --name $ACR --repository todoapi -o table
```

Očekivano: na spisku je `v2`.

## Klaster: odavde teče glavni trošak

### 5. Resource group i klaster

Grupa je odvojena od `rg-acr-vezbe`, da brisanje klastera ne obriše i registry.

```powershell
az group create --name $RG --location $LOC
az aks create --resource-group $RG --name $AKS --location $LOC --tier free --kubernetes-version 1.36.6 --node-count 2 --node-vm-size Standard_D4als_v6 --node-osdisk-size 64 --attach-acr $ACR --no-ssh-key
```

| Opcija | Zašto |
| --- | --- |
| `--tier free` | Control plane se ne naplaćuje; nema garanciju dostupnosti, što je za vežbu u redu |
| `--kubernetes-version 1.36.6` | Podržana verzija, ista minor verzija kao lokalni `kubectl` |
| `--node-count 2` | Dokumentacija traži bar dva noda za system node pool; podrazumevano je tri |
| `--node-vm-size` | 4 vCPU je dokumentovani minimum za system node pool, a ova veličina nema ograničenja za našu pretplatu |
| `--node-osdisk-size 64` | Manji disk je jeftiniji |
| `--attach-acr` | Dodeljuje ulogu `AcrPull` identitetu nodova (kubelet managed identity), bez lozinke |
| `--no-ssh-key` | Ne koristi i ne pravi SSH ključ; za vežbu ne ulazimo na nodove |

Traje nekoliko minuta. Ako komanda padne, svejedno pokreni [čišćenje](#čišćenje-obavezno), jer su neki resursi možda već napravljeni.

### 6. Povezivanje `kubectl`-a

```powershell
az aks get-credentials --resource-group $RG --name $AKS
kubectl config current-context
kubectl get nodes
```

Očekivano: kontekst je `aks-todoapi`, a oba noda su `Ready`.

**Pažnja:** od sada `kubectl` radi na AKS-u, a ne na lokalnom klasteru. Pre svakog `apply` i `delete` proveri kontekst.

### 7. Provera pristupa ACR-u

```powershell
az aks check-acr --resource-group $RG --name $AKS --acr "$ACR.azurecr.io"
```

Ako prijavi da nema prava, sačekaj nekoliko minuta i ponovi. Nova uloga ne važi uvek odmah.

## Aplikacija

### 8. Deploy

Prvo namespace, podešavanja, probna tajna i Service. Fajl `k8s/todoapi.secret.yaml` postoji samo lokalno.

```powershell
kubectl config current-context
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml -f k8s/todoapi.secret.yaml -f k8s/service.yaml
```

U `k8s/deployment.yaml` piše lokalni image `todoapi:v2`. Komanda ga menja u adresu iz ACR-a samo u onome što šalje klasteru, a fajl ostaje isti:

```powershell
(Get-Content k8s/deployment.yaml -Raw).Replace("image: todoapi:v2", "image: $ACR.azurecr.io/todoapi:v2") | kubectl apply -f -
kubectl rollout status deploy/todoapi -n training
kubectl get pods -n training -o wide
```

Očekivano: oba poda su `1/1`. U koloni `NODE` vidiš na kom su nodu. Ne koristi ovde `kubectl apply -f k8s/`, jer bi vratio lokalni image i izazvao `ImagePullBackOff`.

### 9. Provera aplikacije

```powershell
kubectl port-forward svc/todoapi 8080:80 -n training
```

U drugom terminalu:

```powershell
curl.exe http://localhost:8080/health
```

Očekivano: `{"status":"healthy","version":"v2"}`. Prekini tunel sa `Ctrl+C`.

### 10. Skaliranje

```powershell
kubectl scale deploy/todoapi -n training --replicas=4
kubectl get pods -n training -o wide
kubectl scale deploy/todoapi -n training --replicas=2
```

Očekivano: četiri poda, pa opet dva. Menja se broj podova, a broj nodova i cena ostaju isti.

## Čišćenje, obavezno

### 11. Brisanje klastera

Prvo se uklanja uloga `AcrPull` sa ACR-a, da ne ostane dodeljena identitetu koji više ne postoji. Brisanje grupe traži potvrdu i briše **sve** u njoj, pa prvo pogledaj spisak.

```powershell
az aks update --resource-group $RG --name $AKS --detach-acr $ACR
az resource list --resource-group $RG --query "[].{Ime:name, Tip:type}" -o table
az group delete --name $RG
```

Sačekaj kraj. Grupa `MC_rg-aks-vezbe_aks-todoapi_westeurope`, u kojoj su nodovi, diskovi i Load Balancer, briše se zajedno sa klasterom.

### 12. Potvrda i povratak na lokalni klaster

```powershell
az group list --query "[].name" -o table
az aks list -o table
kubectl config use-context docker-desktop
kubectl config delete-context $AKS
kubectl config delete-cluster $AKS
kubectl config delete-user "clusterUser_${RG}_${AKS}"
```

Očekivano: nema `rg-aks-vezbe`, nema grupe koja počinje sa `MC_` i spisak klastera je prazan. `rg-acr-vezbe` ostaje i dalje se naplaćuje, oko 5 USD mesečno.

Ako ne nastavljaš uskoro, obriši i ACR, zajedno sa svim image-ima:

```powershell
az group delete --name rg-acr-vezbe
```

## Kad nešto ne radi

| Simptom | Prva provera |
| --- | --- |
| `MissingSubscriptionRegistration` | Korak 2: svi provider-i moraju da budu `Registered` |
| Greška o kvoti ili nedostupnoj veličini | Korak 3, pa izbor druge veličine |
| `ImagePullBackOff` | `kubectl describe pod <pod> -n training`, pa korak 7 |
| `CreateContainerConfigError` | Da li su ConfigMap i Secret iz koraka 8 primenjeni |

## Izvori

- [Pravljenje AKS klastera preko Azure CLI-ja](https://learn.microsoft.com/azure/aks/learn/quick-kubernetes-deploy-cli)
- [Povezivanje AKS-a i ACR-a](https://learn.microsoft.com/azure/aks/cluster-container-registry-integration)
- [Zahtevi za system node pool](https://learn.microsoft.com/azure/aks/use-system-pools)
- [Kvote i veličine VM-ova](https://learn.microsoft.com/azure/aks/quotas-skus-regions)
- [Azure Retail Prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices)

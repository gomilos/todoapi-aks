# AKS vežba: TodoApi na klasteru u Azure-u

Cilj: napraviti AKS klaster, povući image iz ACR-a bez lozinke, pokrenuti TodoApi i na kraju sve obrisati.
Komande pokreće korisnik, u PowerShell-u, iz korena repoa. Javni pristup (Gateway API) je zasebna, sledeća vežba.

Uloge su objašnjene u fajlu [Azure RBAC](Azure_RBAC.md#primer-acr-i-aks), a cene u [Osnovama Kubernetesa](Kubernetes_osnove.md#šta-se-naplaćuje-acr-i-aks).

Ova vežba je priprema i prva od tri sesije iz [plana za faze 4 i 5](Plan_faze_4_5.md).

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

Korake 1–3 može da uradi i skripta [aks-priprema.ps1](../scripts/aks-priprema.ps1). Prvo je pokreni sa `-WhatIf`, što radi samo provere, pa bez toga:

```powershell
.\scripts\aks-priprema.ps1 -AcrName "<ime-acr>" -WhatIf
.\scripts\aks-priprema.ps1 -AcrName "<ime-acr>"
```

Na kraju piše `SPREMNO` ili spisak onoga što nedostaje.

| Atribut | Podrazumevano | Obavezan | Čemu služi |
| --- | --- | --- | --- |
| `-AcrName` | – | Da | Ime registry-ja, 5–50 malih slova i brojeva |
| `-ResourceGroup` | `rg-aks-vezbe` | Ne | Grupa za klaster; samo se ispisuje kao `$RG` |
| `-ClusterName` | `aks-todoapi` | Ne | Ime klastera; samo se ispisuje kao `$AKS` |
| `-Location` | `westeurope` | Ne | Region u kom se proverava kvota |
| `-VmFamily` | `standardDalv6Family` | Ne | Porodica VM-ova čija se kvota proverava |
| `-RequiredVCpu` | 8 | Ne | Koliko slobodnih vCPU-a treba (2 noda × 4) |
| `-TimeoutMinutes` | 15 | Ne | Koliko najduže čeka registraciju provider-a |
| `-WhatIf` | Isključeno | Ne | Samo provere, bez registracije |

**Dobro je da znaš:**

- **Promenljive:** skripta ne može da ih ostavi u tvom terminalu, pa na kraju ispisuje `$RG`, `$AKS`, `$LOC` i `$ACR`. Kopiraj ih u terminal pre koraka 4.
- **Sesije 2 i 3:** ako tvoj ACR još postoji, njegovo ime je zauzeto, pa piše `NIJE SPREMNO`. Ako je to jedina stavka na spisku, možeš da nastaviš, ali promenljive tada upiši ručno iz koraka 1.

Ispod su isti koraci ručno.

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

Očekivano: u oba reda je `Limit` bar 8. Ako nije, stani: bira se druga veličina ili se traži veća kvota.

Ako je izlaz prazan, proveri da li je `Microsoft.Compute` iz koraka 2 `Registered`, pa ponovi komandu. Dok nije bio registrovan, upit nije vraćao ništa (viđeno 2026-12-29). Ako je registrovan, a izlaz je i dalje prazan, stani.

### 4. Novi ACR i slanje `todoapi:v2`

**Cilj:** kopija image-a `todoapi:v2` sa tvog računara stiže u ACR, da bi AKS mogao da je preuzme. Lokalni klaster vidi image-e iz Docker Desktop-a, a AKS radi na mašinama u Azure-u i tvoj računar ne vidi.

```text
tvoj računar  -- push -->  ACR         -- pull -->  AKS
 todoapi:v2                 todoapi:v2               podovi
```

Registry iz faze 3 je obrisan 2026-12-28, pa se prvo pravi novi, prazan. Odavde počinje naplata ACR-a:

```powershell
az group create --name rg-acr-vezbe --location $LOC
az acr create --resource-group rg-acr-vezbe --name $ACR --sku Basic --admin-enabled false
```

Zatim se u njega šalje image. Docker Desktop mora da radi:

```powershell
az acr login --name $ACR
docker tag todoapi:v2 "$ACR.azurecr.io/todoapi:v2"
docker push "$ACR.azurecr.io/todoapi:v2"
az acr repository show-tags --name $ACR --repository todoapi -o table
```

| Komanda | Šta radi | Očekivano |
| --- | --- | --- |
| `az group create` | Pravi grupu za registry, odvojenu od grupe za klaster | `Succeeded` |
| `az acr create` | Pravi registry, plan Basic. `--admin-enabled false` isključuje prijavu zajedničkom lozinkom | `Succeeded` |
| `az acr login` | Prijavljuje Docker na registry preko tvog Azure naloga; bez toga je `push` odbijen | `Login Succeeded` |
| `docker tag` | Dodaje istom image-u drugo ime, sa adresom registry-ja. Ništa se ne kopira i ne šalje | Bez izlaza |
| `docker push` | Šalje image u ACR | Na kraju `v2: digest: sha256:...` |
| `az acr repository show-tags` | Proverava šta je stiglo u registry | Na spisku je `v2` |

`docker tag` je potreban jer ime image-a sadrži i odredište. Bez adrese ispred imena, Docker bi `todoapi:v2` pokušao da pošalje na Docker Hub. Lokalni `todoapi:v2` ostaje kakav jeste.

**Provera u portalu** (snimljeno 2026-12-29). U grupi `rg-acr-vezbe` postoji samo registry:

![Azure portal: grupa rg-acr-vezbe sa jednim resursom, Container registry u regionu West Europe](images/acr-resource-group.png)

U registry-ju, pod **Services > Repositories**, vidi se `todoapi` sa tagom `v2`:

![Azure portal: repository todoapi sa jednim tagom v2, njegovim digest-om i tri manifesta](images/acr-repository-todoapi.png)

`Manifest count` je 3 iako je tag samo jedan: `v2` pokazuje na spisak (image index), a u njemu su image za `linux/amd64` i dodatni manifest bez platforme, koji najverovatnije sadrži podatke o build-u.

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

#### Kako se dodeljuje uloga `AcrPull`

Dodeljuje je opcija `--attach-acr`, bez posebne komande. Dodela uloge uvek ima tri dela:

| Deo | U ovoj vežbi |
| --- | --- |
| Ko | Identitet nodova, `aks-todoapi-agentpool` |
| Šta sme | `AcrPull`: samo povlačenje image-a, bez slanja i brisanja |
| Nad čim | Samo registry `$ACR` |

Tokom `az aks create`:

1. Azure pravi klaster i managed identity za nodove. To je nalog za mašine, čiju prijavu vodi Azure, pa nema lozinke koju treba čuvati.
2. CLI tom identitetu dodeljuje ulogu `AcrPull` na registry-ju.
3. CLI čeka da dodela počne da važi. To je red `AAD role propagation done` u izlazu.

Bez `--attach-acr` isto bi se uradilo ručno. Ovo je samo za poređenje, **ne pokreći**, jer uloga već postoji:

```powershell
$KUBELET = az aks show --resource-group $RG --name $AKS --query identityProfile.kubeletidentity.objectId -o tsv
$ACR_ID  = az acr show --name $ACR --query id -o tsv
az role assignment create --assignee-object-id $KUBELET --assignee-principal-type ServicePrincipal --role AcrPull --scope $ACR_ID
```

Uloga se koristi kad pod treba da se pokrene:

```text
pod treba image -> kubelet na nodu -> prijava kao aks-todoapi-agentpool
                -> ACR: ima li AcrPull? -> da -> image se preuzima
```

`kubelet` je program na svakom nodu koji pokreće podove. Image povlači on, a ne aplikacija, pa ulogu ima identitet nodova. Zato u `k8s/deployment.yaml` nema ni lozinke ni `imagePullSecrets`. Slanje image-a u koraku 4 je odvojeno: tamo se koriste prava tvog naloga.

**Provera u portalu.** Dodela se gleda na resursu **nad kojim** uloga važi, dakle na registry-ju, a ne na klasteru. Otvori registry, pa **Access control (IAM) > Check access**, i izaberi `aks-todoapi-agentpool`:

![Azure portal: na registry-ju identitet aks-todoapi-agentpool ima ulogu AcrPull, Scope je This resource](images/acr-iam-acrpull.png)

`Scope: This resource` znači da uloga važi samo za ovaj registry.

Ako istu proveru otvoriš na klasteru, u pretrazi se vide dva identiteta iz ove vežbe:

![Azure portal: Check access na klasteru, pretraga aks prikazuje aks-todoapi i aks-todoapi-agentpool](images/aks-iam-identiteti.png)

| Identitet | Ko ga koristi |
| --- | --- |
| `aks-todoapi` | Klaster (control plane), za upravljanje Azure resursima kao što su mreža i Load Balancer |
| `aks-todoapi-agentpool` | Nodovi (`kubelet`), za povlačenje image-a |

Na klasteru se `AcrPull` ne vidi, jer dodela nije na njemu:

![Azure portal: Check access na klasteru za aks-todoapi-agentpool, nula dodela i poruka o grešci](images/aks-iam-bez-uloge.png)

Portal je ovde prijavio i grešku pri učitavanju, pa sama nula na ovoj slici nije pouzdan dokaz. Merodavna je provera na registry-ju.

U koraku 11 dodelu uklanja `--detach-acr`.

#### Izlaz i provera

**Šta kaže izlaz.** `az aks create` na kraju ispisuje dugačak JSON. Najvažnija polja:

| Polje | Vrednost | Značenje |
| --- | --- | --- |
| `provisioningState` | `Succeeded` | Klaster i nodovi su napravljeni |
| `agentPoolProfiles`: `count`, `vmSize` | 2, `Standard_D4als_v6` | Dva noda, veličina koju smo tražili |
| `sku.tier` | `Free` | Control plane se ne naplaćuje |
| `identityProfile.kubeletidentity` | `objectId` identiteta | Identitet kojim nodovi povlače image; on ima ulogu `AcrPull` na ACR-u |
| `nodeResourceGroup` | `MC_rg-aks-vezbe_aks-todoapi_westeurope` | Grupa u kojoj su nodovi, diskovi i mreža |
| `aadProfile` | `null` | Entra ID prijava još nije uključena, to se radi u sesiji 2 |

U izlazu su i ID pretplate i ID tenanta, pa ga ne objavljuj ceo.

**Provera u portalu** (snimljeno 2026-12-29, lični podaci su zaklonjeni). Grupa za klaster je odvojena od grupe za registry:

![Azure portal: spisak grupa sa rg-acr-vezbe i rg-aks-vezbe](images/aks-resource-groups.png)

Azure pravi i treću grupu, `MC_rg-aks-vezbe_aks-todoapi_westeurope`, za nodove, diskove i mrežu. Na ovoj slici se ne vidi.

U **Kubernetes center > Clusters** klaster je `Running`, sa verzijom 1.36.6:

![Azure portal: klaster aks-todoapi u regionu West Europe, stanje Running, verzija 1.36.6](images/aks-klaster-lista.png)

Na strani **Overview** `Cluster operation status` je `Succeeded`, a `Pricing tier` je `Free`:

![Azure portal: Overview klastera aks-todoapi, Succeeded, Free, Azure CNI Overlay, jedan node pool](images/aks-klaster-overview.png)

Kod `Container registries` piše `Attach a registry` iako je ACR povezan opcijom `--attach-acr`. Ne klikći na to; pristup se proverava u koraku 7.

**Resource visualizer** crta Azure resurse povezane sa klasterom:

![Azure portal: Resource visualizer, od klastera aks-todoapi vode strelice ka javnoj IP adresi i identitetu aks-todoapi-agentpool](images/aks-resource-visualizer.png)

| Resurs | Čemu služi |
| --- | --- |
| `aks-todoapi` | Klaster |
| Public IP address, ime je nasumičan ID | Izlazni saobraćaj: preko nje nodovi i podovi izlaze na internet. Aplikacija preko nje nije dostupna spolja |
| `aks-todoapi-agentpool` | Identitet nodova, sa ulogom `AcrPull` na registry-ju |

Javnu IP adresu i identitet je napravio Azure, u grupi `MC_...`. Dijagram ne prikazuje sve: nodovi, diskovi, mreža i Load Balancer su u istoj grupi, a ovde se ne vide.

U **Kubernetes resources > Services, gateways and ingresses** su za sada samo sistemski Service-i:

![Azure portal: Service-i kubernetes, kube-dns i metrics-server, svi tipa ClusterIP](images/aks-sistemski-servisi.png)

| Service | Čemu služi |
| --- | --- |
| `kubernetes` | Pristup API serveru iz klastera |
| `kube-dns` | Pretvara imena Service-a u IP adrese |
| `metrics-server` | Meri potrošnju CPU-a i memorije |

Svi su `ClusterIP` i nemaju `External IP`, pa nisu dostupni sa interneta.

**Run command** izvršava `kubectl` i `helm` komande kroz portal, bez direktne veze sa klasterom. U ovoj vežbi ga ne koristimo, jer se povezujemo iz terminala:

![Azure portal: prazan editor na strani Run command](images/aks-run-command.png)

### 6. Povezivanje `kubectl`-a

```powershell
az aks get-credentials --resource-group $RG --name $AKS
kubectl config current-context
kubectl get nodes
```

| Komanda | Šta radi | Očekivano |
| --- | --- | --- |
| `az aks get-credentials` | Dodaje adresu klastera i pristupne podatke u tvoj `kubeconfig` i prebacuje `kubectl` na taj klaster. Lokalni kontekst `docker-desktop` ostaje sačuvan | `Merged "aks-todoapi" as current context in ...` |
| `kubectl config current-context` | Pokazuje na koji klaster idu sledeće `kubectl` komande. Ništa ne menja | `aks-todoapi` |
| `kubectl get nodes` | Traži od API servera spisak nodova. Ujedno potvrđuje da veza i prijava rade | Dva noda, oba `Ready` |

Sadržaj `kubeconfig` fajla ne šalji i ne stavljaj u repo, jer su u njemu pristupni podaci.

**Pažnja:** od sada `kubectl` radi na AKS-u, a ne na lokalnom klasteru. Pre svakog `apply` i `delete` proveri kontekst.

### 7. Provera pristupa ACR-u

```powershell
az aks check-acr --resource-group $RG --name $AKS --acr "$ACR.azurecr.io"
```

| Komanda | Šta radi | Očekivano |
| --- | --- | --- |
| `az aks check-acr` | Proverava da li klaster može da pristupi registry-ju i da povuče image iz njega. Opcija `--acr` traži punu adresu, sa `.azurecr.io` | Poruka da klaster može da povlači image iz ACR-a |

Provera se radi pre deploy-a, da se problem sa pravima vidi odmah, a ne tek kao `ImagePullBackOff` na podovima.

**Na Windows-u** komanda može da padne sa `Permission denied when trying to write to ...\Temp\tmp...` (viđeno 2026-12-29, Azure CLI 2.94.1). To ne govori ništa o ACR-u: provera staje pre nego što stigne do klastera, najverovatnije zato što CLI drži otvoren privremeni fajl u koji zatim pokušava da upiše pristupne podatke. Umesto nje proveri da li uloga postoji:

```powershell
az role assignment list --scope $(az acr show --name $ACR --query id -o tsv) --query "[].{Uloga:roleDefinitionName, Identitet:principalId}" -o table
az aks show --resource-group $RG --name $AKS --query identityProfile.kubeletidentity.objectId -o tsv
```

Očekivano: `AcrPull`, sa istim ID-em koji ispiše druga komanda. Da image zaista može da se povuče, potvrđuje korak 8.

Ako `check-acr` prijavi da nema prava, sačekaj nekoliko minuta i ponovi. Nova uloga ne važi uvek odmah.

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

#### Šta imamo posle koraka 8

U portalu, **Kubernetes resources > Namespaces** (snimljeno 2026-12-29):

![Azure portal: šest namespace-ova klastera aks-todoapi, među njima training, svi Active](images/aks-namespaces.png)

| Namespace | Odakle je i čemu služi |
| --- | --- |
| `training` | Naš, iz `k8s/namespace.yaml`; u njemu je TodoApi |
| `default` | Postoji u svakom klasteru; tu idu resursi bez navedenog namespace-a |
| `kube-system` | Sistemske komponente klastera. Ne diraj ga |
| `kube-public` | Podaci koje svi smeju da čitaju |
| `kube-node-lease` | Preko njega nodovi javljaju da su živi |
| `aks-command` | Koristi ga **Run command** iz portala; nije deo naših manifesta |

U **Kubernetes resources > Workloads** su Deployment-i:

![Azure portal: Deployment todoapi u namespace-u training sa 2/2 i sistemski Deployment-i u kube-system](images/aks-workloads.png)

| Deployment | Čemu služi |
| --- | --- |
| `todoapi` | Naša aplikacija; `2/2` znači da su spremna oba tražena poda |
| `coredns` | DNS u klasteru; stoji iza Service-a `kube-dns` |
| `coredns-autoscaler` | Prilagođava broj `coredns` podova veličini klastera |
| `metrics-server` | Meri potrošnju CPU-a i memorije |
| `konnectivity-agent` | Veza između control plane-a, koji vodi Azure, i nodova |
| `konnectivity-agent-autoscaler` | Prilagođava broj `konnectivity-agent` podova |

Naš je samo `todoapi`, a ostalo je AKS sam postavio. Sistemski podovi rade na istim nodovima i troše deo njihovog CPU-a i memorije.

Ne uključuj `Enable metrics`: to je dodatni Azure servis za praćenje, koji može da se naplaćuje, a za vežbu nije potreban.

**Raspored po nodovima.** U ovoj sesiji su oba `todoapi` poda završila na istom nodu (kolona `NODE`). Dve replike ne garantuju dva noda; ako je to potrebno, traži se preko `topologySpreadConstraints` u Deployment-u.

### 9. Provera aplikacije

```powershell
kubectl port-forward svc/todoapi 8080:80 -n training
```

U drugom terminalu:

```powershell
curl.exe http://localhost:8080/health
```

Očekivano: `{"status":"healthy","version":"v2"}`. Prekini tunel sa `Ctrl+C`.

#### Kako znamo da je odgovorio AKS

Sam odgovor to ne dokazuje: ako TodoApi radi i na lokalnom klasteru, vraća isti `v2`, a adresa je u oba slučaja `localhost`. Odlučuje kontekst u trenutku kad se pokrene `port-forward`. Uporedi podove na oba klastera:

```powershell
kubectl config current-context
kubectl --context aks-todoapi get pods -n training -o wide
kubectl --context docker-desktop get pods -n training -o wide
```

| | AKS | Lokalni klaster |
| --- | --- | --- |
| Nod | `aks-nodepool1-...` | `docker-desktop` |
| Image | `$ACR.azurecr.io/todoapi:v2` | `todoapi:v2` |

Za siguran dokaz otvori tunel do poda čije ime postoji samo na AKS-u, uz izričito naveden kontekst:

```powershell
kubectl --context aks-todoapi port-forward pod/<ime-poda-sa-AKS-a> 8080:8080 -n training
```

**Šta znači `--context aks-todoapi`.** Kontekst je sačuvan par „koji klaster + kojim nalogom“, pod jednim imenom, u `kubeconfig` fajlu. Na ovom računaru su dva: `docker-desktop` i `aks-todoapi`, koji je dodao `get-credentials` u koraku 6.

| Način | Na koji klaster ide komanda | Koliko važi |
| --- | --- | --- |
| Bez `--context` | Na trenutni, onaj koji ispisuje `kubectl config current-context` | – |
| `--context aks-todoapi` | Na AKS, bez obzira na trenutni | Samo za tu komandu |
| `kubectl config use-context aks-todoapi` | Na AKS | Za sve sledeće komande, i u drugim terminalima, dok se ne promeni |

`--context` ne menja trenutni kontekst. Koristan je kad radiš sa dva klastera, a posebno uz `apply` i `delete`, jer se iz same komande vidi gde ide. Spisak svih konteksta daje `kubectl config get-contexts`; trenutni je označen zvezdicom.

Isto ime poda vidi se i u portalu, pod **Workloads > Pods**. Port je ovde `8080:8080`, jer se ide pravo na pod, a ne preko Service-a koji sluša na 80.

#### Gde se u portalu vide podovi i nodovi

| Šta | Gde u portalu | Šta se vidi |
| --- | --- | --- |
| Podovi | Klaster > **Kubernetes resources > Workloads**, kartica **Pods**, filter `training` | Ime, status, broj restarta, nod |
| Grupa nodova | Klaster > **Settings > Node pools** | Koliko nodova je traženo i koliko je spremno |
| Nodovi | Klaster > **Settings > Node pools**, kartica **Nodes** | Status, CPU, memorija, broj podova, verzija |
| Jedan nod | Klik na ime noda | Grafikoni za CPU, memoriju, disk i mrežu |
| Nodovi kao Azure mašine | Grupa `MC_...` > resurs tipa **Virtual machine scale set** | Iste mašine, gledane kao Azure VM-ovi |

U portalu samo gledaj: `MC_` grupom upravlja AKS, pa u njoj ništa ne menjaj i ne briši ručno, a `Scale node pool` i `Add node pool` povećavaju cenu.

**Podovi.** Imena su ista kao u izlazu `kubectl get pods`:

![Azure portal: kartica Pods sa dva todoapi poda u namespace-u training, oba 1/1 Running](images/aks-podovi.png)

**Node pool.** `nodepool1` ima 2 tražena i 2 spremna noda. `Scale method: Manual` znači da se broj nodova ne menja sam:

![Azure portal: nodepool1, Succeeded, Running, Manual, 2 tražena i 2 spremna noda](images/aks-node-pools.png)

**Nodovi.** Na njima je ukupno 22 poda, a naša su samo dva; ostali su sistemski:

![Azure portal: dva noda u stanju Ready, sa 10 i 12 podova, verzija 1.36.6](images/aks-nodovi.png)

**Jedan nod.** CPU je oko 3%, a memorija oko 19%, pa mesta za još podova ima dovoljno:

![Azure portal: grafikoni CPU-a, memorije, diska i mreže za nod vmss000000](images/aks-nod-overview.png)

**Grupa `MC_rg-aks-vezbe_aks-todoapi_westeurope`.** U njoj je šest resursa koje je Azure sam napravio:

![Azure portal: šest resursa u MC grupi](images/aks-mc-grupa.png)

| Resurs | Čemu služi |
| --- | --- |
| Virtual machine scale set | Grupa istih VM-ova; to su naša dva noda |
| Virtual network | Privatna mreža u kojoj su nodovi |
| Network security group | Pravila koja dozvoljavaju ili blokiraju mrežni saobraćaj |
| Load balancer `kubernetes` | U ovoj vežbi služi za izlaz na internet |
| Public IP address | Adresa sa koje taj izlazni saobraćaj odlazi |
| Managed Identity `aks-todoapi-agentpool` | Identitet nodova, sa ulogom `AcrPull` |

Diskovi nodova nisu posebno na spisku, ali se naplaćuju. Kako su resursi povezani, crta **Resource visualizer** iste grupe:

![Azure portal: dijagram MC grupe, scale set povezan sa mrežom i load balancer-om, a load balancer sa javnom IP adresom](images/aks-mc-dijagram.png)

#### Deployment, ReplicaSet i podovi u portalu

Podove ne pravi Deployment direktno, nego preko ReplicaSet-a:

```text
Deployment todoapi -> ReplicaSet todoapi-9d4476b4d -> pod ...-ck98v
                                                   -> pod ...-x6rs5
```

| Objekat | Za šta je zadužen |
| --- | --- |
| Deployment | Verzija aplikacije i način zamene stare verzije novom |
| ReplicaSet | Da uvek postoji traženi broj podova te verzije |
| Pod | Pokreće kontejner |

**Workloads > Deployments > `todoapi`.** `Replicas` pokazuje 2 tražena i 2 dostupna poda. `RollingUpdate` znači da se podovi pri novoj verziji menjaju postepeno:

![Azure portal: Overview Deployment-a todoapi, 2/2, strategija RollingUpdate, 25% max unavailable i 25% max surge](images/aks-deployment-overview.png)

**Workloads > Replica sets.** Jedan ReplicaSet, sa image-om iz ACR-a:

![Azure portal: ReplicaSet todoapi-9d4476b4d, 2/2, image todoapi:v2 iz ACR-a](images/aks-replica-sets.png)

**Klik na ReplicaSet.** `Controlled by: Deployment/todoapi` pokazuje ko njime upravlja, a ispod su njegovi podovi:

![Azure portal: Overview ReplicaSet-a, Controlled by Deployment/todoapi, 2 current, 2 desired i dva poda](images/aks-replica-set-overview.png)

Oznaka `9d4476b4d` je `pod-template-hash`, izračunat iz šablona poda u Deployment-u. Zato je ista u imenu ReplicaSet-a i oba poda. Kad se promeni šablon, na primer image, nastaje novi ReplicaSet sa drugom oznakom. Kod skaliranja u koraku 10 šablon ostaje isti, pa ostaje i isti ReplicaSet, a menja se samo broj podova.

### 10. Skaliranje

```powershell
kubectl scale deploy/todoapi -n training --replicas=4
kubectl rollout status deploy/todoapi -n training
kubectl get rs,pods -n training -o wide
```

| Komanda | Šta radi |
| --- | --- |
| `kubectl scale --replicas=4` | Menja traženi broj podova na klasteru. Fajl `k8s/deployment.yaml` ostaje na 2 |
| `kubectl rollout status` | Čeka da svi traženi podovi budu spremni |
| `kubectl get rs,pods -o wide` | Prikazuje ReplicaSet i podove, sa nodom na kom su |

Izlaz od 2026-12-29, skraćen:

```text
NAME                                DESIRED   CURRENT   READY   AGE
replicaset.apps/todoapi-9d4476b4d   4         4         4       25m

NAME                          READY   STATUS    AGE   NODE
pod/todoapi-9d4476b4d-4t84s   1/1     Running   2s    aks-nodepool1-30450516-vmss000000
pod/todoapi-9d4476b4d-849p8   1/1     Running   2s    aks-nodepool1-30450516-vmss000000
pod/todoapi-9d4476b4d-ck98v   1/1     Running   25m   aks-nodepool1-30450516-vmss000000
pod/todoapi-9d4476b4d-x6rs5   1/1     Running   25m   aks-nodepool1-30450516-vmss000000
```

Isto u portalu, **Workloads > Pods**:

![Azure portal: četiri todoapi poda, svi 1/1 Running, dva stara 26 minuta i dva 23 sekunde](images/aks-skaliranje-podovi.png)

- ReplicaSet je ostao isti, `todoapi-9d4476b4d`, jer se promenio samo broj podova.
- Stari podovi nisu dirani, a dva nova su bila spremna za nekoliko sekundi.
- Broj nodova i cena su ostali isti.

**Sva četiri poda su na istom nodu.** Drugi nod je ispravan i na njega smeju da idu podovi. Scheduler ocenjuje nodove, a ovde je prvi verovatno dobio bolju ocenu jer već ima image `todoapi:v2` i manje rezervisanog CPU-a (16% prema 24%). Zato više replika samo po sebi ne štiti od pada noda; za to treba `topologySpreadConstraints`.

Na kraju vrati na dva poda:

```powershell
kubectl scale deploy/todoapi -n training --replicas=2
kubectl get pods -n training
```

Izlaz od 2026-12-29, odmah posle komande:

```text
deployment.apps/todoapi scaled
NAME                      READY   STATUS      RESTARTS   AGE
todoapi-9d4476b4d-4t84s   0/1     Completed   0          3m21s
todoapi-9d4476b4d-849p8   0/1     Completed   0          3m21s
todoapi-9d4476b4d-ck98v   1/1     Running     0          28m
todoapi-9d4476b4d-x6rs5   1/1     Running     0          28m
```

`Completed` znači da se kontejner uredno ugasio, sa izlaznim kodom 0, a pod samo još nije uklonjen sa spiska. Umesto toga se može videti i `Terminating`. Ponovi `kubectl get pods -n training` posle nekoliko sekundi: ostaju samo dva poda.

Ugašena su dva novija poda, a starija rade bez prekida. Todo stavke sačuvane u ugašenim podovima su izgubljene, jer svaki pod drži podatke u svojoj memoriji.

#### Šta još vredi pogledati u portalu

**Events.** Klik na Deployment `todoapi`, pa **Events**. Vidi se istorija ove vežbe: deploy (0 na 2) i oba skaliranja (2 na 4, pa 4 na 2). Vreme je u UTC-u, sat manje od našeg zimskog:

![Azure portal: događaji Deployment-a todoapi, tri ScalingReplicaSet događaja](images/aks-deployment-events.png)

Kartice sa upozorenjima iznad tabele se odnose na ceo klaster, a ne samo na `todoapi`. `Enable historical logs` i `Configure` ne uključuj: šalju podatke u Azure Monitor, što može da se naplaćuje.

**YAML.** Klik na Deployment `todoapi`, pa **YAML**. To je naš manifest, uz polja koja je dodao Kubernetes:

![Azure portal: YAML Deployment-a todoapi sa poljima uid, generation, revision i last-applied-configuration](images/aks-deployment-yaml.png)

| Polje | Značenje |
| --- | --- |
| `generation: 3` | Koliko se puta promenila specifikacija: pravljenje i dva skaliranja |
| `deployment.kubernetes.io/revision: '1'` | Verzija šablona poda. Ostala je 1, jer skaliranje ne menja šablon |
| `last-applied-configuration` | Poslednje što je poslato sa `kubectl apply`; zato tu piše image iz ACR-a |

**Secret.** **Kubernetes resources > Configuration**, kartica sa Secret-ima, pa `todoapi-secret` (vrednost je na slici zaklonjena):

![Azure portal: Secret todoapi-secret tipa Opaque, sa ključem DEMO_API_KEY i zaklonjenom vrednošću](images/aks-secret.png)

Vrednost je samo base64, a to nije enkripcija. Svako ko sme da pročita Secret može i da ga dekodira, bez lozinke. Primer sa izmišljenom vrednošću ispisuje `proba`:

```powershell
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String("cHJvYmE="))
```

Zato se pristup Secret-ima ograničava ulogama (sesija 2), a pravi Secret ne ide u repo ni na sliku.

## Čišćenje, obavezno

### 11. Brisanje klastera

Prvo se uklanja uloga `AcrPull` sa ACR-a, da ne ostane dodeljena identitetu koji više ne postoji. Brisanje grupe traži potvrdu i briše **sve** u njoj, pa prvo pogledaj spisak.

```powershell
az aks update --resource-group $RG --name $AKS --detach-acr $ACR
az resource list --resource-group $RG --query "[].{Ime:name, Tip:type}" -o table
az group delete --name $RG
```

| Komanda | Šta radi | Očekivano |
| --- | --- | --- |
| `az aks update --detach-acr` | Uklanja ulogu `AcrPull` sa registry-ja | `AAD role deletion done`, pa JSON klastera |
| `az resource list` | Prikazuje šta će biti obrisano | Samo `aks-todoapi` |
| `az group delete` | Briše grupu i klaster u njoj. Na pitanje se odgovara sa `y` | Bez izlaza; terminal se vraća kad je gotovo |

Sačekaj kraj. Grupa `MC_rg-aks-vezbe_aks-todoapi_westeurope`, u kojoj su nodovi, diskovi i Load Balancer, briše se zajedno sa klasterom.

**U portalu tokom brisanja** (snimljeno 2026-12-29). Obe grupe imaju oznaku `Deleting`:

![Azure portal: grupa rg-aks-vezbe u stanju Deleting, u njoj klaster aks-todoapi](images/aks-brisanje-grupa.png)

Resursi iz `MC_` grupe nestaju jedan po jedan. Ovde je od njih šest ostao samo Load Balancer:

![Azure portal: MC grupa u stanju Deleting, preostao je samo load balancer kubernetes](images/aks-brisanje-mc-grupa.png)

Ako tada otvoriš neki od tih resursa, portal može da prijavi `The extension encountered an unexpected error`. To najverovatnije znači samo da je resurs u međuvremenu obrisan.

**Posle brisanja** nema više ni `rg-aks-vezbe` ni `MC_` grupe. Ostaje `rg-acr-vezbe`, a pojavila se i grupa `NetworkWatcherRG`:

![Azure portal: spisak grupa posle brisanja, NetworkWatcherRG i rg-acr-vezbe](images/aks-posle-brisanja.png)

#### Odakle grupa `NetworkWatcherRG`

Napravio ju je Azure sam, kao posledicu pravljenja klastera u koraku 5:

```text
az aks create -> AKS pravi virtuelnu mrežu aks-vnet-...
              -> Azure u tom regionu uključuje Network Watcher
              -> nastaje grupa NetworkWatcherRG
```

Network Watcher je Azure alat za dijagnostiku mreže. [Uključuje se automatski](https://learn.microsoft.com/azure/network-watcher/network-watcher-create) kad se u regionu napravi ili izmeni virtuelna mreža. U grupi je samo resurs `NetworkWatcher_westeurope`.

| Pitanje | Odgovor |
| --- | --- |
| Zašto je ostala? | Nije deo klastera ni `MC_` grupe, pa je `az group delete` nije obuhvatio |
| Da li se plaća? | Automatsko uključivanje ne donosi trošak. Dodatne mogućnosti, kao flow logs, mogu da se naplaćuju, a nismo ih uključili |
| Da li je treba obrisati? | Ne mora. Verovatno bi se ponovo pojavila uz sledeći klaster |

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

| Komanda | Šta radi |
| --- | --- |
| `az group list`, `az aks list` | Potvrđuju da su grupe i klaster obrisani |
| `kubectl config use-context` | Vraća `kubectl` na lokalni klaster |
| `kubectl config delete-context`, `delete-cluster`, `delete-user` | Uklanjaju podatke o obrisanom klasteru iz `kubeconfig`-a. Azure CLI to ne radi sam |

Na spisku je i `NetworkWatcherRG`, što je [očekivano](#odakle-grupa-networkwatcherrg).

**Zašto tri `delete` komande?** One ne brišu ništa u Azure-u, jer je klaster obrisan već u koraku 11. Uklanjaju samo tri zapisa koja je `get-credentials` u koraku 6 upisao u `kubeconfig` na tvom računaru: adresu klastera, pristupne podatke i kontekst koji ih povezuje. Razlozi:

- `kubectl` više ne može greškom da se prebaci na klaster koji ne postoji.
- Pristupni podaci koji više ničemu ne služe ne ostaju na disku.
- U sesiji 2 se pravi klaster sa istim imenom, pa stari zapisi ne mogu da se pomešaju sa novim.

Na kraju proveri da je ostao samo lokalni klaster i da na njemu TodoApi i dalje radi:

```powershell
kubectl config get-contexts
kubectl get pods -n training
```

Izlaz od 2026-12-29:

```text
CURRENT   NAME             CLUSTER          AUTHINFO         NAMESPACE
*         docker-desktop   docker-desktop   docker-desktop
NAME                       READY   STATUS    RESTARTS   AGE
todoapi-5c57f9f5f8-87v9t   1/1     Running   0          3d18h
todoapi-5c57f9f5f8-prw7t   1/1     Running   0          3d18h
```

Zvezdica označava trenutni kontekst. Lokalni podovi su stari više od tri dana: rad na AKS-u ih nije dirao, jer su to dva odvojena klastera.

Ako ne nastavljaš uskoro, obriši i ACR, zajedno sa svim image-ima:

```powershell
az group delete --name rg-acr-vezbe
docker rmi "$ACR.azurecr.io/todoapi:v2"
az group list --query "[].name" -o table
```

`docker rmi` uklanja samo lokalno ime sa adresom obrisanog registry-ja. `todoapi:v2` ostaje, jer je to drugo ime istog image-a.

**Stanje posle sesije 1 (2026-12-29): i ACR je obrisan**, da se ne naplaćuje do sesije 2. Od ove vežbe je u Azure-u ostala samo grupa `NetworkWatcherRG`, koja se ne plaća.

**Pre sesije 2** zato ponovi:

1. [Korak 1](#1-promenljive): promenljive i provera da li je ime registry-ja slobodno. Ako staro nije, izaberi drugo.
2. [Korak 4](#4-novi-acr-i-slanje-todoapiv2): novi ACR i slanje `todoapi:v2`, koji i dalje postoji lokalno.

Registracija provider-a (korak 2) ostaje, a kvotu (korak 3) proveri ponovo.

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

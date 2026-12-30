# Napredak: TodoApi od lokalnog Kubernetesa do AKS-a

Ovde su plan po fazama i odluke.
Šta je urađeno i zašto piše u [dnevniku izmena](CHANGES.md).
Pojmovi, YAML primeri i komande su u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md).

**Trenutno:** faze 1 i 2 su završene (2026-12-22 i 2026-12-26), a na redu su dodatne lokalne vežbe. Faza 3 (ACR) je završena 2026-12-28, u projektu `TestDevOps_2026` (Azure DevOps), a registry je zatim obrisan. Za fazu 4 (AKS) komande su spremne, a klaster još nije napravljen.

**Sledeći korak** (najnoviji na dnu, urađeni ostaju kao istorija):

- [x] Primeniti manifeste iz `k8s/`
- [x] Otvoriti aplikaciju preko `kubectl port-forward`
- [x] Ogled sa brisanjem poda
- [x] Ogled sa dve odvojene liste todo stavki
- [x] ConfigMap za `APP_GREETING`
- [x] Secret sa probnom vrednošću
- [x] Rollout verzije `v2`, pa rollback
- [x] Namerni ImagePullBackOff i popravka
- [x] Namerni Service bez endpointa i popravka
- [x] Proveriti Azure prijavu i cene
- [x] Napraviti budget alert, pre prvog Azure resursa (korisnik)
- [ ] Deployment opcije: rolling update, canary i blue-green, lokalno ([plan](#dodatno-deployment-opcije-lokalno))
- [ ] Storage: `emptyDir`, PVC i ConfigMap kao fajl, lokalno ([plan](#dodatno-storage-lokalno))
- [x] Napraviti resource group i ACR (korisnik, faza 3)
- [x] AKS vežba: priprema i novi ACR, koraci 1–4 (korisnik, [uputstvo](docs/AKS_vezba.md))
- [x] AKS vežba: klaster, deploy i brisanje istog dana, koraci 5–12 (korisnik)
- [x] Napraviti plan za faze 4 i 5 ([tri sesije](#plan-tri-sesije-sa-klasterom))
- [x] Registrovati provider-e i proveriti kvotu, koraci 1–3 iz AKS vežbe, besplatno (korisnik)
- [x] Napraviti AKS klaster, korak 5 (korisnik)
- [x] Povezati `kubectl` na AKS i proveriti ulogu `AcrPull`, koraci 6–7 (korisnik)
- [x] Deploy TodoApi na AKS, korak 8 (korisnik)
- [x] Proveriti `/health` preko `port-forward`, korak 9 (korisnik)
- [x] Skalirati TodoApi sa 2 na 4 poda i nazad, korak 10 (korisnik)
- [ ] Dodati `topologySpreadConstraints` u `k8s/deployment.yaml` pre sesije 2, jer su sva četiri poda bila na istom nodu
- [x] Obrisati AKS klaster istog dana, 2026-12-29, korak 11 (korisnik)
- [x] Vratiti `kubectl` na `docker-desktop` i ukloniti kontekst `aks-todoapi`, korak 12 (korisnik)
- [x] Obrisati ACR i `rg-acr-vezbe` posle sesije 1, 2026-12-29 (korisnik)
- [ ] Pre sesije 2 napraviti novi ACR i poslati `todoapi:v2`, koraci 1 i 4 ([uputstvo](docs/AKS_vezba.md#4-novi-acr-i-slanje-todoapiv2)) (korisnik)
- [ ] Napisati uputstvo i manifest za sesiju 2, Gateway API i Azure RBAC, bez klastera (deo C plana)
- [ ] Korak 11 u projektu `TestDevOps_2026`: manifesti, `aks-conn` i stage Deploy, bez klastera (deo E plana)

## Koraci

### Faza 0: Priprema

- [x] .NET API sa CRUD-om i `/health` endpointom
- [x] Multi-stage Dockerfile i image `todoapi:v1`
- [x] Lokalni klaster (Docker Desktop) radi
- [x] Git i javni repo [todoapi-aks](https://github.com/gomilos/todoapi-aks)

### Faza 1: Lokalni Kubernetes

- [x] Namespace `training`
- [x] Deployment sa 2 replike
- [x] Service i pristup aplikaciji preko `kubectl port-forward`
- [x] Readiness i liveness probe na `/health`
- [x] Resource requests i limits
- [x] Ogled: obrisati pod i videti da nastaje novi
- [x] Ogled: videti da svaki pod ima svoju listu todo stavki

### Faza 2: Konfiguracija i greške

Aplikacija na `/` vraća „Hello from TodoApi“ jer `APP_GREETING` nije zadat. ConfigMap čuva takva podešavanja van image-a, pa se pozdrav menja bez novog build-a.

- [x] ConfigMap za `APP_GREETING`
  - [x] Napisati `k8s/configmap.yaml` sa vrednošću za `APP_GREETING` (agent)
  - [x] Povezati ga sa podovima u `k8s/deployment.yaml` (agent)
  - [x] Proveriti oba fajla kroz dry run, koji ništa ne menja na klasteru (agent)
  - [x] Pokrenuti `kubectl apply` i gledati kako Deployment postepeno zamenjuje podove (korisnik)
  - [x] Ogled: promeniti samo ConfigMap i videti da podovi zadržavaju stari pozdrav (korisnik, uputstvo ispod)
- [x] Secret sa probnom vrednošću
  - [x] Napisati šablon `k8s/secret.yaml.example`, bez prave vrednosti (agent)
  - [x] Povezati `DEMO_API_KEY` sa podovima u `k8s/deployment.yaml` i proveriti kroz dry run (agent)
  - [x] Napraviti lokalni `k8s/todoapi.secret.yaml` i potvrditi da ga git ignoriše (korisnik)
  - [x] Primeniti Secret, pa Deployment, i proveriti vrednost u kontejneru (korisnik, uputstvo ispod)
- [x] Rollout verzije `v2`, pa rollback
  - [x] Dodati verziju u odgovor na `/health` i promeniti tag u `k8s/deployment.yaml` (agent)
  - [x] Napraviti image `todoapi:v2` (korisnik)
  - [x] Rollout na `v2`, rollback na `v1`, pa ponovo `v2` (korisnik, uputstvo ispod)
- [x] Namerni ImagePullBackOff i popravka
  - [x] Napisati uputstvo i proveriti kroz dry run da klaster prihvata nepostojeći tag (agent)
  - [x] Objaviti nepostojeći image i naći uzrok u Events (korisnik, koraci 1–6 u uputstvu ispod)
  - [x] Vratiti `v2` u fajl i primeniti ga (korisnik, koraci 7–8)
- [x] Namerni Service bez endpointa i popravka
  - [x] Napisati uputstvo i proveriti kroz dry run da klaster prihvata pogrešan selector (agent)
  - [x] Primeniti pogrešan selector i naći uzrok (korisnik, koraci 1–6 u uputstvu ispod)
  - [x] Vratiti ispravan selector u fajl i primeniti ga (korisnik, koraci 7–8)
- [x] Ingress kao pojam, bez lokalne vežbe (vežba je u fazi 4, preko Gateway API-ja)

#### Uputstvo: ogled sa ConfigMap-om

Cilj: videti da izmena ConfigMap-a sama ne menja podove koji već rade, jer se env varijable čitaju samo pri startu kontejnera.

1. Proveri kontekst (mora da piše `docker-desktop`), pa primeni manifeste i sačekaj kraj rollout-a.

   ```powershell
   kubectl config current-context
   kubectl apply -f k8s/
   kubectl rollout status deploy/todoapi -n training
   ```

   Podovi se ovde menjaju jer je u šablon poda u `k8s/deployment.yaml` dodat `env`. Todo stavke se pri tome brišu.

2. Pogledaj vrednost u kontejneru i zapamti imena podova.

   ```powershell
   kubectl exec deploy/todoapi -n training -- printenv APP_GREETING
   kubectl get pods -n training
   ```

   Očekivano: `Pozdrav iz ConfigMap-a`.

3. U `k8s/configmap.yaml` promeni vrednost, npr. u `"Novi pozdrav"`, sačuvaj fajl i primeni samo njega.

   ```powershell
   kubectl apply -f k8s/configmap.yaml
   ```

   Očekivano: `configmap/todoapi-config configured`.

4. Uporedi ConfigMap i kontejner.

   ```powershell
   kubectl get configmap todoapi-config -n training -o yaml
   kubectl exec deploy/todoapi -n training -- printenv APP_GREETING
   kubectl get pods -n training
   ```

   Očekivano: ConfigMap ima novu vrednost, kontejner i dalje staru, a imena podova su ista.

5. Zameni podove, pa proveri ponovo.

   ```powershell
   kubectl rollout restart deploy/todoapi -n training
   kubectl rollout status deploy/todoapi -n training
   kubectl exec deploy/todoapi -n training -- printenv APP_GREETING
   kubectl get pods -n training
   ```

   Očekivano: `Novi pozdrav` i podovi sa novim imenima.

6. Potvrdi kroz aplikaciju: tunel u jednom terminalu, poziv u drugom. Tunel otvori tek sada, jer se prekida kad njegov pod bude zamenjen.

   ```powershell
   kubectl port-forward svc/todoapi 8080:80 -n training
   ```

   ```powershell
   curl.exe http://localhost:8080/
   ```

Ako novi podovi ne postanu `1/1`, pogledaj Events u `kubectl describe pod <pod> -n training`. `CreateContainerConfigError` obično znači da ConfigMap ili ključ ne postoji.

Objašnjenje je u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md#configmap-podešavanja-van-image-a).

#### Uputstvo: Secret sa probnom vrednošću

Cilj: dati podu osetljivo podešavanje koje ne ulazi u git i videti da base64 nije enkripcija. Koristi samo izmišljenu vrednost.

1. Napravi lokalni fajl iz šablona, pa u njemu promeni `DEMO_API_KEY`, npr. u `"probna-tajna-123"`.

   ```powershell
   Copy-Item k8s/secret.yaml.example k8s/todoapi.secret.yaml
   ```

2. Potvrdi da ga git ignoriše.

   ```powershell
   git check-ignore -v k8s/todoapi.secret.yaml
   ```

   Očekivano: red sa pravilom `*.secret.yaml`. Ako nema izlaza, stani: fajl bi mogao da ode u javni repo.

3. Proveri kontekst (mora da piše `docker-desktop`), pa primeni prvo Secret, a zatim ostalo.

   ```powershell
   kubectl config current-context
   kubectl apply -f k8s/todoapi.secret.yaml
   kubectl apply -f k8s/
   kubectl rollout status deploy/todoapi -n training
   ```

   Podovi se menjaju jer je u šablon poda dodata nova env varijabla. Todo stavke se pri tome brišu.

4. Pogledaj Secret. `describe` prikazuje samo ključ i veličinu, bez vrednosti.

   ```powershell
   kubectl describe secret todoapi-secret -n training
   ```

5. Pročitaj vrednost iz klastera i vrati je iz base64.

   ```powershell
   $b64 = kubectl get secret todoapi-secret -n training -o jsonpath='{.data.DEMO_API_KEY}'
   $b64
   [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
   ```

   Očekivano: prvo base64 tekst, pa tvoja vrednost. Nije trebao nikakav ključ, pa to nije enkripcija.

6. Proveri vrednost u kontejneru.

   ```powershell
   kubectl exec deploy/todoapi -n training -- printenv DEMO_API_KEY
   ```

Objašnjenje je u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md#secret-osetljiva-podešavanja).

#### Uputstvo: rollout na `v2` i rollback

Cilj: objaviti novu verziju image-a, vratiti prethodnu i videti da rollback menja klaster, a ne fajl.

1. Napravi image pre `apply`. Bez njega novi podovi ne mogu da krenu (`ErrImagePull`, pa `ImagePullBackOff`).

   ```powershell
   docker build -t todoapi:v2 .
   docker images todoapi
   ```

   Očekivano: na spisku su i `v1` i `v2`.

2. Proveri kontekst (mora da piše `docker-desktop`), pa objavi `v2`.

   ```powershell
   kubectl config current-context
   kubectl apply -f k8s/
   kubectl rollout status deploy/todoapi -n training
   ```

3. Proveri koji image je u Deployment-u i šta aplikacija odgovara.

   ```powershell
   kubectl get deploy todoapi -n training -o wide
   kubectl port-forward svc/todoapi 8080:80 -n training
   ```

   U drugom terminalu:

   ```powershell
   curl.exe http://localhost:8080/health
   ```

   Očekivano: `{"status":"healthy","version":"v2"}`. Zatim prekini tunel sa `Ctrl+C`.

4. Pogledaj istoriju i vrati prethodnu verziju.

   ```powershell
   kubectl rollout history deploy/todoapi -n training
   kubectl rollout undo deploy/todoapi -n training
   kubectl rollout status deploy/todoapi -n training
   ```

5. Ponovi korak 3. Očekivano: image `todoapi:v1` i `{"status":"healthy"}`, bez verzije.

6. Uporedi sa fajlom: u `k8s/deployment.yaml` i dalje piše `todoapi:v2`. Zato sledeći `apply` ponovo objavljuje `v2`:

   ```powershell
   kubectl apply -f k8s/
   kubectl rollout status deploy/todoapi -n training
   kubectl rollout history deploy/todoapi -n training
   ```

   Na kraju su fajl i klaster opet usklađeni. Svaka zamena podova briše todo stavke.

Objašnjenje je u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md#rollout-i-rollback).

#### Uputstvo: namerni ImagePullBackOff i popravka

Cilj: objaviti image koji ne postoji, naći uzrok u Events i videti da stari podovi za to vreme i dalje rade.

1. Proveri polazno stanje: kontekst je `docker-desktop`, a oba poda su `1/1`. Zapamti njihova imena.

   ```powershell
   kubectl config current-context
   kubectl get pods -n training
   ```

2. U `k8s/deployment.yaml` promeni `image: todoapi:v2` u `image: todoapi:v99` i sačuvaj fajl. Taj tag ne postoji. Ovu izmenu nemoj da commit-uješ.

3. Proveri fajl kroz dry run, pa ga primeni.

   ```powershell
   kubectl apply --dry-run=server -f k8s/deployment.yaml
   kubectl apply -f k8s/deployment.yaml
   kubectl rollout status deploy/todoapi -n training --timeout=60s
   ```

   Očekivano: dry run prolazi, jer klaster tada ne proverava da li image postoji. `rollout status` posle 60 sekundi prijavljuje grešku. `--timeout` prekida samo čekanje, a ne rollout.

4. Pogledaj podove i ReplicaSet-ove.

   ```powershell
   kubectl get pods -n training
   kubectl get rs -n training
   ```

   Očekivano: dva stara poda su i dalje `1/1`, a jedan novi je `0/1` sa statusom `ErrImagePull` ili `ImagePullBackOff`. Status se smenjuje kako Kubernetes pokušava ponovo.

5. Nađi uzrok. Umesto `<novi-pod>` upiši ime poda koji je `0/1`.

   ```powershell
   kubectl describe pod <novi-pod> -n training
   kubectl logs <novi-pod> -n training
   ```

   Očekivano: u Events, na dnu prvog izlaza, piše da povlačenje `todoapi:v99` nije uspelo. `logs` vraća grešku, jer kontejner nije ni krenuo.

6. Potvrdi da aplikacija i dalje radi.

   ```powershell
   kubectl port-forward svc/todoapi 8080:80 -n training
   ```

   U drugom terminalu:

   ```powershell
   curl.exe http://localhost:8080/health
   ```

   Očekivano: `{"status":"healthy","version":"v2"}`. Zatim prekini tunel sa `Ctrl+C`.

7. Popravi fajl: vrati `image: todoapi:v2`, sačuvaj i potvrdi da nema razlike u odnosu na git.

   ```powershell
   git diff k8s/deployment.yaml
   ```

   Očekivano: nema razlika. Ako ih ima, ispravi ih pre sledećeg koraka.

8. Primeni ispravan fajl i proveri stanje.

   ```powershell
   kubectl apply -f k8s/deployment.yaml
   kubectl rollout status deploy/todoapi -n training
   kubectl get pods -n training
   ```

   Očekivano: neispravan pod nestaje, a dva stara poda imaju ista imena kao u koraku 1. Nisu ni menjani, pa su i todo stavke sačuvane.

Zašto ovde ne koristimo `kubectl rollout undo`: i on bi popravio klaster, ali bi u fajlu ostao `v99`, pa bi sledeći `apply` vratio grešku.

Objašnjenje je u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md#imagepullbackoff-image-ne-može-da-se-povuče).

#### Uputstvo: namerni Service bez endpointa i popravka

Cilj: pogrešnim selektorom odvojiti Service od podova, naći uzrok i videti da podovi za to vreme rade.

1. Proveri polazno stanje: kontekst je `docker-desktop`, oba poda su `1/1`, a EndpointSlice ima dve IP adrese. Zapamti imena podova.

   ```powershell
   kubectl config current-context
   kubectl get pods -n training -o wide
   kubectl get endpointslices -n training -l kubernetes.io/service-name=todoapi
   ```

   Očekivano: adrese u koloni `ENDPOINTS` su iste kao u koloni `IP` kod podova.

2. U `k8s/service.yaml`, pod `selector`, promeni `app: todoapi` u `app: todo-api` i sačuvaj fajl. Ime Service-a (`metadata.name`) ne diraj. Ovu izmenu nemoj da commit-uješ.

3. Proveri fajl kroz dry run, pa ga primeni.

   ```powershell
   kubectl apply --dry-run=server -f k8s/service.yaml
   kubectl apply -f k8s/service.yaml
   ```

   Očekivano: obe komande prolaze (`configured`). Kubernetes ne proverava da li neki pod ima tu labelu.

4. Pogledaj simptom.

   ```powershell
   kubectl get pods,svc -n training
   kubectl get endpointslices -n training -l kubernetes.io/service-name=todoapi
   ```

   Očekivano: podovi su i dalje `1/1`, sa istim imenima, a Service postoji. Samo EndpointSlice više nema IP adrese (`<unset>`).

5. Nađi uzrok: uporedi selector Service-a sa labelama podova.

   ```powershell
   kubectl describe svc todoapi -n training
   kubectl get pods -n training --show-labels
   kubectl get pods -n training -l app=todo-api
   ```

   Očekivano: `Selector` je `app=todo-api`, a podovi imaju `app=todoapi`. Poslednja komanda traži podove po selektoru Service-a i ne nalazi nijedan.

6. Potvrdi da je problem u Service-u, a ne u aplikaciji. Prvo probaj preko Service-a:

   ```powershell
   kubectl port-forward svc/todoapi 8080:80 -n training --pod-running-timeout=10s
   ```

   Očekivano: `error: timed out waiting for the condition` posle desetak sekundi, jer `kubectl` po selektoru ne nalazi pod. Zatim direktno do poda, sa imenom iz koraka 1:

   ```powershell
   kubectl port-forward pod/<pod> 8080:8080 -n training
   ```

   U drugom terminalu:

   ```powershell
   curl.exe http://localhost:8080/health
   ```

   Očekivano: `{"status":"healthy","version":"v2"}`. Zatim prekini tunel sa `Ctrl+C`.

7. Popravi fajl: vrati `app: todoapi`, sačuvaj i potvrdi da nema razlike u odnosu na git.

   ```powershell
   git diff k8s/service.yaml
   ```

   Očekivano: nema razlika. Ako ih ima, ispravi ih pre sledećeg koraka.

8. Primeni ispravan fajl i proveri stanje.

   ```powershell
   kubectl apply -f k8s/service.yaml
   kubectl get endpointslices -n training -l kubernetes.io/service-name=todoapi
   kubectl get pods -n training
   ```

   Očekivano: obe IP adrese su se vratile, a podovi imaju ista imena kao u koraku 1. Menjao se samo Service, pa nema rollout-a i todo stavke su sačuvane.

Objašnjenje je u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md#service-bez-endpointa).

### Dodatno: Deployment opcije (lokalno)

Radi se na Docker Desktop klasteru, bez troškova, pa ne zavisi od faza 3 i 4.
Objašnjenja, dijagrami i link ka kursu su u fajlu [Deployment opcije](docs/Deployment_opcije.md).

- [x] Prebaciti slajdove u tekst i dijagrame (agent)
- [ ] Odgledati kurs [Deploying Your Code](https://app.pluralsight.com/ilx/video-courses/kubernetes-software-development-deploying-code/course-overview) (korisnik)
- [ ] Rolling update: zadati `maxSurge` i `maxUnavailable` i pratiti zamenu podova
- [ ] Canary: mali Deployment nove verzije iza istog Service-a
- [ ] Blue-green: dva Deployment-a i prebacivanje selectora na Service-u
- [ ] Job i CronJob (modul 5 kursa)

### Dodatno: Storage (lokalno)

Radi se na Docker Desktop klasteru, bez troškova, sa zasebnim probnim podom. TodoApi se ne menja.
Objašnjenja, manifest i komande su u fajlu [Storage](docs/Storage.md).

- [x] Napisati objašnjenja i uputstvo i proveriti manifest kroz dry run (agent)
- [ ] Napraviti `k8s/vezbe/storage-demo.yaml` iz uputstva (agent, na početku vežbe)
- [ ] Deo 1: videti šta preživi restart kontejnera i brisanje poda (korisnik)
- [ ] Deo 2: ConfigMap kao fajl koji se osvežava bez restarta (korisnik)
- [ ] Deo 3: obrisati PVC i potvrditi da je nestao i PV (korisnik)
- [ ] Primer sa kursa: MongoDB sa Secret-om i trajnim diskom ([uputstvo](docs/Storage.md#primer-sa-kursa-mongodb-sa-secret-om-i-trajnim-diskom))
  - [x] Opisati primer, prilagoditi manifest i proveriti ga kroz dry run (agent)
  - [ ] Napraviti `k8s/vezbe/mongo-demo.yaml` iz uputstva (agent, na početku vežbe)
  - [ ] Upisati zapis, obrisati pod i videti da je zapis ostao (korisnik)
  - [ ] Obrisati bazu, PVC i Secret (korisnik)

### Faza 3: ACR

- [x] Proveriti Azure prijavu i cene
- [x] Napraviti budget alert, pre prvog Azure resursa (korisnik)
  - Budžet `vezbe-budjet` (10 USD mesečno) važi za ceo billing account; upozorenja su Actual 50% i Forecasted 100%, na email (provereno 2026-12-28)
- [x] Objasniti uloge `AcrPush` i `AcrPull`, role assignment i service principal ([Azure RBAC](docs/Azure_RBAC.md))
- [x] Resource group `rg-acr-vezbe` i registry, Basic plan, West Europe (korisnik)
- [x] Push image-a u ACR iz Azure Pipelines (korisnik)

Push je rađen u projektu **`TestDevOps_2026`** (Azure DevOps), a ne u ovom repou. Pipeline tamo pravi image `healthapi` i šalje ga u ACR preko konekcije `acr-conn`, koja ima samo ulogu `AcrPush` (PR 11, build 27). Povlačenje na lokalni računar je provereno. Koraci i slike su u tom projektu, u fajlu `Plan5_Azure_DevOps_CICD.md`, korak 10.

Registry i `rg-acr-vezbe` su obrisani istog dana, pa se više ne naplaćuju. U [AKS vežbi](docs/AKS_vezba.md), korak 4, pravi se novi ACR i u njega šalje `todoapi`.

Dok registry ne postoji, Docker stage u pipeline-u projekta `TestDevOps_2026` ne može da uspe. Kad se ACR ponovo napravi, konekciji `acr-conn` treba opet dodeliti `AcrPush`, jer je i ta uloga obrisana.

#### Gde je šta za ACR i AKS

| Tema | Gde | Stanje |
| --- | --- | --- |
| Uloge i pristup za ACR i AKS | [Azure RBAC](docs/Azure_RBAC.md) | Napisano 2026-12-28 |
| Push image-a u ACR iz Azure Pipelines | Projekat `TestDevOps_2026` (Azure DevOps), grana `main`, `Plan5_Azure_DevOps_CICD.md`, korak 10 | Završeno 2026-12-28 |
| Komande za AKS | [AKS vežba](docs/AKS_vezba.md) | Napisano 2026-12-28, vežba nije počela |
| Redosled koraka za AKS | [Referenca iz kursa](#referenca-redosled-koraka-iz-kursa) u fazi 4 | Zapisano 2026-12-27, vežba nije počela |
| Cene ACR-a i AKS-a | [Šta se naplaćuje](docs/Kubernetes_osnove.md#šta-se-naplaćuje-acr-i-aks) | Provereno 2026-12-28; za AKS ostaje izlazni saobraćaj |

Konekcija `dockerhub-conn` važi samo za Docker Hub, pa je za ACR napravljena nova, `acr-conn`.

### Faza 4: AKS

Klaster se naplaćuje dok postoji. Svaka vežba se završava brisanjem resursa.
Komande su u fajlu [AKS vežba](docs/AKS_vezba.md); pokreće ih korisnik.

- [x] Pripremiti komande i proveriti cene, verzije i veličine VM-ova (agent)
- [x] Registrovati provider-e i proveriti kvotu
- [x] Napraviti novi ACR i poslati `todoapi:v2`
- [x] AKS klaster
- [x] Povlačenje image-a iz ACR-a preko Managed Identity ([uloga `AcrPull`](docs/Azure_RBAC.md#primer-acr-i-aks))
- [x] Deploy aplikacije i provera preko `port-forward`
- [ ] Javni pristup preko Gateway API-ja (`Gateway` i `HTTPRoute`), u sledećoj vežbi
- [x] Skaliranje
- [ ] RBAC sa najmanjim potrebnim pravima
- [x] Obrisati resurse i potvrditi da su obrisani

#### Plan: tri sesije sa klasterom

Ceo plan, sa fajlovima i proverama, je u fajlu [Plan za faze 4 i 5](docs/Plan_faze_4_5.md). Ovde je samo pregled.

Klaster se pravi na početku svake sesije i briše istog dana. Jedna sesija od tri sata je oko 1,35 USD, a ACR između sesija oko 0,17 USD dnevno.

| Deo | Sadržaj | Klaster |
| --- | --- | --- |
| A | Provider-i, kvota i novi ACR (koraci 1–4) | Ne |
| B | **Sesija 1:** osnovna vežba (koraci 5–12) | Da |
| C | Uputstvo i manifest za sesiju 2, instalacija `kubelogin`-a | Ne |
| D | **Sesija 2:** Gateway API, pa Entra ID i Azure RBAC na namespace-u `training` | Da |
| E | Projekat `TestDevOps_2026`: manifesti, konekcija `aks-conn`, stage Deploy i metrika (faza 5) | Ne |
| F | **Sesija 3:** deploy HealthApi-ja iz Azure Pipelines i Application Insights (faza 5) | Da |
| G | README i brisanje `rg-acr-vezbe` | Ne |

Uslov za deo B: kvota je bar 8 vCPU.

#### Referenca: redosled koraka iz kursa

Izvor je kurs „Kubernetes for Software Development: Moving to the Cloud“, autor Travis Thomsen, modul 4:

- [GitHub repo kursa](https://github.com/rivethead42/kubernetes-for-software-development-moving-to-the-cloud)
- [Komande za modul 4](https://github.com/rivethead42/kubernetes-for-software-development-moving-to-the-cloud/blob/module04/Commands.md)

Redosled u kursu: resource group, AKS klaster, `get-credentials`, Deployment i Service, HPA, upgrade klastera, cluster autoscaler, brisanje klastera.

Komande se ne kopiraju doslovno, jer je grana `module04` poslednji put menjana u julu 2025. Razlike su proverene 2026-12-27:

| Tema | U kursu | Kod nas |
| --- | --- | --- |
| Image | Javni registry, tag `latest` | ACR (faza 3), tag sa verzijom |
| Pristup registry-ju | Nije potreban | `--attach-acr`, koji klasteru dodeljuje ulogu `AcrPull` |
| Verzija Kubernetesa | 1.32.5, van standardne podrške od marta 2026 | [Podržana verzija](https://learn.microsoft.com/azure/aks/supported-kubernetes-versions), sada 1.35, 1.36 ili 1.37 |
| Node | Jedan `standard_a2_v2`; serija Av2 [se gasi 2028-11-15](https://learn.microsoft.com/azure/virtual-machines/sizes/lifecycle/retirements-and-capacity-restrictions) | Dva `Standard_D4als_v6`, prema [zahtevima za system node pool](https://learn.microsoft.com/azure/aks/use-system-pools) |
| Javni pristup | Service tipa `LoadBalancer` | Gateway API |
| Monitoring | `--enable-addons monitoring` | Izostavlja se u prvoj vežbi, jer može dodatno da se naplaćuje |
| Brisanje | `az aks delete`, briše samo klaster | Briše se cela resource group napravljena za vežbu |

### Faza 5: Automatizacija i završetak

Faza 5 se radi u projektu **`TestDevOps_2026`** (Azure DevOps), gde već postoji gotov CI/CD pipeline za `healthapi`: build, test i push image-a u registry. Preostaje deploy na AKS, opisan u koraku 11 plana.

- [Projekat na Azure DevOps-u](https://dev.azure.com/gomilos/TestDevOps_2026/_git/TestDevOps_2026) (traži prijavu)
- [Plan5_Azure_DevOps_CICD.md na Azure DevOps-u](https://dev.azure.com/gomilos/TestDevOps_2026/_git/TestDevOps_2026?path=/Plan5_Azure_DevOps_CICD.md) (traži prijavu)
- [Plan5_Azure_DevOps_CICD.md, lokalna kopija](../../Azure_Devops/TestDevOps_2026/Plan5_Azure_DevOps_CICD.md) (radi samo na lokalnom računaru)

Azure DevOps zamenjuje GitHub Actions, a kroz pipeline ide HealthApi umesto TodoApi-ja. Redosled u odnosu na sesije sa klasterom je u fajlu [Plan za faze 4 i 5](docs/Plan_faze_4_5.md), delovi E, F i G.

- [x] Azure Pipelines: build, test i push u ACR (HealthApi, korak 10)
- [x] Prijava na ACR preko OIDC-a, bez sačuvane lozinke (konekcija `acr-conn`)
- [ ] Prijava na AKS preko OIDC-a (konekcija `aks-conn`, korak 11)
- [ ] Azure Pipelines: deploy na AKS kroz environment `prod` (korak 11)
- [ ] Application Insights sa bar jednom sopstvenom metrikom
- [ ] README sa dijagramom i objašnjenjem odluka

## Odluke

| Datum | Odluka | Razlog |
| --- | --- | --- |
| 2026-12-21 | Zaseban repo samo za ovaj projekat | Kod, manifesti i pipeline su zajedno, bez materijala sa kurseva |
| 2026-12-21 | Lokalni Kubernetes pre AKS-a | Besplatno je, a manifesti se uz male izmene koriste i na AKS-u |
| 2026-12-21 | Podaci za sada ostaju u memoriji | Fokus je na infrastrukturi; baza se dodaje ako zatreba |
| 2026-12-22 | TodoApi pre url-shortener POC-a | Jedna nova stvar u isto vreme: prvo Kubernetes i Azure, pa SDD proces i baza |
| 2026-12-22 | Readiness i liveness na istom `/health` | Aplikacija nema bazu ni drugu zavisnost, pa za sada nema razlike između „spremna“ i „živa“ |
| 2026-12-22 | Zabrana pristupa kredencijalima i u `AGENTS.md` i u `.claude/settings.json` | Tekst važi za sve agente i skill-ove, a `deny` pravila ga tehnički sprovode u Claude Code-u |
| 2026-12-22 | Bez CPU limita, samo `requests.cpu` i limit za memoriju | CPU limit usporava aplikaciju i kad je node slobodan; upozorenje editora se svesno ignoriše |
| 2026-12-22 | U dokumentaciji su sopstveni Mermaid dijagrami, a slajdovi iz `docs/images/` ipak idu u repo | Odluka korisnika; prvobitno su bili u `.gitignore` jer su materijal sa kursa |
| 2026-12-25 | Šablon za Secret se zove `secret.yaml.example`, a ne `*.yaml` | `kubectl apply -f k8s/` ga preskače, pa ne može da pregazi pravi Secret |
| 2026-12-26 | Gateway API na AKS-u umesto lokalne vežbe sa Ingress-om | Ingress API se više ne razvija, Ingress NGINX je povučen, a AKS prelazi na Gateway API |
| 2026-12-28 | Za AKS dva noda `Standard_D4als_v6`, u zasebnoj grupi `rg-aks-vezbe` | Ispunjava zahteve za system node pool, jeftiniji je od `D4as_v5` i nema ograničenja za našu pretplatu; brisanje klastera ne dira ACR |
| 2026-12-29 | Faze 4 i 5 u tri sesije sa klasterom | Odluka korisnika; svaka sesija ima jednu temu i lakše se prati, iako se klaster pravi tri puta |
| 2026-12-29 | RBAC preko Entra ID-a i Azure RBAC-a, a ne samo Kubernetes RBAC | Uloga može da važi samo za `training`, a isti model posle koristi GitHub Actions |
| 2026-12-29 | Mali xUnit projekat pre pipeline-a | Pipeline treba da proveri `/health` i CRUD, a testova još nema |
| 2026-12-29 | Automatski deploy sa `main`, uz promenljivu `AKS_ENABLED` | Odluka korisnika; promenljiva preskače push i deploy dok klaster ne postoji, da workflow ne pada |
| 2026-12-30 | Faza 5 se radi u projektu `TestDevOps_2026` (Azure DevOps) | Odluka korisnika; tamo već postoji gotov CI/CD pipeline |
| 2026-12-30 | Azure DevOps zamenjuje GitHub Actions; ne prave se xUnit projekat za TodoApi ni `AKS_ENABLED` (menja odluke od 2026-12-29) | Odluka korisnika; pipeline za HealthApi već ima testove, a deploy se kontroliše odobrenjem na environment-u `prod` |

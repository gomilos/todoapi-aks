# Napredak: TodoApi od lokalnog Kubernetesa do AKS-a

Ovde su plan po fazama i odluke.
Šta je urađeno i zašto piše u [dnevniku izmena](CHANGES.md).
Pojmovi, YAML primeri i komande su u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md).

**Trenutno:** faza 2, konfiguracija i greške (faza 1 završena 2026-12-22).

**Sledeći korak** (najnoviji na dnu, urađeni ostaju kao istorija):

- [x] Primeniti manifeste iz `k8s/`
- [x] Otvoriti aplikaciju preko `kubectl port-forward`
- [x] Ogled sa brisanjem poda
- [x] Ogled sa dve odvojene liste todo stavki
- [x] ConfigMap za `APP_GREETING`
- [x] Secret sa probnom vrednošću
- [x] Rollout verzije `v2`, pa rollback
- [ ] Namerni ImagePullBackOff i popravka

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
- [ ] Namerni ImagePullBackOff i popravka
- [ ] Namerni Service bez endpointa i popravka
- [ ] Ingress (opciono)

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

### Faza 3: ACR

- [ ] Proveriti Azure prijavu i cene
- [ ] Resource group i registry
- [ ] Push image-a u ACR

### Faza 4: AKS

Klaster se naplaćuje dok postoji. Svaka vežba se završava brisanjem resursa.

- [ ] AKS klaster
- [ ] Povlačenje image-a iz ACR-a preko Managed Identity
- [ ] Deploy aplikacije i javni pristup
- [ ] Skaliranje
- [ ] RBAC sa najmanjim potrebnim pravima
- [ ] Obrisati resurse i potvrditi da su obrisani

### Faza 5: Automatizacija i završetak

- [ ] GitHub Actions: build, test i push u ACR
- [ ] Prijava na Azure preko OIDC-a, bez sačuvane lozinke
- [ ] GitHub Actions: deploy na AKS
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

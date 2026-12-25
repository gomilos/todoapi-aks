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
- [ ] ConfigMap za `APP_GREETING`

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

- [ ] ConfigMap za `APP_GREETING`
  - [x] Napisati `k8s/configmap.yaml` sa vrednošću za `APP_GREETING` (agent)
  - [x] Povezati ga sa podovima u `k8s/deployment.yaml` (agent)
  - [x] Proveriti oba fajla kroz dry run, koji ništa ne menja na klasteru (agent)
  - [ ] Pokrenuti `kubectl apply` i gledati kako Deployment postepeno zamenjuje podove (korisnik)
- [ ] Secret sa probnom vrednošću
- [ ] Rollout verzije `v2`, pa rollback
- [ ] Namerni ImagePullBackOff i popravka
- [ ] Namerni Service bez endpointa i popravka
- [ ] Ingress (opciono)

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

# Napredak: TodoApi od lokalnog Kubernetesa do AKS-a

Ovde pratimo šta je sledeće i šta je urađeno.
Pojmovi, YAML primeri i komande su u [Osnovama Kubernetesa](docs/Kubernetes_osnove.md).

**Trenutno:** faza 1, lokalni Kubernetes.
**Sledeći korak:** primeniti manifeste iz `k8s/` i otvoriti aplikaciju preko `kubectl port-forward`.

## Koraci

### Faza 0: Priprema

- [x] .NET API sa CRUD-om i `/health` endpointom
- [x] Multi-stage Dockerfile i image `todoapi:v1`
- [x] Lokalni klaster (Docker Desktop) radi
- [x] Git i javni repo [todoapi-aks](https://github.com/gomilos/todoapi-aks)

### Faza 1: Lokalni Kubernetes

- [ ] Namespace `training`
- [ ] Deployment sa 2 replike
- [ ] Service i pristup aplikaciji preko `kubectl port-forward`
- [ ] Readiness i liveness probe na `/health`
- [ ] Resource requests i limits
- [ ] Ogled: obrisati pod i videti da nastaje novi
- [ ] Ogled: videti da svaki pod ima svoju listu todo stavki

### Faza 2: Konfiguracija i greške

- [ ] ConfigMap za `APP_GREETING`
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

## Dnevnik

Najnoviji unos ide na vrh. Za svaki dan: šta je urađeno, šta je zapelo i šta je naučeno.

### 2026-12-22

- U `docs/Kubernetes_osnove.md` dodato od čega se sastoji klaster (control plane, node, pod) i šta se desi posle `kubectl apply`, sa Mermaid dijagramima.
- U `docs/Kubernetes_osnove.md` dodato kako Namespace, Deployment i Service rade zajedno i objašnjenje upozorenja „No CPU limit specified".
- Agentima i skill-ovima zabranjen pristup profilima browsera, SSH-u, ključevima i kredencijalima (`AGENTS.md` i `.claude/settings.json`).
- Uporeden ovaj plan sa strožim POC-om (url-shortener, Postgres, Bicep, Helm, superpowers). Za početak ostaje TodoApi.
- POC dokumenti premešteni u zaseban folder `url-shortener-aks`, za kasniji poseban repo.
- Iz POC-a preuzeta pravila: budget alert pre prvog Azure resursa, Azure resurse pravi čovek, bez taga `latest`, non-root kontejner, obavezni `resources` i probe.
- Napisani `k8s/namespace.yaml`, `k8s/deployment.yaml` i `k8s/service.yaml`. Provereni probnim pokretanjem na serveru (dry run), još nisu primenjeni.

### 2026-12-21

- Pregledani aplikacija, Dockerfile i alati. Lokalni klaster radi na verziji 1.36.1.
- Napravljen javni repo i prvi commit.
- Napravljeni ovaj fajl i osnove Kubernetesa.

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

# Plan: faza 4 (AKS) i faza 5 (automatizacija)

## Zašto ovaj plan

Faze 1–3 su završene. Cilj je da TodoApi radi na AKS-u, sa javnim pristupom i najmanjim potrebnim pravima, a zatim da Azure Pipelines radi build, test, push i deploy aplikacije HealthApi bez sačuvane lozinke.

[AKS vežba](AKS_vezba.md) pokriva samo osnovnu vežbu (koraci 1–12). Za Gateway API i RBAC uputstva još ne postoje. Faza 5 se radi u projektu `TestDevOps_2026` (Azure DevOps).

**Tvoje odluke:** tri sesije sa klasterom, Entra ID + Azure RBAC. Od 2026-12-30 Azure DevOps zamenjuje GitHub Actions, a otpadaju xUnit projekat za TodoApi i `AKS_ENABLED`.

**Ko šta radi:** agent piše fajlove, radi dry run i proverava stanje komandama koje samo čitaju. Ti pokrećeš `az` komande koje nešto menjaju, `kubectl apply`/`delete`, commit i push (ili ih izričito tražiš od agenta).

## Zatečeno stanje (provereno 2026-12-29)

| Provera | Rezultat |
| --- | --- |
| `kubectl` kontekst | `docker-desktop` |
| Image `todoapi:v2` i `k8s/todoapi.secret.yaml` | Postoje lokalno |
| Kubernetes 1.36.6 u West Europe | Dostupan |
| Azure CLI | 2.94.1 (za Gateway API treba bar 2.86.0) |
| Provider `ContainerRegistry` | Registrovan |
| Provider-i `ContainerService`, `Compute`, `Network` | **Nisu registrovani** |
| Kvota | **Nepoznata**: upit ne vraća ništa, verovatno zato što `Compute` nije registrovan |
| `kubelogin` | **Nije instaliran**, treba za sesiju 2 |
| Druge postojeće resource group-e | Nisu deo ove vežbe i ne diramo ih |

## Tok

| Deo | Sadržaj | Klaster | Procena |
| --- | --- | --- | --- |
| A | Priprema: provider-i, kvota, ACR | Ne | ACR 0,17 USD dnevno |
| B | **Sesija 1:** osnovna vežba | Da | oko 1,35 USD za 3 sata |
| C | Pisanje uputstva za sesiju 2 | Ne | – |
| D | **Sesija 2:** Gateway API i RBAC | Da | oko 1,35 USD + druga javna IP adresa |
| E | Manifesti, `aks-conn`, stage Deploy, metrika | Ne | – |
| F | **Sesija 3:** deploy iz Azure Pipelines i Application Insights | Da | oko 1,35 USD + telemetrija |
| G | README i konačno brisanje | Ne | – |

Ukupno oko 4–5 USD za klastere, plus ACR po danu. Budžet od 10 USD samo šalje email i ne zaustavlja potrošnju. Ako je između delova pauza duža od nekoliko dana, briše se i ACR.

### A. Priprema (koraci 1–4)

1. Registruješ provider-e i sačekaš `Registered`.
2. Proveravamo kvotu. **Uslov za nastavak:** oba limita su bar 8 vCPU. Ako nisu, stajemo i biramo drugu veličinu ili tražiš veću kvotu.
3. Praviš ACR i šalješ `todoapi:v2`.

### B. Sesija 1 (koraci 5–12)

1. Klaster, `get-credentials`, provera ACR-a.
2. Deploy, `/health` preko `port-forward`, skaliranje 2 → 4 → 2.
3. Brisanje istog dana. Agent potvrđuje da nema `rg-aks-vezbe`, `MC_` grupe ni klastera. ACR ostaje.

Posle svakog koraka šalješ izlaz, a agent ga tumači pre sledećeg.

### C. Uputstvo za sesiju 2

- `k8s/aks/gateway.yaml`: `Gateway` (klasa `approuting-istio`) i `HTTPRoute` ka Service-u `todoapi`, port 80. Ide u podfolder jer lokalni klaster nema te tipove, pa bi `kubectl apply -f k8s/` padao.
- `docs/AKS_gateway_rbac.md`: komande, očekivani izlazi i čišćenje, sa ponovo proverenim cenama i izvorima.
- Ti instaliraš `kubelogin`; komandu proverava agent.

### D. Sesija 2: Gateway API i RBAC

1. Klaster kao u sesiji 1, uz `--enable-gateway-api --enable-app-routing-istio`, pa deploy.
2. Primena Gateway-a i poziv `/health` preko javne IP adrese. Samo HTTP, bez domena i sertifikata, sa probnim podacima.
3. Uključivanje Entra ID prijave i Azure RBAC-a na postojećem klasteru, pa novi `get-credentials`.
4. Ogled na namespace-u `training`:
   - `Azure Kubernetes Service RBAC Reader`: čitanje radi, a skaliranje je odbijeno.
   - `Azure Kubernetes Service RBAC Writer`: skaliranje radi, a drugi namespace je i dalje nedostupan.
5. Brisanje klastera i potvrda. Uloge se uklanjaju pre brisanja.

### E. Priprema faze 5, bez klastera

Radi se u projektu `TestDevOps_2026` (Azure DevOps), na aplikaciji HealthApi. Detalji su u [planu za Azure DevOps](https://dev.azure.com/gomilos/TestDevOps_2026/_git/TestDevOps_2026?path=/Plan5_Azure_DevOps_CICD.md), korak 11 (traži prijavu).

Već postoji: build, testovi, push u ACR preko konekcije `acr-conn` (OIDC, uloga `AcrPush`) i environment-i `dev` i `prod`.

- **Manifesti:** folder `k8s/` za HealthApi, po uzoru na ovaj repo, sa proverom na lokalnom klasteru.
- **Konekcija `aks-conn`:** Azure Resource Manager sa OIDC prijavom, scope samo grupa `rg-aks-vezbe`. Posle pravljenja se proverava koju ulogu je dobila.
- **Stage Deploy:** posle stage-a Docker, samo sa grane `main`, kroz environment `prod` sa odobrenjem. Tag image-a je `$(Build.BuildId)`.
- **Metrika:** bar jedna sopstvena metrika u HealthApi-ju, preko OpenTelemetry-ja. Uključuje se samo kad postoji connection string, koji ide u Secret.

### F. Sesija 3: deploy iz pipeline-a

1. Novi ACR, pa ponovo uloga `AcrPush` za `acr-conn`, jer je obrisana zajedno sa starim registry-jem.
2. Klaster `aks-healthapi` u `rg-aks-vezbe`, sa `--attach-acr`, i Application Insights resurs. Prethodno se registruju potrebni provider-i.
3. Ti ručno praviš Secret sa connection string-om na klasteru, da ne bude u repou ni u pipeline-u.
4. Run na `main`: Build, pa Docker (odobrenje na `dev`), pa Deploy (odobrenje na `prod`).
5. Mala izmena koda i novi run. Očekivano: na klasteru je image sa novim tagom.
6. Nekoliko zahteva i provera metrike u Application Insights-u.
7. Brisanje klastera i potvrda. Bez ACR-a i klastera run na `main` pada na stage-u Docker ili Deploy; to je očekivano.

### G. Završetak

- README sa dijagramom i objašnjenjem odluka.
- Brisanje `rg-acr-vezbe` (ACR) i konačna provera spiska grupa.

## Fajlovi

| Fajl | Izmena |
| --- | --- |
| `docs/AKS_vezba.md` | Napomena da je kvota prazna dok `Compute` nije registrovan, i ispravke iz sesije 1 |
| `docs/AKS_gateway_rbac.md`, `k8s/aks/gateway.yaml` | Novi |
| `k8s/deployment.yaml` | `topologySpreadConstraints`, pre sesije 2 |
| Projekat `TestDevOps_2026`: `k8s/`, `azure-pipelines.yml`, kod HealthApi-ja | Manifesti, stage Deploy i telemetrija |
| `Steps TODO.md`, `CHANGES.md`, `docs/Kubernetes_osnove.md`, `README.md`, `AGENTS.md` | Napredak, odluke i novi pojmovi |

U `Steps TODO.md` novi koraci se dodaju na dno liste „Sledeći korak“, a stari ostaju.

## Proveriti pre pisanja uputstava

Iz dokumentacije (`microsoft-learn`, `context7`), ne iz sećanja:

- cena druge javne IP adrese i Application Insights-a
- tačna sintaksa za ulogu na nivou namespace-a
- verzija i ulazi taska `KubernetesManifest` i najmanja uloga za `aks-conn`
- izbor paketa: `Azure.Monitor.OpenTelemetry.AspNetCore` ili noviji `Microsoft.OpenTelemetry`

## Provera

- **Lokalno:** `docker build`, `/health` iz kontejnera i `kubectl apply --dry-run=server -f k8s/`. Gateway manifest se proverava kroz dry run tek na AKS-u.
- **Sesija 1:** oba poda `1/1` sa image-om iz ACR-a, a `/health` vraća `v2`.
- **Sesija 2:** `/health` radi preko javne IP adrese; `Reader` ne može da skalira, `Writer` može samo u `training`.
- **Sesija 3:** run na `main`, posle odobrenja na `prod`, menja verziju na klasteru, a metrika se vidi.
- **Posle svake sesije:** `az group list` i `az aks list` potvrđuju brisanje, a kontekst je opet `docker-desktop`.

## Prvi korak

Plan i odluke su upisani u [Steps TODO.md](../Steps%20TODO.md), a korak 3 u [AKS vežbi](AKS_vezba.md) je dopunjen (2026-12-29). Na redu su koraci 1–3 iz AKS vežbe, koje pokreće korisnik (besplatno).

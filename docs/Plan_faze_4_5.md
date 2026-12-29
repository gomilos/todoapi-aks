# Plan: faza 4 (AKS) i faza 5 (automatizacija)

## Zašto ovaj plan

Faze 1–3 su završene. Cilj je da TodoApi radi na AKS-u, sa javnim pristupom i najmanjim potrebnim pravima, a zatim da GitHub Actions radi build, test, push i deploy bez sačuvane lozinke.

[AKS vežba](AKS_vezba.md) pokriva samo osnovnu vežbu (koraci 1–12). Za Gateway API, RBAC i celu fazu 5 uputstva još ne postoje.

**Tvoje odluke:** tri sesije sa klasterom, Entra ID + Azure RBAC, mali xUnit projekat, automatski deploy sa grane `main`.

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
| E | Testovi, CI, metrika, OIDC | Ne | – |
| F | **Sesija 3:** automatski deploy i Application Insights | Da | oko 1,35 USD + telemetrija |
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

- **Testovi:** `tests/TodoApi.Tests` (xUnit, `WebApplicationFactory`) za `/health`, CRUD i 404. `Program` je već `public partial`.
- **Verzija:** `/health` sada ima upisano `v2`. Verzija će dolaziti iz build argumenta u `Dockerfile`-u, da odgovara tagu iz pipeline-a (git SHA, nikad `latest`).
- **Metrika:** OpenTelemetry i brojač napravljenih todo stavki. Uključuje se samo kad postoji connection string, pa aplikacija lokalno radi kao i do sada. Connection string ide u Secret, uz `optional: true` u Deployment-u.
- **Workflow** `.github/workflows/ci-cd.yml`:
  - `build-test` na svaki push i PR
  - `push` i `deploy` samo na push u `main`
  - `deploy` menja image u manifestu kao korak 8 iz uputstva i čeka `rollout status`
- **Prekidač:** promenljiva repoa `AKS_ENABLED`. Kad je `true`, svaki push na `main` radi deploy. Kad klaster ne postoji, `push` i `deploy` se preskaču umesto da padaju.
- **OIDC:** user-assigned managed identity u `rg-acr-vezbe`, sa poverenjem samo za ovaj repo i granu `main`. Dobija `AcrPush` na ACR-u.
- **Uputstvo:** `docs/GitHub_Actions_AKS.md`.

### F. Sesija 3: automatski deploy

1. Klaster sa Entra ID-em i Azure RBAC-om i Application Insights resurs, u `rg-aks-vezbe`. Prethodno se registruju potrebni provider-i.
2. Identitet pipeline-a dobija `Azure Kubernetes Service Cluster User Role` na klasteru i `RBAC Writer` samo na `training`.
3. Ti jednom ručno primenjuješ namespace i Secret-e. Pipeline nema prava na nivou klastera i ne vidi tajne iz tvojih lokalnih fajlova.
4. `AKS_ENABLED=true`, pa mala izmena i push na `main`. Očekivano: `/health` vraća SHA tog commit-a.
5. Nekoliko POST zahteva i provera metrike u Application Insights-u.
6. `AKS_ENABLED=false`, pa brisanje i potvrda.

### G. Završetak

- README sa dijagramom i objašnjenjem odluka.
- Brisanje `rg-acr-vezbe` (ACR i identitet) i konačna provera spiska grupa.

## Fajlovi

| Fajl | Izmena |
| --- | --- |
| `docs/AKS_vezba.md` | Napomena da je kvota prazna dok `Compute` nije registrovan, i ispravke iz sesije 1 |
| `docs/AKS_gateway_rbac.md`, `docs/GitHub_Actions_AKS.md`, `k8s/aks/gateway.yaml` | Novi |
| `tests/TodoApi.Tests/`, `.github/workflows/ci-cd.yml` | Novi |
| `src/TodoApi/Program.cs`, `TodoApi.csproj`, `Dockerfile`, `k8s/deployment.yaml` | Verzija i telemetrija |
| `Steps TODO.md`, `CHANGES.md`, `docs/Kubernetes_osnove.md`, `README.md`, `AGENTS.md` | Napredak, odluke, novi pojmovi i komande za testove |

U `Steps TODO.md` novi koraci se dodaju na dno liste „Sledeći korak“, a stari ostaju.

## Proveriti pre pisanja uputstava

Iz dokumentacije (`microsoft-learn`, `context7`), ne iz sećanja:

- cena druge javne IP adrese i Application Insights-a
- tačna sintaksa za ulogu na nivou namespace-a
- format OIDC `subject`-a i verzije GitHub akcija
- izbor paketa: `Azure.Monitor.OpenTelemetry.AspNetCore` ili noviji `Microsoft.OpenTelemetry`

## Provera

- **Lokalno:** `dotnet test`, `docker build`, `/health` iz kontejnera i `kubectl apply --dry-run=server -f k8s/`. Gateway manifest se proverava kroz dry run tek na AKS-u.
- **Sesija 1:** oba poda `1/1` sa image-om iz ACR-a, a `/health` vraća `v2`.
- **Sesija 2:** `/health` radi preko javne IP adrese; `Reader` ne može da skalira, `Writer` može samo u `training`.
- **Sesija 3:** push na `main` sam menja verziju na klasteru, a metrika se vidi.
- **Posle svake sesije:** `az group list` i `az aks list` potvrđuju brisanje, a kontekst je opet `docker-desktop`.

## Prvi korak

Plan i odluke su upisani u [Steps TODO.md](../Steps%20TODO.md), a korak 3 u [AKS vežbi](AKS_vezba.md) je dopunjen (2026-12-29). Na redu su koraci 1–3 iz AKS vežbe, koje pokreće korisnik (besplatno).

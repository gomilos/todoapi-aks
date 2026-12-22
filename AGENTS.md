# AGENTS.md

## Projekat

Projekat za učenje Dockera, Kubernetesa, ACR-a i AKS-a. TodoApi (.NET 11 minimal API, podaci u memoriji) je sredstvo, ne cilj: aplikacija ne raste dok se ne završe faze iz `Steps TODO.md`. Repo je javan (`gomilos/todoapi-aks`).

## Komande

- Build: `dotnet build src/TodoApi/TodoApi.csproj`. Testova još nema.
- Image: `docker build -t todoapi:<tag> .`, tag nikad `latest`.
- Klaster: Docker Desktop Kubernetes, kontekst `docker-desktop`, namespace `training`.
- Provera manifesta bez kreiranja: `kubectl apply --dry-run=server -f k8s/`. Za resurse u namespace-u koji još ne postoji, prvo `kubectl create namespace training --dry-run=server`.
- Pristup aplikaciji: `kubectl port-forward svc/todoapi 8080:80 -n training`.
- Shell je PowerShell 5.1: `curl.exe` umesto `curl`, a JSON se šalje sa `Invoke-RestMethod`.

## Zamke (samo ono što se ne vidi iz repoa)

- Docker Desktop klaster vidi lokalne image-e, pa registry lokalno ne treba. Na AKS-u treba ACR i AcrPull uloga.
- Novi image sa istim tagom se ne povlači ponovo (`IfNotPresent`). Za novu verziju koristi novi tag.
- Svaki pod ima svoju listu todo stavki, a restart poda je briše. To je namerna lekcija, ne bag.
- `port-forward` se vezuje za jedan pod i ne pokazuje raspodelu saobraćaja.
- Pre `apply` i `delete` proveri `kubectl config current-context`. Kad postoji AKS, ista komanda može da ode na pogrešan klaster.

## Način rada

- Korisnik uči kucajući komande. Agent piše fajlove i proverava ih kroz dry run, a `kubectl apply`, `delete` i `rollout` pokreće korisnik.
- Uz svaki novi manifest ili komandu kratko objasni šta radi i zašto.
- Ako nisi siguran, pitaj, nemoj da nagađaš.
- Za grešku na klasteru traži izlaz `kubectl describe pod` (Events) i `kubectl logs`, pa tek onda predlaži izmenu.
- Piši kao okolni fajlovi: komentari u manifestima su na srpskom, bez dijakritika.

## Praćenje

- Posle svakog koraka ažuriraj `Steps TODO.md`: štikliraj stavku, a odluku sa razlogom upiši u tabelu odluka.
- Svaku izmenu upiši u `CHANGES.md`, u tabelu za taj datum (najnovije na vrh): šta je urađeno i zašto. Ako razlog nije poznat, pitaj.
- Novi pojam ili komanda ide u `docs/Kubernetes_osnove.md`.

## Dokumentacija (MCP)

Serveri su podešeni u `.mcp.json`.

- Za Azure (ACR, AKS, Entra ID, managed identity, Application Insights) i .NET koristi `microsoft-learn` (`microsoft_docs_search`, pa `microsoft_docs_fetch`; za primere `microsoft_code_sample_search`).
- Za Docker, Kubernetes, kubectl, Kustomize, Helm i GitHub Actions koristi `context7` (`resolve-library-id`, pa `query-docs`). Ključ se čita iz promenljive okruženja `CONTEXT7_API_KEY`, prema šablonu `.env.example`.
- Ne piši API, sintaksu, verzije ni cene iz sećanja. Proveren izvor navedi u odgovoru.
- Nema potvrde u izvorima: napiši „nisam našao potvrdu“ i pitaj.
- Server ne radi: reci koji i šta nije provereno, pa nastavi bez njega.

## Granice

- Ne pokreći `az` komande koje prave, menjaju ili brišu Azure resurse. Nalog je pay-as-you-go: pripremi komandu, a pokreće je korisnik. Komande koje samo čitaju su dozvoljene.
- Pre prvog Azure resursa mora postojati budget alert. Svaka Azure sesija se završava brisanjem resursa.
- Nema tajni u repou. Secret u YAML-u je base64, ne enkripcija; pravi Secret ide u `*.secret.yaml` ili `*.local.yaml`, koji su u `.gitignore`.
- Ne diraj (ne čitaj, ne listaj, ne kopiraj, ne menjaj) profile browsera, `.ssh`, privatne ključeve (`*.pem`, `*.key`, `*.pfx`, `id_*`), `.env` i foldere sa kredencijalima (`.azure`, `.aws`, `.kube`, `.docker/config.json`, Windows Credentials i slično). Važi za svaki alat, shell komandu i skriptu. Ako zadatak to traži, stani i reci korisniku.
- `kubectl`, `az`, `docker` i `git` smeju sami da koriste svoje kredencijale, ali ne ispisuj tajne (npr. `kubectl config view --raw`, `az account get-access-token`).
- Ista ograničenja važe za svaki skill i subagent u projektu; skill ne sme da ih ublaži. Za Claude Code ih sprovodi i `permissions.deny` u `.claude/settings.json`.
- Repo je javan: bez ličnih podataka. Commitovi koriste GitHub noreply email.
- Commit i push samo na zahtev korisnika, bez reda `Co-Authored-By`.

# Dnevnik izmena

Šta je urađeno i zašto. Najnoviji datum i najnoviji unos idu na vrh.
Plan po fazama i tabela odluka su u fajlu [Steps TODO.md](Steps%20TODO.md).

Ako je nešto zapelo ili smo nešto naučili, ispod tabele za taj dan ide red **Zapelo:** ili **Naučeno:**.

## 2026-12-30

| Šta | Zašto |
| --- | --- |
| Faza 5 u `Steps TODO.md` i delovi E, F i G u `docs/Plan_faze_4_5.md` usklađeni sa Azure DevOps-om; izbačeni GitHub Actions workflow, `AKS_ENABLED` i xUnit projekat za TodoApi | Azure DevOps zamenjuje GitHub Actions, a HealthApi već ima pipeline sa testovima |
| U `Steps TODO.md`, faza 5, dodati linkovi ka projektu `TestDevOps_2026` (Azure DevOps) i fajlu `Plan5_Azure_DevOps_CICD.md`; upisana odluka | Faza 5 se radi tamo, jer već postoji gotov CI/CD pipeline |

## 2026-12-29

| Šta | Zašto |
| --- | --- |
| Obrisan ACR sa grupom `rg-acr-vezbe` (korisnik); u `docs/AKS_vezba.md` upisano šta ponoviti pre sesije 2 | Da se ne naplaćuje između sesija; image postoji lokalno, pa se novi ACR brzo popuni |
| Završena sesija 1: `kubectl` vraćen na `docker-desktop`, podaci o AKS klasteru uklonjeni iz `kubeconfig`-a (korisnik); izlaz dodat u korak 12 | Da sledeće komande ne idu na klaster koji više ne postoji |
| Obrisani klaster `aks-todoapi`, `rg-aks-vezbe` i `MC_` grupa, uklonjena uloga `AcrPull` (korisnik); provereno komandama koje samo čitaju. ACR ostaje | Klaster se naplaćuje po satu; ACR treba za sesije 2 i 3 |
| U `docs/AKS_vezba.md`, koraci 11 i 12, dodate tabele komandi, tri slike i objašnjenje odakle grupa `NetworkWatcherRG` | Da se zna šta je normalno tokom brisanja i šta ostaje posle njega |
| U `docs/AKS_vezba.md` dodate slike za Events, YAML i Secret sa objašnjenjima; vrednost Secret-a je zaklonjena | Da se vidi istorija promena, šta Kubernetes dodaje manifestu i da base64 nije enkripcija |
| TodoApi skaliran sa 2 na 4 poda i nazad na 2 (korisnik); u korak 10 dodati izlazi, slika i objašnjenja | Proba skaliranja; pokazala je da su svi podovi na istom nodu, pa replike same ne štite od pada noda |
| U `docs/AKS_vezba.md`, korak 9, dodat deo o odnosu Deployment, ReplicaSet i podova, sa tri slike iz portala | Da se pre skaliranja vidi ko održava broj podova i odakle oznaka u njihovim imenima |
| U `docs/AKS_vezba.md` dodata tabela gde se u portalu vide podovi i nodovi, šest slika i objašnjenje resursa u `MC_` grupi; u korak 10 dodat `rollout status` | Da se isto stanje prepozna i u portalu i u terminalu; `rollout status` čeka da novi podovi budu spremni |
| U `docs/AKS_vezba.md`, korak 9, objašnjeno šta znači `--context` | Sa dva klastera ista komanda može da ode na pogrešan |
| `/health` vraća `v2` (korisnik); u korak 9 dodato kako se dokazuje da je odgovorio AKS, a ne lokalni klaster | TodoApi radi na oba klastera i vraća isti odgovor na istoj adresi |
| U `docs/AKS_vezba.md` dodat deo „Šta imamo posle koraka 8“, sa slikama Namespaces i Workloads i objašnjenjima | Da se razlikuje šta je naše, a šta je AKS sam postavio |
| TodoApi pokrenut na AKS-u, dva poda `1/1` (korisnik) | Korak 8: provera da isti manifesti rade i van lokalnog klastera, sa image-om iz ACR-a |
| U `docs/AKS_vezba.md`, korak 5, dodata slika Resource visualizer-a sa objašnjenjem resursa | Da se vidi šta je Azure sam napravio uz klaster i čemu služi javna IP adresa |
| U `docs/AKS_vezba.md`, korak 5, dodato objašnjenje kako se dodeljuje uloga `AcrPull`, sa tri slike iz portala (IAM na registry-ju i na klasteru) | Dodela je skrivena u opciji `--attach-acr`, pa se nije videlo ko dobija ulogu i kada |
| `kubectl` povezan na AKS, oba noda `Ready` (korisnik); u korak 7 upisana greška `Permission denied` i zamenska provera uloge `AcrPull` | `az aks check-acr` na Windows-u pada zbog privremenog fajla, pre provere ACR-a |
| U `docs/AKS_vezba.md`, koraci 6 i 7, dodate tabele sa objašnjenjem svake komande | Da se zna šta komanda menja i kakav izlaz se očekuje |
| U `docs/AKS_vezba.md`, korak 5, dodato pet slika iz Azure portala (`docs/images/aks-*.png`) sa objašnjenjima i tabela „Šta kaže izlaz“; lični podaci su zaklonjeni | Da se vidi kako izgleda napravljen klaster i koja polja u dugačkom JSON-u su važna; repo je javan |
| Napravljen AKS klaster `aks-todoapi` (2 noda, 1.36.6, free tier) u `rg-aks-vezbe`, korak 5 (korisnik); uloga `AcrPull` na ACR-u potvrđena | Sesija 1 iz plana; klaster se naplaćuje po satu i briše se istog dana |
| U `docs/AKS_vezba.md`, korak 4, dodate dve slike iz Azure portala (`docs/images/acr-*.png`) | Da se vidi kako izgleda uspešan rezultat i gde se u portalu proverava |
| Napravljen novi ACR (Basic) u `rg-acr-vezbe` i u njega poslat `todoapi:v2` (korisnik); od danas se naplaćuje | AKS ne vidi lokalne image-e, pa mora da ih povuče iz registry-ja |
| U `docs/AKS_vezba.md`, korak 4, dodati cilj, dijagram i tabela sa objašnjenjem svake komande | Iz samih komandi se nije videlo zašto image mora u ACR i čemu služi `docker tag` |
| Registrovani provider-i za AKS i potvrđena kvota od bar 8 slobodnih vCPU-a u West Europe, preko skripte `aks-priprema.ps1` (korisnik) | Uslov za pravljenje klastera sa dva noda od po 4 vCPU |
| Dodata skripta `scripts/aks-priprema.ps1` za korake 1–3 iz AKS vežbe, i uputstvo sa tabelom atributa i napomenama u `docs/AKS_vezba.md` | Priprema se ponavlja pre svake sesije; skripta sama čeka registraciju i proverava kvotu, a ne pravi resurse |
| Dodat `docs/Plan_faze_4_5.md` sa celim planom, i linkovi u `Steps TODO.md`, `docs/AKS_vezba.md` i `docs/Kubernetes_osnove.md` | Da ceo plan bude u repou, a u `Steps TODO.md` samo pregled |
| U `Steps TODO.md` dodat plan za faze 4 i 5 u tri sesije sa klasterom i četiri odluke (sesije, RBAC, testovi, automatski deploy) | Da se pre prvog troška zna redosled i šta se radi dok klaster postoji |
| U `docs/AKS_vezba.md`, korak 3, objašnjeno šta uraditi kad je izlaz za kvotu prazan | Provera je vratila prazan izlaz dok `Microsoft.Compute` nije registrovan |

## 2026-12-28

| Šta | Zašto |
| --- | --- |
| U `docs/Kubernetes_osnove.md` dodata tabela: tip pretplate, pricing plan (SKU) i savings plan, sa komandom za proveru plana registry-ja | Da se plan Basic za ACR ne meša sa planom Azure naloga; na nalogu ne treba ništa menjati |
| Dodat `docs/AKS_vezba.md` sa komandama od pripreme do brisanja klastera, i link u `docs/Kubernetes_osnove.md`; vežba još nije urađena | Da korisnik sam pokreće proverene komande i da zna cenu pre pravljenja klastera |
| U `docs/Kubernetes_osnove.md` dodata cena Load Balancer-a i primer sa `D4als_v6` | AKS pravi Load Balancer i bez javnog Service-a, pa ulazi u trošak |
| Upisano da su ACR i `rg-acr-vezbe` obrisani posle faze 3; AKS vežba zato počinje pravljenjem novog ACR-a | Provereno u Azure activity log-u; registry se naplaćuje dok postoji, a uputstvo mora da odgovara stvarnom stanju |
| Faza 3 (ACR) označena kao završena; upisano da je rađena u projektu `TestDevOps_2026` (Azure DevOps): registry Basic, konekcija `acr-conn` sa ulogom `AcrPush`, image `healthapi` | Da se zna gde je ACR deo rađen, jer u ovom repou nema njegovog pipeline-a |
| U `docs/Kubernetes_osnove.md` dodat odeljak o tome šta se naplaćuje za ACR i AKS, sa cenama za West Europe | Da se pre pravljenja resursa zna šta košta i kako se naplata zaustavlja |
| Proveren budžet `vezbe-budjet` (10 USD mesečno, upozorenja na 50% stvarnog i 100% predviđenog troška) i štikliran u `Steps TODO.md` | Budget alert je uslov za prvi Azure resurs; ranije nije nađen jer je na nivou billing account-a, a ne pretplate |
| U `Steps TODO.md`, uz fazu 3, dodat pregled gde je šta za ACR i AKS, uključujući projekat `TestDevOps_2026`, i napomena da budžet već postoji | Da se zna gde je koji deo rađen, jer je podeljen na dva projekta |
| Dodat `docs/Azure_RBAC.md` sa dijagramima za role assignment i service principal, razlikom između control plane i data plane uloga i linkom ka kursu „Azure IAM: Core Concepts“, i link u `docs/Kubernetes_osnove.md` | Da bude jasno ko, šta i gde sme pre dodele uloga `AcrPush` i `AcrPull` |

## 2026-12-27

| Šta | Zašto |
| --- | --- |
| U `Steps TODO.md`, uz fazu 4, dodati redosled AKS koraka i GitHub repo kursa „Kubernetes for Software Development: Moving to the Cloud“ (autor Travis Thomsen), sa razlikama u odnosu na naš plan | Da se kurs koristi kao vodič, a da se zastarele komande ne kopiraju doslovno |
| U `docs/Storage.md` dodat primer sa kursa (MongoDB, Secret, PVC, StatefulSet), prilagođen našem klasteru, i plan u `Steps TODO.md`; vežba još nije urađena | Da se vidi baza čiji podaci prežive brisanje poda; folder sa Windows-a zamenjen je PVC-om jer ga MongoDB image tamo ne podržava |
| Dodat `docs/Storage.md` (tipovi volume-a sa slajda kursa, PVC/PV/StorageClass i vežba), link u `docs/Kubernetes_osnove.md` i plan u `Steps TODO.md`; vežba još nije urađena | Da objašnjenje i koraci budu spremni kad krenemo sa vežbom o tome koliko podaci traju |
| Link ka kursu „Deploying Your Code“ dodat i u `Steps TODO.md` i u izvore u `docs/Kubernetes_osnove.md` | Da se kurs otvori direktno iz plana i iz osnova |
| Dodat `docs/Deployment_opcije.md` (slajdovi kursa kao tekst i dijagrami, link ka kursu), link u `docs/Kubernetes_osnove.md` i plan vežbi u `Steps TODO.md`; vežbe još nisu urađene | Da rolling update, canary i blue-green budu objašnjeni na našem primeru i da uđu među sledeće korake |

## 2026-12-26

| Šta | Zašto |
| --- | --- |
| Provereni Azure prijava i cena ACR-a (Basic, West Europe: 0,1666 USD dnevno, 10 GiB uključeno); budžet nije nađen, pa je budget alert dodat kao korak u `Steps TODO.md` | Da se troškovi znaju i prate pre prvog Azure resursa |
| Lokalna vežba sa Ingress-om zamenjena Gateway API-jem u fazi 4; u `docs/Kubernetes_osnove.md` dodat odeljak o oba | Ingress API se više ne razvija, Ingress NGINX je povučen, a AKS prelazi na Gateway API |
| U `docs/Kubernetes_osnove.md` dodat zaključak iz ogleda sa Service-om bez endpointa | Da rezultat i redosled provere ostanu uz objašnjenje greške |
| Popravka: `app: todoapi` vraćen u selector u `k8s/service.yaml` i primenjen; obe IP adrese su se vratile, a `87v9t` i `prw7t` su ostali isti | Potvrđeno da izmena Service-a ne pokreće rollout i ne dira podove |
| Ogled: u Service primenjen pogrešan selector `app: todo-api`; EndpointSlice je ostao bez adresa, `port-forward` preko Service-a nije radio, a direktno do poda jeste | Potvrđeno da Service nalazi podove samo po labelama i da aplikacija može da radi iako je Service ne vidi |
| U `Steps TODO.md` dodato uputstvo za namerni Service bez endpointa, a u `docs/Kubernetes_osnove.md` odeljak o toj grešci; ogled još nije urađen | Da se vežba greška koju `apply` ne prijavljuje i vidi da Service nalazi podove samo po labelama |
| Popravka: `todoapi:v2` vraćen u `k8s/deployment.yaml` i primenjen; neispravan pod je nestao, a `87v9t` i `prw7t` su ostali isti | Potvrđeno da popravka kroz fajl vraća stari ReplicaSet bez zamene podova koji rade |
| Ogled: objavljen nepostojeći `todoapi:v9`; novi pod je u `ImagePullBackOff`, a oba stara rade i `/health` vraća `v2`. | Potvrđeno da neuspeo rollout ne obara aplikaciju i da je uzrok u Events, a ne u logovima |
| U `docs/Kubernetes_osnove.md` dodat odeljak o `--dry-run` i `kubectl diff`, sa primerima isprobanim na lokalnom klasteru | Da bude jasno šta proba hvata, a šta se vidi tek kad pod krene |
| U `docs/Kubernetes_osnove.md` dopunjen ImagePullBackOff i dodat odeljak o `imagePullPolicy`, prema zvaničnoj dokumentaciji | Da bude jasno kad Kubernetes povlači image, a kad koristi lokalni |
| U `Steps TODO.md` dodato uputstvo za namerni ImagePullBackOff, a u `docs/Kubernetes_osnove.md` odeljak o toj grešci; ogled još nije urađen | Da se na bezbednom primeru vežba traženje uzroka i vidi da neuspeo rollout ne obara stare podove |

**Zapelo:** `kubectl diff` u PowerShell-u javlja `failed to run "diff"`, jer Windows nema taj program. Radi kad se u `PATH` doda `diff.exe` iz Gita.

**Naučeno:** poruka `pull access denied ... repository does not exist or may require 'docker login'` ne razlikuje pogrešno ime od nedostatka prava. Prvo se proverava ime i tag, pa tek onda prijava na registry.

**Naučeno:** pogrešan selector ne prijavljuju ni `apply` ni Events. Nalazi se poređenjem reda `Selector` u `describe svc` sa labelama podova.

## 2026-12-25

| Šta | Zašto |
| --- | --- |
| Ogled: napravljen image `todoapi:v2` i objavljen, `kubectl rollout undo` vratio `v1`, a `kubectl apply` ponovo objavio `v2`; na kraju oba poda rade na `v2` i `/health` vraća `version: v2` | Potvrđeno da rollback menja klaster, a ne fajl, i da sledeći `apply` vraća verziju iz fajla |
| U `docs/Kubernetes_osnove.md` dodato objašnjenje zašto rollback menja klaster, a ne fajl | Da bude jasno zašto sledeći `apply` posle rollback-a može da vrati verziju sa bagom |
| `/health` vraća i `version: v2`, a `k8s/deployment.yaml` koristi `todoapi:v2` | Pozdrav dolazi iz ConfigMap-a, pa je potrebna izmena po kojoj se vidi koji image odgovara |
| U `Steps TODO.md` dodato uputstvo za rollout i rollback, a u `docs/Kubernetes_osnove.md` odeljak o tome | Da bude jasno da rollback menja klaster, a ne fajl |
| U `docs/Kubernetes_osnove.md` dodate komande za Secret: pravljenje iz šablona, provera `.gitignore`-a, pregled i čitanje vrednosti | Da vežba može da se ponovi i da se vidi koje komande ispisuju tajnu |
| Secret `todoapi-secret` primenjen na lokalni klaster; oba nova poda su `1/1` i imaju `DEMO_API_KEY`, a git ignoriše lokalni fajl | Potvrđeno da pod dobija osetljivo podešavanje koje nije u repou |
| Napisan šablon `k8s/secret.yaml.example`, a `DEMO_API_KEY` povezan u `k8s/deployment.yaml` preko `secretKeyRef` | Da se vidi kako pod dobija osetljivo podešavanje, a da vrednost ne uđe u javni repo |
| U `Steps TODO.md` dodato uputstvo za Secret, a u `docs/Kubernetes_osnove.md` odeljak o Secret-u | Da bude jasno zašto base64 nije enkripcija i zašto Secret mora da postoji pre podova |
| `APP_GREETING` u `k8s/configmap.yaml` vraćen na `Pozdrav iz ConfigMap-a` | Vraćanje na početno stanje posle ogleda |
| U `docs/Kubernetes_osnove.md` dodat odeljak o `kubectl rollout status` | Da bude jasno šta znače poruke tokom zamene podova i zašto se čeka kraj rollout-a pre sledeće komande |
| Ogled: posle izmene samog ConfigMap-a podovi `hvv7x` i `sgbrk` zadržali su stari pozdrav; posle `kubectl rollout restart` novi podovi vraćaju `Pozdrav iz ConfigMap-a New`, i kroz `curl.exe` | Potvrđeno da se env varijable čitaju samo pri startu kontejnera |
| ConfigMap `todoapi-config` primenjen na lokalni klaster; Deployment je postepeno zamenio oba poda | Pozdrav sada dolazi iz podešavanja, a image je i dalje `todoapi:v1` |
| U `Steps TODO.md` dodato uputstvo za ogled sa ConfigMap-om | Da se vidi da izmena samog ConfigMap-a ne menja podove koji već rade dok se ne zamene |
| `k8s/b3.+.yaml` vraćen na ime `k8s/deployment.yaml`; sadržaj nije menjan | Fajl je slučajno preimenovan, a komande i dokumentacija pominju `k8s/deployment.yaml` |
| U `docs/Kubernetes_osnove.md` dodate komande sa slajda kursa (`create --save-config`, `describe`, `apply`, `exec`, `edit`), prevedene na naše fajlove | Da komande iz kursa budu uz naše primere, sa razlikom između `create` i `apply` i upozorenjem da `edit` ne menja fajl |

**Naučeno:** image `todoapi:v1` ima `sh`, `bash` i `ps`, ali nema `curl` ni `wget`, pa se aplikacija ne može pozvati iz samog kontejnera.

**Naučeno:** izmena ConfigMap-a ne pokreće rollout. Podove menja tek izmena šablona poda ili `kubectl rollout restart`.

**Zapelo:** `docker build -t todoapi:v2` javlja `requires 1 argument` kad nedostaje tačka na kraju. Tačka je build context, odnosno trenutni folder.

**Naučeno:** rollback ponovo koristi stari ReplicaSet, a revizija dobija novi broj. Upozorenje o `last-applied-configuration` pri `rollout undo` nije greška, nego podsetnik da fajl i klaster više nisu isti.

## 2026-12-22

| Šta | Zašto |
| --- | --- |
| Napisan `k8s/configmap.yaml` i povezan u `k8s/deployment.yaml` preko `configMapKeyRef`; dry run prolazi, još nije primenjeno | Da se pozdrav menja bez novog build-a image-a |
| U `docs/Kubernetes_osnove.md` dodat odeljak o ConfigMap-u i komanda `kubectl rollout restart` | Da bude jasno zašto izmena samog ConfigMap-a ne menja podove koji već rade |
| U `docs/Kubernetes_osnove.md` dodato kako se port 80 Service-a prevodi u port 8080 kontejnera i komanda `kubectl describe svc` | Iz samih manifesta nije bilo jasno zašto su portovi različiti i šta ih povezuje |
| U `Steps TODO.md` zapisani koraci za ConfigMap (faza 2); manifesti još nisu pisani | Da se pre nastavka zna šta se radi, kojim redom i ko šta pokreće |
| Ogled: stavka dodata u jedan pod vidi se na `8081`, a drugi pod na `8082` vraća `[]`; faza 1 završena | Potvrđeno da svaki pod ima svoju memoriju, pa zajednički podaci moraju da budu van poda |
| U `docs/Kubernetes_osnove.md` dodat postupak za ogled sa dva poda i dve liste | Da ogled može da se ponovi i da bude jasno zašto podaci ne treba da ostanu u memoriji poda |
| U `docs/Kubernetes_osnove.md` dodata slika celog toka od `kubectl apply` do pokrenutog poda | Da se svi delovi klastera i otkaz node-a vide na jednom mestu; slika je isečena da u javni repo ne uđe tuđi profil |
| Ogled: obrisan pod `k47kn`, ReplicaSet je odmah napravio `ss82n`; `port-forward` tunel je pukao | Da se vidi da Deployment sam vraća broj podova, a da tunel ne prelazi na drugi pod |
| Aplikacija otvorena preko `kubectl port-forward svc/todoapi 8080:80`: `/`, `/health` i `/todos` odgovaraju, dodata prva stavka | Potvrđeno da Service nalazi podove i da API radi u klasteru |
| U odeljak o `port-forward` u `docs/Kubernetes_osnove.md` dodate komande za pozivanje aplikacije | Da provera kroz tunel bude na istom mestu kao i komanda koja ga otvara |
| U `docs/Kubernetes_osnove.md` dodato brisanje poda i Deployment-a | Da bude jasno zašto se obrisan pod vraća, pre ogleda sa brisanjem poda iz faze 1 |
| U `docs/Kubernetes_osnove.md` dodat odeljak o `port-forward`: pod ili Service i koji port ide uz koji cilj | Da bude jasno zašto koristimo `svc/todoapi 8080:80`, a u primerima se često vidi ime poda |
| Dodat alias `k` za `kubectl` u PowerShell profil (van repoa) i opisan u `docs/Kubernetes_osnove.md` | Kraće kucanje komandi |
| Prvi deploy na lokalni klaster: oba poda su `Running` i `1/1`, bez restarta | Potvrđeno da klaster vidi lokalni image `todoapi:v1` i da readiness proba prolazi |
| Zapisan postupak za prvi deploy (ispod tabele) | Da se zna šta se očekuje na svakom koraku i gde gledati ako zapne |
| Dnevnik premešten iz `Steps TODO.md` u ovaj fajl | Plan ostaje kratak, a uz svaku izmenu sada stoji i razlog |
| Slajdovi iz `docs/images/` dodati u repo | Odluka korisnika; dokumentacija i dalje koristi sopstvene Mermaid dijagrame |
| U `docs/Kubernetes_osnove.md` dodato od čega se sastoji klaster, šta radi koji deo i šta se desi posle `kubectl apply` | Da pre prvog deploy-a bude jasno koji deo šta radi, pa se greška lakše nađe |
| U `docs/Kubernetes_osnove.md` dodato kako Namespace, Deployment i Service rade zajedno | Da se vidi kako su povezani manifesti koje primenjujemo |
| Objašnjeno upozorenje „No CPU limit specified" | Editor ga stalno prikazuje, a CPU limit namerno nismo stavili |
| Agentima i skill-ovima zabranjen pristup profilima browsera, SSH-u, ključevima i kredencijalima (`AGENTS.md` i `.claude/settings.json`) | Repo je javan, pa tajne ne smeju da dospeju u njega |
| Napisani `k8s/namespace.yaml`, `k8s/deployment.yaml` i `k8s/service.yaml`; provereni kroz dry run, još nisu primenjeni | Potrebni su za prvi deploy; dry run hvata greške pre nego što se išta napravi |
| Iz POC-a preuzeta pravila: budget alert pre prvog Azure resursa, Azure resurse pravi čovek, bez taga `latest`, non-root kontejner, obavezni `resources` i probe | Nalog je pay-as-you-go, pa greška košta; ostala pravila čine deploy predvidljivijim i bezbednijim |
| POC dokumenti premešteni u zaseban folder `url-shortener-aks` | POC kasnije dobija poseban repo, a ovaj ostaje samo za TodoApi |
| Ovaj plan upoređen sa strožim POC-om (url-shortener, Postgres, Bicep, Helm, superpowers); za početak ostaje TodoApi | Jedna nova stvar u isto vreme: prvo Kubernetes i Azure, pa SDD proces i baza |

### Postupak za prvi deploy

1. Proveri kontekst. Mora da piše `docker-desktop`; ako piše nešto drugo, stani.

   ```powershell
   kubectl config current-context
   ```

2. Primeni namespace, pa ostalo. Namespace ide prvi jer ostali objekti ne mogu da nastanu dok on ne postoji.

   ```powershell
   kubectl apply -f k8s/namespace.yaml
   kubectl apply -f k8s/
   ```

   Druga komanda ponovo prolazi i kroz `namespace.yaml`, što ne smeta: `apply` menja samo razliku između željenog i postojećeg stanja. Očekivan izlaz:

   ```text
   namespace/training unchanged
   deployment.apps/todoapi created
   service/todoapi created
   ```

3. Prati podove dok oba ne budu `Running` i `1/1`. `Ctrl+C` prekida samo praćenje, podovi rade dalje.

   ```powershell
   kubectl get pods -n training -w
   ```

   Tipičan tok: `Pending` → `ContainerCreating` → `Running 0/1` → `Running 1/1`. Kod `0/1` kontejner radi, ali readiness proba na `/health` još nije prošla, pa mu Service ne šalje saobraćaj.

Ako zapne:

| Status | Verovatan uzrok |
| --- | --- |
| `ErrImagePull` ili `ImagePullBackOff` | Klaster ne vidi `todoapi:v1`; proveri sa `docker images todoapi` |
| `CreateContainerConfigError` | Često `runAsNonRoot`: image radi kao root ili korisnik nije naveden brojem |
| `CrashLoopBackOff` | Aplikacija pada pri startu ili je liveness proba stalno restartuje |
| `Running`, ali ostaje `0/1` | Readiness proba ne prolazi |

Detalji o grešci (Events su na dnu izlaza prve komande):

```powershell
kubectl describe pod -n training -l app=todoapi
kubectl logs -n training -l app=todoapi
```

## 2026-12-21

| Šta | Zašto |
| --- | --- |
| Napravljeni `Steps TODO.md` i `docs/Kubernetes_osnove.md` | Da se vidi dokle smo stigli i da pojmovi i komande budu na jednom mestu |
| Napravljen javni repo i prvi commit | Kod, manifesti i pipeline su zajedno, odvojeni od materijala sa kurseva |
| Pregledani aplikacija, Dockerfile i alati; lokalni klaster radi na verziji 1.36.1 | Da potvrdimo da je osnova ispravna pre rada sa Kubernetesom |

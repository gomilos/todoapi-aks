# Osnove Kubernetesa

Praktičan podsetnik uz projekat TodoApi. Dopunjuje se kako prolazimo faze.
Koraci su u fajlu [Steps TODO.md](../Steps%20TODO.md), a dnevnik u [CHANGES.md](../CHANGES.md).
Pristup Azure resursima (role assignment, service principal) objašnjen je u fajlu [Azure RBAC](Azure_RBAC.md).
Plan za AKS i automatizaciju je u fajlu [Plan za faze 4 i 5](Plan_faze_4_5.md).

## Glavna ideja

Kubernetesu ne govoriš *kako* da nešto uradi, nego *šta želiš da postoji*.
Napišeš u YAML-u „želim 2 kopije aplikacije“, a Kubernetes stalno poredi želju sa stvarnim stanjem i ispravlja razliku.
Zato se obrisan pod koji pripada Deployment-u sam zameni novim.

```mermaid
flowchart LR
    subgraph sada["Trenutno stanje"]
        a["Pod 1"]
    end
    subgraph zelja["Željeno stanje"]
        b["Pod 1"]
        c["Pod 2"]
    end
    sada -->|"Kubernetes pravi još jedan pod"| zelja
```

## Od čega se sastoji klaster

```mermaid
flowchart TB
    subgraph klaster["Klaster"]
        cp["Control plane<br/>odlučuje šta gde radi"]
        subgraph n1["Node 1"]
            subgraph p1["Pod"]
                k1["Kontejner"]
            end
            subgraph p2["Pod"]
                k2["Kontejner"]
            end
        end
        subgraph n2["Node 2"]
            subgraph p3["Pod"]
                k3["Kontejner"]
            end
        end
        cp --> n1
        cp --> n2
    end
```

- **Klaster** je celina: control plane i svi node-ovi.
- **Node** je fizička ili virtuelna mašina. Ako otkaže, Deployment pravi zamenske podove na drugom node-u, ako ga ima.
- **Pod** je omotač oko kontejnera. Kubernetes pokreće i skalira podove, a ne pojedinačne kontejnere.

Kod nas Docker Desktop ima samo jedan node (`docker-desktop`), koji je i control plane i mesto gde rade podovi.
Na AKS-u control plane održava Azure, a naši podovi rade na odvojenim node-ovima.

### Delovi control plane-a

```mermaid
flowchart LR
    kubectl["kubectl"] -->|"YAML / JSON"| api
    subgraph cp["Control plane"]
        api["API server"]
        etcd[("etcd")]
        sched["Scheduler"]
        cm["Controller manager"]
        api <--> etcd
        sched <--> api
        cm <--> api
    end
    subgraph node["Node (svaki)"]
        kubelet["kubelet"] --> rt["Container runtime"]
        rt --> pod["Kontejneri u podovima"]
    end
    api <--> kubelet
```

| Deo | Čemu služi |
| --- | --- |
| API server (`kube-apiserver`) | Jedini ulaz u klaster: sa njim razgovaraju `kubectl` i svi ostali delovi |
| etcd | Baza u kojoj se čuva stanje klastera |
| Scheduler (`kube-scheduler`) | Bira node za svaki novi pod |
| Controller manager (`kube-controller-manager`) | Pokreće kontrolere, koji porede željeno i stvarno stanje i ispravljaju razliku |

Šta radi API server sa zahtevom koji nešto menja, npr. `kubectl apply`:

1. **Autentifikacija:** ko šalje zahtev?
2. **Autorizacija:** da li sme to da uradi? Ovde se primenjuje RBAC.
3. **Admission:** dodatna pravila klastera, koja mogu da dopune ili odbiju zahtev.
4. **Provera i upis:** proverava ispravnost objekta i upisuje ga u etcd.

Ostali delovi preko njega prate promene i upisuju svoje. API server sam ne pravi podove i ne pokreće kontejnere.

Izvor: [Controlling Access to the Kubernetes API](https://kubernetes.io/docs/concepts/security/controlling-access/)

Šta radi scheduler, za svaki pod koji još nema node:

1. **Filtrira:** izbacuje node-ove koji ne odgovaraju, npr. nemaju dovoljno slobodnih resursa za `requests` tog poda.
2. **Boduje:** od preostalih bira najpogodniji i upisuje taj izbor preko API servera.

Ako nijedan node ne odgovara, pod ostaje `Pending`, a razlog je u `kubectl describe pod` (događaj `FailedScheduling`).
Scheduler samo bira node; pod na njemu pokreće kubelet.

Izvor: [Kubernetes Scheduler](https://kubernetes.io/docs/concepts/scheduling-eviction/kube-scheduler/)

Šta radi controller manager: u jednom procesu pokreće više kontrolera.
Svaki kontroler u krug prati svoju vrstu objekata preko API servera i menja trenutno stanje ka željenom:

| Kontroler | Šta radi |
| --- | --- |
| Deployment | Pravi ReplicaSet i vodi rollout |
| ReplicaSet | Pravi ili briše podove dok ih ne bude tačno `replicas` |
| EndpointSlice | Povezuje Service sa podovima koji odgovaraju njegovom selektoru |
| Node | Primećuje kad node prestane da se javlja i posle nekog vremena uklanja podove sa njega |

Kontroler samo upisuje promene preko API servera. Node za nove podove bira scheduler, a pokreće ih kubelet.

Izvor: [Controllers](https://kubernetes.io/docs/concepts/architecture/controller/)

### Delovi na svakom node-u

| Deo | Čemu služi |
| --- | --- |
| kubelet | Brine da kontejneri dodeljenih podova rade i pokreće probe |
| Container runtime | Povlači image i pokreće kontejnere |
| kube-proxy | Održava mrežna pravila zbog kojih Service radi. Neki klasteri umesto njega koriste drugo rešenje |

Šta radi kubelet:

- od API servera saznaje koji su podovi dodeljeni njegovom node-u
- preko container runtime-a pokreće njihove kontejnere
- izvršava probe i restartuje kontejner kad liveness proba ne prolazi
- javlja API serveru stanje podova i node-a

Kubelet ne bira node (to radi scheduler) i ne pravi zamenu za obrisan pod (to radi ReplicaSet).

### Šta se desi posle `kubectl apply`

1. `kubectl` šalje sadržaj manifesta API serveru.
2. API server ga proverava i upisuje željeno stanje u etcd.
3. Kontroleri vide novi Deployment i prave ReplicaSet, a zatim i podove.
4. Scheduler svakom podu dodeljuje node.
5. kubelet na tom node-u pokreće kontejner preko container runtime-a i javlja stanje API serveru.

Zato `kubectl apply` završi odmah, a podovi postanu spremni tek malo kasnije.

Ceo tok na jednoj slici, na primeru Deployment-a `web` sa 3 replike:

![Tok od kubectl apply preko API servera, etcd-a, controller manager-a i scheduler-a do kubelet-a na node-ovima; Node 3 je otkazao](images/kako-radi-kubernetes.png)

Slika prikazuje i otkaz: Node 3 ne radi, pa controller manager vidi „want 3, have 2“ i traži novi pod, koji dobija mesto na Node 2.
Kod nas je to drugačije: postoji samo jedan node, pa zamena ne bi imala gde da se pokrene.

Autor slike: System Design Lab (objava na LinkedIn-u).

Komande za pregled:

```powershell
kubectl get nodes -o wide         # node-ovi i njihova verzija
kubectl get pods -n kube-system   # sistemski podovi, među njima i delovi control plane-a
```

Na lokalnom klasteru se tu vide `etcd`, `kube-apiserver`, `kube-scheduler` i `kube-controller-manager`, svaki kao poseban pod.
Kubelet nije na tom spisku: on nije pod, nego proces na samom node-u, jer upravo on pokreće podove. Njegovu verziju pokazuje kolona `VERSION` u `kubectl get nodes`.

Izvor: [Kubernetes Components](https://kubernetes.io/docs/concepts/overview/components/)

## Kako rade zajedno

```text
Namespace "training"
│
├── Deployment "todoapi"        "želim 2 kopije"
│     └── ReplicaSet            održava taj broj
│           ├── Pod 1  (app: todoapi, port 8080)  ◄──┐
│           └── Pod 2  (app: todoapi, port 8080)  ◄──┤
│                                                    │
└── Service "todoapi" (port 80) ─────────────────────┘
        nalazi podove po labeli app: todoapi
```

- **Namespace** drži sve na okupu. Mora da postoji pre ostalih, a njegovo brisanje briše i sve u njemu.
- **Deployment** preko ReplicaSet-a pravi podove i zamenjuje svaki koji nestane.
- **Service** prima zahtev na portu 80 i šalje ga na port 8080 nekog spremnog poda.
- **Labela `app: todoapi`** ih povezuje: po njoj Deployment prepoznaje svoje podove, a Service zna kome da šalje.
- **ConfigMap i Secret** daju podovima podešavanja kroz env varijable.

## Objekti

| Objekat | Čemu služi | Kod nas |
| --- | --- | --- |
| Namespace | Odvaja grupe resursa u klasteru | `training` |
| Pod | Najmanja jedinica, obično jedan kontejner. Privremen je: novi pod ima novo ime i novu IP adresu | jedna kopija TodoApi |
| ReplicaSet | Održava zadati broj podova. Pravi ga Deployment | ne pišemo ga ručno |
| Deployment | Broj replika, verzija image-a, rollout i rollback | `todoapi` |
| Service | Stalno ime i adresa ispred podova koji se menjaju | `todoapi` |
| ConfigMap | Obična podešavanja | `APP_GREETING` |
| Secret | Osetljiva podešavanja | probna vrednost |
| Ingress | HTTP pravila po hostu i putanji. Radi samo ako u klasteru postoji ingress controller | samo kao pojam; na AKS-u koristimo Gateway API |

**Secret nije enkripcija.** Vrednost u YAML-u je base64 i svako može da je pročita, zato pravi Secret ne ide u git.

### Tipovi Service-a

| Tip | Dostupan |
| --- | --- |
| ClusterIP (podrazumevan) | samo unutar klastera |
| NodePort | preko porta na svakom node-u |
| LoadBalancer | preko spoljne adrese; na AKS-u Azure pravi load balancer |

### Portovi: 80 na Service-u, 8080 u kontejneru

Aplikacija u podu sluša na portu **8080**, a Service prima zahteve na portu **80** i prosleđuje ih na 8080 jednog od spremnih podova.

```text
drugi pod u klasteru
      │  http://todoapi        (za http se podrazumeva port 80)
      ▼
Service "todoapi"              port: 80
      │  targetPort: http  →  port sa imenom "http" u podu = 8080
      ├──────────────┐
      ▼              ▼
Pod 1 :8080     Pod 2 :8080    (zahtev ide samo jednom od njih)
```

| Gde | Podešavanje | Šta radi |
| --- | --- | --- |
| `Dockerfile` | `ASPNETCORE_HTTP_PORTS=8080` | Određuje na kom portu aplikacija stvarno sluša |
| `k8s/deployment.yaml` | `name: http`, `containerPort: 8080` | Daje tom portu ime `http`. Sam ne otvara port i ne menja gde aplikacija sluša |
| `k8s/service.yaml` | `port: 80` | Port na kom drugi zovu Service |
| `k8s/service.yaml` | `targetPort: http` | Port u podu na koji Service šalje. Može i broj: `targetPort: 8080` |

- **Zašto 80 na Service-u:** to je standardni HTTP port, pa se piše `http://todoapi`, bez broja porta. Kratko ime radi iz istog namespace-a, a iz drugog je `http://todoapi.training`.
- **Zašto 8080 u kontejneru:** kontejner ne radi kao root, a portovi ispod 1024 tradicionalno traže veća prava.
- **Zašto ime umesto broja u `targetPort`:** ako aplikacija pređe na drugi port, menjaju se `Dockerfile` i `containerPort`, a Service ostaje isti.
- **Ako se `targetPort` izostavi,** uzima se ista vrednost kao `port`. Kod nas bi to bilo 80, gde aplikacija ne sluša.

Provera na klasteru:

```powershell
kubectl describe svc todoapi -n training
```

U izlazu su `Port` (80), `TargetPort` (http) i `Endpoints`: IP adrese spremnih podova, svaka sa `:8080`.
Ako je `Endpoints` prazan, selector ne odgovara labeli ili nijedan pod nije spreman.

Kako se ovi portovi koriste sa tvog računara, piše u odeljku [Pristup aplikaciji: `port-forward`](#pristup-aplikaciji-port-forward).

Izvor: [Service](https://kubernetes.io/docs/concepts/services-networking/service/)

### Ingress i Gateway API: ulaz spolja

Ingress je skup pravila koja kažu kom Service-u ide HTTP zahtev spolja, prema domenu i putanji.

```text
korisnik
   │  http://todo.local/
   ▼
Ingress controller      program koji prima zahteve i čita pravila
   │  pravilo: host todo.local, putanja / → Service todoapi:80
   ▼
Service "todoapi"
   ▼
Pod 1 ili Pod 2
```

- **Ingress** je objekat sa pravilima. Sam ne radi ništa.
- **Ingress controller** je program koji ta pravila sprovodi i instalira se posebno. Na našem lokalnom klasteru ga nema.
- **Zašto ne samo `LoadBalancer`:** on daje spoljnu adresu jednom Service-u. Ingress je jedan ulaz za više aplikacija, sa HTTPS-om na jednom mestu.

**Gateway API je naslednik.** Ingress API ostaje u Kubernetesu, ali se više ne razvija, a Kubernetes preporučuje Gateway API. Controller Ingress NGINX se od marta 2026. više ne održava, a AKS prelazi na Gateway API.

| Gateway API objekat | Čemu služi |
| --- | --- |
| `GatewayClass` | Koji controller sprovodi pravila |
| `Gateway` | Ulaz: port, protokol, HTTPS |
| `HTTPRoute` | Pravila po domenu i putanji, koja vode do Service-a |

I ovde mora da postoji controller. Vežba je u fazi 4, na AKS-u.

Izvori:

- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)
- [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/)
- [Ingress na AKS-u](https://learn.microsoft.com/azure/aks/concepts-network-ingress)

### ConfigMap: podešavanja van image-a

`k8s/configmap.yaml` čuva vrednost, a `k8s/deployment.yaml` je daje kontejneru kao env varijablu:

```yaml
env:
  - name: APP_GREETING          # ime varijable koju čita aplikacija
    valueFrom:
      configMapKeyRef:
        name: todoapi-config    # metadata.name ConfigMap-a
        key: APP_GREETING       # ključ iz odeljka data
```

- **Kad se menja Deployment:** izmena šablona poda (npr. dodat `env`) pokreće rollout, pa nastaju novi podovi.
- **Kad se menja samo ConfigMap:** podovi zadržavaju staru vrednost, jer se env varijable čitaju samo pri startu kontejnera. Nove podove pravi `kubectl rollout restart deploy/todoapi -n training`.
- **Nije za tajne:** vrednosti su čitljive svakome ko ima pristup. Za osetljive podatke služi Secret.

Izvori:

- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [Updating Configuration via a ConfigMap](https://kubernetes.io/docs/tutorials/configuration/updating-configuration-via-a-configmap/)

### Secret: osetljiva podešavanja

Povezuje se kao ConfigMap, samo sa `secretKeyRef` umesto `configMapKeyRef`:

```yaml
env:
  - name: DEMO_API_KEY
    valueFrom:
      secretKeyRef:
        name: todoapi-secret    # metadata.name Secret-a
        key: DEMO_API_KEY       # ključ iz odeljka stringData
```

| Fajl | Ide u git | Čemu služi |
| --- | --- | --- |
| `k8s/secret.yaml.example` | da | Šablon bez prave vrednosti. `kubectl apply -f k8s/` ga preskače zbog nastavka `.example` |
| `k8s/todoapi.secret.yaml` | ne (`.gitignore`) | Lokalni fajl sa vrednošću |

- **`stringData` i `data`:** u `stringData` se piše čitljiv tekst, a Kubernetes ga čuva u `data` kao base64.
- **base64 nije enkripcija:** vrednost može da vrati svako ko sme da pročita Secret. Podrazumevano ni u etcd-u nije šifrovana, osim ako je to na klasteru podešeno.
- **Čemu onda služi:** tajna je odvojena od koda i image-a, a pristup Secret-ima može posebno da se ograniči kroz RBAC.
- **Secret mora da postoji pre podova.** Inače kontejner ne kreće i pod prikazuje `CreateContainerConfigError`.
- **Izmena Secret-a** ne menja env varijable u podovima koji već rade. Kao i kod ConfigMap-a, treba `kubectl rollout restart`.

#### Komande za Secret

Napravi lokalni fajl iz šablona, pa u njemu upiši vrednost:

```powershell
Copy-Item k8s/secret.yaml.example k8s/todoapi.secret.yaml
```

Proveri da ga git ignoriše. Izlaz pokazuje pravilo iz `.gitignore`; ako izlaza nema, fajl bi mogao da ode u repo:

```powershell
git check-ignore -v k8s/todoapi.secret.yaml
```

Pogledaj Secret bez vrednosti, samo ključeve i veličinu:

```powershell
kubectl describe secret todoapi-secret -n training
```

Pročitaj vrednost i vrati je iz base64. Ispisuje tajnu u terminal, pa ovo radi samo sa probnom vrednošću:

```powershell
$b64 = kubectl get secret todoapi-secret -n training -o jsonpath='{.data.DEMO_API_KEY}'
[Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
```

Proveri šta je kontejner dobio. I ovo ispisuje vrednost:

```powershell
kubectl exec deploy/todoapi -n training -- printenv DEMO_API_KEY
```

Izvori:

- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- [Managing Secrets using Configuration File](https://kubernetes.io/docs/tasks/configmap-secret/managing-secret-using-config-file/)
- [Distribute Credentials Securely Using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)

### Storage: podaci van kontejnera

Fajlovi u samom kontejneru nestaju pri restartu. Volume čuva podatke duže: `emptyDir` koliko traje pod, a PVC (PersistentVolumeClaim) i posle brisanja poda.

Tipovi volume-a i vežba korak po korak su u fajlu [Storage](Storage.md).

## Kako izgleda manifest

Skoro svaki manifest ima ista četiri dela:

```yaml
apiVersion: apps/v1        # verzija API-ja za ovu vrstu objekta
kind: Deployment           # vrsta objekta
metadata:                  # ime, namespace, labele
  name: todoapi
  namespace: training
spec:                      # željeno stanje
  replicas: 2
  selector:
    matchLabels:
      app: todoapi         # mora da se poklopi sa labelom poda ispod
  template:                # šablon po kome nastaju podovi
    metadata:
      labels:
        app: todoapi
    spec:
      containers:
        - name: todoapi
          image: todoapi:v1
          ports:
            - containerPort: 8080
```

**Labele i selektori** povezuju objekte. Service nalazi podove po labeli, a ne po imenu.
Ako se selector i labela ne poklapaju, Service postoji, ali nema kome da prosledi zahtev.

## Probe

| Proba | Pitanje | Ako ne prolazi | Podrazumevano |
| --- | --- | --- | --- |
| readiness | Da li pod može da prima zahteve **upravo sada**? | Service mu ne šalje saobraćaj, pod se ne restartuje. Radi tokom celog veka kontejnera, ne samo pri startu | — |
| liveness | Da li je aplikacija zaglavljena (stuck)? | kontejner se restartuje | restart posle 3 uzastopna neuspeha ⚠️ proveri `failureThreshold` za konkretni klaster |
| startup | Da li se aplikacija podigla? | dok ne prođe, **ni readiness ni liveness se uopšte ne pokreću**; posle previše neuspeha kontejner se ubija i restartuje | npr. 30 provera na 10 s = do 5 minuta grace perioda za spor start ⚠️ opšti default iz posta, proveri `periodSeconds` / `failureThreshold` za svoj slučaj |

**Zašto startup proba postoji (čest problem):** ako aplikaciji treba npr. 60 s da se podigne, a liveness proba kreće odmah i ne prođe, Kubernetes je proglašava zaglavljenom i restartuje — iznova i iznova, iako je kod ispravan i samo mu treba više vremena. Startup proba to rešava tako što liveness/readiness uopšte ne počinju da se pitaju dok startup ne prođe makar jednom.

**Česta zamka:** liveness ne sme da proverava bazu ili drugu spoljnu zavisnost. Ako baza padne, sve zdrave kopije bi se restartovale istovremeno (kaskadni pad) — zavisnosti idu samo u readiness.

**Pravilo izbora:** startup za spor start aplikacije; readiness za probleme koji prođu sami ako se malo sačeka (privremeno nedostupna zavisnost); liveness samo za ono što restart stvarno popravlja (npr. deadlock).

Izvor za detalje o startup probi i brojeve iznad: LinkedIn post o liveness/readiness/startup probama (autor nije vidljiv na screenshotu, 27. dec 2026) — brojevi su opšti primer iz posta, ne garantovani default za svaku verziju/platformu.

## Requests i limits

- **requests:** koliko resursa scheduler rezerviše kad bira node.
- **limits:** gornja granica. Preko memorije se kontejner gasi (OOMKilled), a preko CPU-a se usporava.

### Upozorenje „No CPU limit specified"

Editor kod `limits:` u `k8s/deployment.yaml` prikazuje:

```text
No CPU limit specified for this container - this could starve other processes
```

To je upozorenje, a ne greška: manifest je ispravan i `kubectl apply` radi.

- **Šta znači:** bez CPU limita kontejner sme da koristi sav slobodan CPU na node-u.
- **Zašto ovde nije problem:** kad se podovi otimaju za CPU, deli se srazmerno vrednosti `requests.cpu`, a ona je zadata (`50m`, 5% jednog jezgra).
- **Zašto ne dodajemo limit:** usporavao bi aplikaciju i kad je node slobodan, npr. pri pokretanju.
- **Kad ga dodati:** kad klaster deli više timova ili to traže pravila firme. Tada ispod `limits:` ide npr. `cpu: 500m`.

Limit za memoriju ostaje, jer memorija ne može da se „uspori": bez limita jedan pod može da ugrozi ostale na node-u.

Izvor: [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

## Komande

`-n training` bira namespace. Bez njega komanda gleda namespace iz trenutnog konteksta, obično `default`.

| Šta hoću | Komanda |
| --- | --- |
| Na kom sam klasteru | `kubectl config current-context` |
| Koje klastere imam u `kubeconfig`-u | `kubectl config get-contexts` |
| Jedna komanda na određenom klasteru, bez prebacivanja | `kubectl --context <kontekst> get pods -n training` |
| Izlistaj node-ove | `kubectl get nodes -o wide` |
| Vidi delove control plane-a (lokalni klaster) | `kubectl get pods -n kube-system` |
| Primeni manifeste | `kubectl apply -f k8s/` |
| Proveri manifeste bez primene | `kubectl apply --dry-run=server -f k8s/` |
| Pokaži razliku pre primene (na Windowsu [traži `diff`](#šta-bi-se-promenilo-kubectl-diff)) | `kubectl diff -f k8s/` |
| Izlistaj podove | `kubectl get pods -n training -o wide` |
| Detalji i događaji poda | `kubectl describe pod <pod> -n training` |
| Logovi | `kubectl logs <pod> -n training` |
| Logovi pre restarta | `kubectl logs <pod> -n training --previous` |
| Portovi Service-a i podovi iza njega | `kubectl describe svc todoapi -n training` |
| Otvori aplikaciju lokalno | `kubectl port-forward svc/todoapi 8080:80 -n training` |
| Promeni broj replika | `kubectl scale deploy/todoapi --replicas=3 -n training` |
| Prati rollout | `kubectl rollout status deploy/todoapi -n training` |
| Zameni podove novim, npr. posle izmene ConfigMap-a | `kubectl rollout restart deploy/todoapi -n training` |
| Vrati prethodnu verziju | `kubectl rollout undo deploy/todoapi -n training` |
| Objašnjenje polja | `kubectl explain deployment.spec.replicas` |

**Pre `apply` i `delete` proveri kontekst.** Kad dodamo AKS, ista komanda može da ode na pogrešan klaster.

### Create, apply, exec i edit

Komande sa slajda kursa, prevedene na naše fajlove. Na slajdu stoji `–f` sa crticom iz teksta; u terminalu mora da bude obična crtica, `-f`.

| Slajd | Kod nas | Šta radi |
| --- | --- | --- |
| `kubectl create -f nginx.pod.yml --save-config` | `kubectl create -f k8s/service.yaml --save-config` | Pravi objekat iz fajla. Ako objekat već postoji, javlja grešku `AlreadyExists` |
| `kubectl describe pod [pod-name]` | `kubectl describe pod <pod> -n training` | Detalji poda i događaji (Events) na dnu |
| `kubectl apply -f nginx.pod.yml` | `kubectl apply -f k8s/` | Pravi objekat ako ne postoji, a menja ga ako postoji |
| `kubectl exec [pod-name] -it -- sh` | `kubectl exec -it <pod> -n training -- sh` | Otvara shell unutar kontejnera |
| `kubectl edit -f nginx.pod.yml` | `kubectl edit -f k8s/deployment.yaml` | Otvara objekat **iz klastera** u editoru; posle čuvanja izmena odmah važi |

#### `create` i `apply`

- **`create`** kaže „napravi“. Radi samo jednom, za objekat koji još ne postoji.
- **`apply`** kaže „neka u klasteru bude kao u fajlu“. Može da se pokreće ponovo i to je način koji koristimo.
- **`--save-config`** upisuje sadržaj fajla u anotaciju objekta (`kubectl.kubernetes.io/last-applied-configuration`). Tako kasniji `apply` zna šta je ranije bilo u fajlu, pa može i da ukloni polje koje si obrisao. Objekat napravljen sa `create` bez ove opcije `apply` i dalje menja, ali uz upozorenje o anotaciji koja nedostaje.

#### `exec`

- Sve posle `--` je komanda koja se pokreće u kontejneru. `-it` daje interaktivan terminal.
- Naš image (Ubuntu, runtime) ima `sh`, `bash`, `ls`, `cat` i `ps`, ali nema `curl` ni `wget`. HTTP poziv iz kontejnera zato ne može ovako; za to služi `port-forward`.
- Izlaz je `exit`. Šta god promeniš u kontejneru nestaje kad se pod zameni.
- Ako pod ima više kontejnera, bira se sa `-c <kontejner>`.

#### `edit`

- Menja objekat **u klasteru, a ne fajl**. `-f` služi samo da kaže koji objekat se otvara.
- Na Windowsu se otvara Notepad, osim ako je postavljena promenljiva `KUBE_EDITOR` ili `EDITOR`. Izmena važi kad sačuvaš i zatvoriš editor.
- Sledeći `kubectl apply -f k8s/` vraća stanje iz fajla i briše izmenu napravljenu kroz `edit`. Za trajnu izmenu menja se fajl u repou, pa `apply`.
- Zgodno je za brzu probu, na primer privremenu izmenu broja replika.

Izvori:

- [Declarative management with configuration files](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/declarative-config/)
- [kubectl edit](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_edit/)

### Proba bez izmene: `--dry-run`

```powershell
kubectl apply --dry-run=server -f k8s/deployment.yaml
```

Pokazuje da li bi klaster prihvatio manifest, a ništa ne čuva i ne menja.

| Vrednost | Šta radi |
| --- | --- |
| `none` | Podrazumevano: nema probe, izmena se stvarno primenjuje |
| `client` | `kubectl` samo ispisuje šta bi poslao, a ne šalje izmenu serveru |
| `server` | API server obrađuje zahtev kao pravi (prava pristupa, admission, provera polja), ali ga ne upisuje u etcd |

Šta koja proba hvata, isprobano na našem Deployment-u:

| Greška u manifestu | `client` | `server` |
| --- | --- | --- |
| Pogrešan naziv polja (`replikas`) | ne | da |
| Pogrešan tip (`replicas: dva`) | ne | da |
| Namespace ne postoji | ne | da |
| Promena `selector`-a na postojećem Deployment-u | ne | da |
| ConfigMap ili Secret ne postoji | ne | ne |
| Image ne postoji (`todoapi:v99`) | ne | ne |

- **Zato koristimo `server`.** Traži ista prava kao i prava izmena.
- **Prolaz ne znači da će pod raditi.** Image, ConfigMap i Secret se traže tek kad kubelet pokreće kontejner, a tada rade i probe.
- **Kako se prepoznaje:** na kraju izlaza piše `(server dry run)`. Ako toga nema, izmena je stvarno primenjena.

#### Šta bi se promenilo: `kubectl diff`

Dry run kaže samo da li manifest prolazi. Razliku između klastera i fajla, red po red, pokazuje `diff`, koji takođe ništa ne menja:

```powershell
$env:PATH += ';C:\Program Files\Git\usr\bin'
kubectl diff -f k8s/deployment.yaml
```

- **Zašto prvi red:** `kubectl diff` poziva program `diff`, koji Windows nema, pa bez njega javlja `failed to run "diff"`. Ovde se koristi onaj iz Gita. Podešavanje važi samo za taj terminal.
- **Izlazni kod:** `0` nema razlike, `1` ima razlike (to nije greška), a veći od `1` je greška.

Izvori:

- [Kubernetes API Concepts: dry-run](https://kubernetes.io/docs/reference/using-api/api-concepts/#dry-run)
- [kubectl apply](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_apply/)
- [kubectl diff](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_diff/)

### Praćenje zamene podova: `rollout status`

```powershell
kubectl rollout status deploy/todoapi -n training
```

Prati poslednji rollout i čeka da se završi. Ništa ne menja na klasteru. `deploy` je skraćenica za `deployment`.

**Zašto nam treba:** `kubectl apply` i `kubectl rollout restart` završe čim klaster primi zahtev, a podovi se menjaju tek posle toga. `rollout status` drži terminal dok se zamena ne završi, pa sledeća komanda ne vidi staro stanje.

| Poruka | Značenje |
| --- | --- |
| `1 out of 2 new replicas have been updated` | Napravljen je jedan od dva nova poda |
| `1 old replicas are pending termination` | Novi podovi su napravljeni, čeka se uklanjanje poslednjeg starog |
| `successfully rolled out` | Rollout je gotov. Ako nijedan nije u toku, ova poruka se ispiše odmah |
| `exceeded its progress deadline` | Rollout je zapeo, npr. zbog pogrešnog taga image-a |

- **Koliko čeka:** greška se javlja kad rollout ne napreduje duže od `progressDeadlineSeconds` (podrazumevano 600 sekundi). Komanda tada vraća izlazni kod različit od nule, što je korisno u pipeline-u.
- **`Ctrl+C`** prekida samo praćenje, a rollout se nastavlja.
- **Samo trenutno stanje, bez čekanja:** dodaj `--watch=false`.
- **Ako zapne,** uzrok potraži sa `kubectl get pods -n training`, pa `kubectl describe pod <pod> -n training`.

Izvori:

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [kubectl rollout status](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/kubectl_rollout_status/)

### Rollout i rollback

Pregled svih načina isporuke (rolling update, blue-green, canary), sa dijagramima, je u fajlu [Deployment opcije](Deployment_opcije.md).

Svaka izmena šablona poda (npr. novi tag image-a) pravi novi ReplicaSet i novu reviziju. Stari ReplicaSet ostaje sa 0 podova, pa može ponovo da se upotrebi.

| Šta hoću | Komanda |
| --- | --- |
| Spisak revizija | `kubectl rollout history deploy/todoapi -n training` |
| Šta je u reviziji | `kubectl rollout history deploy/todoapi --revision=<broj> -n training` |
| Vrati prethodnu | `kubectl rollout undo deploy/todoapi -n training` |
| Vrati određenu | `kubectl rollout undo deploy/todoapi --to-revision=<broj> -n training` |

- **Rollback menja klaster, a ne fajl.** Objašnjenje je [ispod](#zašto-rollback-ne-menja-fajl).
- **Vraća se samo šablon poda.** Sadržaj ConfigMap-a i Secret-a, kao i broj replika, ostaju kakvi jesu.
- **Vraćena revizija dobija novi broj,** pa njen stari broj nestaje sa spiska.
- **Koliko revizija se čuva:** podrazumevano 10 starih ReplicaSet-ova (`revisionHistoryLimit`).
- **Stari image mora i dalje da postoji,** lokalno ili u registry-ju. Zato svaka verzija ima svoj tag, a `v1` se ne prepisuje.

#### Zašto rollback ne menja fajl

Verzija aplikacije je zapisana na dva odvojena mesta:

- **Fajl** `k8s/deployment.yaml`, na računaru i u gitu: šta si napisao da želiš.
- **Klaster:** šta Kubernetes trenutno ima upisano i pokreće.

`kubectl apply` šalje sadržaj fajla u klaster, a klaster ništa ne upisuje nazad u fajl. `kubectl rollout undo` fajl uopšte ne gleda: vraća reviziju koju klaster čuva u starom ReplicaSet-u.

| Korak | Fajl | Klaster |
| --- | --- | --- |
| Pre početka | `v2` | `v1` |
| Posle `kubectl apply` | `v2` | `v2` |
| Posle `kubectl rollout undo` | `v2` | **`v1`** |
| Posle sledećeg `kubectl apply` | `v2` | **`v2`** |

**Zašto je važno:** ako `v2` ima bag, `undo` ga sklanja sa klastera. Ali kad kasnije promeniš nešto drugo, npr. memoriju, i pokreneš `apply`, vraća se i `v2` sa bagom.

Zato rollback u praksi ima dva koraka:

1. `kubectl rollout undo`, da aplikacija odmah proradi.
2. Vraćanje starog taga u `k8s/deployment.yaml` i commit, da fajl i klaster opet budu isti.

Isto važi za `kubectl edit` i `kubectl scale`: menjaju samo klaster, pa sledeći `apply` vraća vrednosti koje pišu u fajlu.

Izvori:

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [kubectl rollout undo](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/kubectl_rollout_undo/)

### Pristup aplikaciji: `port-forward`

Podovi i kontejneri su podrazumevano dostupni samo unutar klastera. `kubectl port-forward` pravi privremeni tunel od tvog računara do jednog poda. Služi za razvoj i proveru, a radi dok je komanda pokrenuta.

```text
kubectl port-forward <tip>/<ime> <lokalni port>:<port u klasteru> -n <namespace>
```

Cilj može da bude pod ili Service:

| | Preko poda | Preko Service-a |
| --- | --- | --- |
| Komanda | `kubectl port-forward pod/<pod> 8080:8080 -n training` | `kubectl port-forward svc/todoapi 8080:80 -n training` |
| Desni port | port kontejnera (`8080`) | port Service-a (`80`), koji se preko `targetPort` prevodi u 8080 |
| Ime | menja se kad pod bude zamenjen | stalno |
| Kad koristiti | kad je važno koji je pod | za običan pristup aplikaciji |

U oba slučaja aplikacija je na `http://localhost:8080`.

- **Zašto `svc/todoapi`:** `svc` je skraćenica za `service`, a `todoapi` je `metadata.name` iz `k8s/service.yaml`. Bez tipa se podrazumeva pod, a pod sa imenom `todoapi` ne postoji.
- **Zašto se u primerima često vidi `[name-of-pod] 8080:80`:** tamo kontejner sluša na portu 80 (npr. nginx). Naš sluša na 8080, pa je za pod ispravno `8080:8080`.
- **Nema raspodele saobraćaja:** i preko Service-a `kubectl` izabere **jedan** pod i drži se njega.
- **Ako taj pod nestane,** tunel se prekida i komanda mora ponovo da se pokrene.

#### Provera kroz tunel

Dok `port-forward` radi u jednom terminalu, u drugom pozovi aplikaciju:

```powershell
curl.exe http://localhost:8080/         # pozdrav
curl.exe http://localhost:8080/health   # {"status":"healthy","version":"v2"}
curl.exe http://localhost:8080/todos    # lista stavki, [] dok je prazna
```

Dodavanje stavke:

```powershell
Invoke-RestMethod -Method Post -Uri http://localhost:8080/todos -ContentType "application/json" -Body '{"title":"Prvi todo"}'
```

- **Zašto `curl.exe`:** u PowerShell-u 5.1 je `curl` alias za `Invoke-WebRequest`, a to je druga komanda.
- **Zašto `Invoke-RestMethod` za JSON:** PowerShell 5.1 kvari navodnike u JSON-u kad ga prosleđuje programu kao što je `curl.exe`.

Izvor: [kubectl port-forward](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_port-forward/)

### Brisanje poda i Deployment-a

| Komanda | Šta se desi |
| --- | --- |
| `kubectl delete pod <pod> -n training` | Pod nestaje, ali ReplicaSet odmah pravi novi, sa novim imenom |
| `kubectl delete deployment todoapi -n training` | Brišu se Deployment, njegov ReplicaSet i svi podovi. Service i namespace ostaju |

- **Da podovi nestanu trajno,** briše se Deployment, a ne pod.
- **Da se Deployment vrati,** ponovo pokreni `kubectl apply -f k8s/`.
- **Podaci:** todo stavke su u memoriji poda, pa ih briše i jedna i druga komanda.
- **Pod bez Deployment-a** se ne vraća kad se obriše. Takav pod pravi `kubectl run`, dok Deployment pravi `kubectl create deployment` ili manifest.

Izvor: [kubectl for Docker Users](https://kubernetes.io/docs/reference/kubectl/docker-cli-to-kubectl/)

### Ogled: dva poda, dve liste

TodoApi čuva stavke u memoriji, pa svaki pod ima svoju listu. Da se to vidi, otvaramo tunel do svakog poda posebno. Zato je cilj `pod/<ime>`, a ne `svc/todoapi`.

1. Uzmi imena podova. Oba treba da budu `1/1`.

   ```powershell
   kubectl get pods -n training
   ```

2. Otvori dva tunela, svaki u svom terminalu. Lokalni portovi moraju da budu različiti, a port kontejnera je isti.

   ```powershell
   kubectl port-forward pod/<prvi-pod> 8081:8080 -n training
   ```

   ```powershell
   kubectl port-forward pod/<drugi-pod> 8082:8080 -n training
   ```

3. U trećem terminalu dodaj stavku samo u prvi pod, pa uporedi liste.

   ```powershell
   Invoke-RestMethod -Method Post -Uri http://localhost:8081/todos -ContentType "application/json" -Body '{"title":"Samo u prvom podu"}'
   curl.exe http://localhost:8081/todos   # stavka je tu
   curl.exe http://localhost:8082/todos   # nema je; [] ako je lista bila prazna
   ```

- **Šta to znači za korisnika:** preko Service-a zahtevi mogu da odu na različite podove, pa bi stavku čas video, čas ne.
- **Rešenje:** podaci koje podovi dele, ili koji treba da prežive restart, idu van poda, npr. u bazu.

### Skraćenica `k`

Da `k get pods` radi isto što i `kubectl get pods`, u PowerShell profil (`$PROFILE.CurrentUserAllHosts`) ide red:

```powershell
Set-Alias -Name k -Value kubectl
```

Profil je skripta, pa se učitava samo ako execution policy dozvoljava skripte. Ako je `Restricted`, jednom pokreni `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` i otvori novi terminal.

## Kad nešto ne radi

Redosled: `get pods`, pa `describe pod` (Events na dnu), pa `logs`.

| Simptom | Čest uzrok | Gde gledati |
| --- | --- | --- |
| ImagePullBackOff | pogrešno ime ili tag, nema prava na registry | `describe pod` |
| CrashLoopBackOff | aplikacija pada pri pokretanju ili liveness proba ne prolazi | `logs --previous` |
| Pending | nema dovoljno resursa na node-u | `describe pod` |
| Running, ali 0/1 READY | readiness proba ne prolazi | `describe pod` |
| Service ne odgovara | selector ne odgovara labeli ili pod nije spreman | `kubectl get endpointslices -n training` |

### ImagePullBackOff: image ne može da se povuče

- **`ErrImagePull`:** pokušaj povlačenja image-a nije uspeo.
- **`ImagePullBackOff`:** kontejner ne može da krene jer image nije povučen. „BackOff“ znači da Kubernetes pokušava ponovo, sa sve dužim razmakom, do najviše 300 sekundi (5 minuta).
- **Česti uzroci:** pogrešno ime ili tag, ili privatni registry bez podataka za prijavu (`imagePullSecrets`).
- **Stanje:** kontejner je `Waiting`, a pod je u fazi `Pending`.
- **Zašto se uopšte povlači:** uz `IfNotPresent` se koristi lokalni image. Ako ga nema, traži se u registry-ju (vidi [Image pull policy](#image-pull-policy-kad-se-image-povlači)). Ime bez adrese registry-ja, kao `todoapi:v99`, obično znači Docker Hub.
- **Dry run ovo ne hvata:** proverava manifest, a ne da li image postoji.
- **Logova nema,** jer kontejner nije krenuo. Uzrok je u Events, u izlazu `kubectl describe pod`.

**Zašto aplikacija i dalje radi:** Deployment podrazumevano dozvoljava 25% podova viška (`maxSurge`, zaokružuje se naviše) i 25% nedostupnih (`maxUnavailable`, zaokružuje se naniže). Za 2 replike to je 1 pod viška i 0 nedostupnih. Zato nastaje jedan novi pod, a stari se ne gase dok on ne postane spreman.

Kubernetes ne radi rollback sam. Rollout ostaje zaglavljen dok ne primeniš ispravan image ili pokreneš `kubectl rollout undo`.

Izvori:

- [Images](https://kubernetes.io/docs/concepts/containers/images/)
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)

### Image pull policy: kad se image povlači

`imagePullPolicy` u manifestu određuje da li kubelet povlači image kad pokreće kontejner:

| Vrednost | Šta radi |
| --- | --- |
| `IfNotPresent` | Povlači samo ako image ne postoji lokalno na node-u |
| `Always` | Pri svakom pokretanju kontejnera proverava registry, a preuzima samo slojeve koje nema lokalno |
| `Never` | Nikad ne povlači. Ako image nije lokalno na node-u, kontejner ne kreće |

Ako se polje izostavi, Kubernetes ga sam postavlja prema image-u:

| Kako je image naveden | Podrazumevano |
| --- | --- |
| Tag koji nije `latest`, npr. `todoapi:v2` | `IfNotPresent` |
| Tag `latest` | `Always` |
| Bez taga | `Always` |
| Digest (`ime@sha256:...`) | `IfNotPresent` |

- **Kod nas:** polje nije navedeno, a tag je `v2`, pa važi `IfNotPresent`. Zato lokalni klaster radi bez registry-ja.
- **Zašto ne `latest`:** uz `Always` bi klaster tražio image u registry-ju, a naš postoji samo lokalno.
- **Isti tag, novi sadržaj:** uz `IfNotPresent` node koji već ima taj tag ne povlači novu verziju iz registry-ja. Zato svaka verzija dobija novi tag.
- **Vrednost se postavlja samo pri pravljenju objekta.** Kasnija promena taga, npr. na `latest`, ne menja `imagePullPolicy`; tada se menja ručno.

Provera šta je Kubernetes postavio:

```powershell
kubectl get deploy todoapi -n training -o jsonpath='{.spec.template.spec.containers[0].imagePullPolicy}'
```

Izvor: [Images](https://kubernetes.io/docs/concepts/containers/images/)

### Service bez endpointa

Service ne zna za Deployment. Podove traži samo po labelama iz svog `selector`-a, a IP adrese nađenih podova upisuju se u EndpointSlice. Ako nijedan pod ne odgovara, Service i dalje postoji i ima svoju adresu, ali nema kome da prosledi zahtev.

- **Zašto je greška tiha:** `apply` i dry run prolaze, podovi su `1/1`, a uzrok se ne vidi u logovima aplikacije.
- **Gde se vidi:** EndpointSlice umesto IP adresa ima `<unset>`, a `Endpoints` u `kubectl describe svc` je prazan.

Provera, redom:

```powershell
kubectl get endpointslices -n training -l kubernetes.io/service-name=todoapi
kubectl describe svc todoapi -n training          # red Selector
kubectl get pods -n training -l app=todoapi       # vrednost prepisana iz reda Selector
```

| Šta vraća poslednja komanda | Uzrok | Popravka |
| --- | --- | --- |
| nijedan pod | selector ne odgovara labelama ili podovi ne postoje | uskladiti `selector` u `k8s/service.yaml` sa labelama u `k8s/deployment.yaml`, ili pokrenuti podove |
| podove koji su `0/1` | readiness proba ne prolazi, pa im Service ne šalje saobraćaj | `kubectl describe pod`, pa `kubectl logs` |
| podove koji su `1/1`, a EndpointSlice ima adrese | endpointi su u redu, problem je drugde | proveriti `targetPort` i port na kom aplikacija sluša |

**`port-forward` i selector:** `kubectl port-forward svc/todoapi` po selektoru Service-a bira pod, pa bez odgovarajućeg poda ne radi (`error: timed out waiting for the condition`). `kubectl port-forward pod/<pod>` ne zavisi od Service-a. Ako drugi radi, a prvi ne, problem je u Service-u.

#### Zaključak iz ogleda

U ogledu je selector bio `app: todo-api`, a labela podova `app: todoapi`.

- **`port-forward svc/todoapi`** je vratio `error: timed out waiting for the condition`. Poruka ne pominje selector: `kubectl` je samo čekao pod koji ne postoji.
- **`port-forward pod/<pod>`** je radio i `/health` je vratio `v2`. Aplikacija je bila ispravna, a problem je bio u Service-u.
- **Posle popravke** su se vratile obe IP adrese, a podovi su ostali isti. Izmena Service-a ne pokreće rollout, pa todo stavke nisu izgubljene.

**Za pamćenje:** kad Service ne odgovara, a podovi su `1/1`, prvo pogledaj EndpointSlice. Ako nema adresa, uporedi `Selector` sa labelama podova.

Izvori:

- [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/)
- [Debug Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)

## Šta se naplaćuje: ACR i AKS

**ACR** se naplaćuje po danu dok registry postoji. **AKS** se naplaćuje najviše kroz virtuelne mašine (nodove), po vremenu dok rade, čak i kad aplikaciju niko ne koristi.

Cene su u USD za region West Europe, proverene 2026-12-28. Pre pravljenja resursa ih proveri ponovo.

### Tip pretplate, pricing plan i savings plan

„Basic“ je plan samog registry-ja, a ne Azure naloga. Bira se pri pravljenju (`--sku Basic`), pa na nalogu ne treba ništa menjati.

| Pojam | Na šta se odnosi | Kod nas |
| --- | --- | --- |
| **Tip pretplate** (offer) | Kako se plaća Azure | Pay-as-you-go: plaća se samo ono što se napravi |
| **Pricing plan** (SKU) | Jedan resurs, npr. ACR: Basic, Standard ili Premium | Basic, dok registry postoji |
| **Savings plan** | Popust uz obavezu potrošnje na 1 ili 3 godine, za računarske resurse i baze | Ne treba: ACR nije na listi, a plan ne može da se otkaže |

Provera plana registry-ja (samo čita; prazan izlaz znači da registry ne postoji):

```powershell
az acr list --query "[].{ime:name, plan:sku.name}" -o table
```

### Cena ACR-a (Basic)

| Stavka | Cena |
| --- | --- |
| Registry | 0,1666 dnevno (oko 5 za 30 dana), bez obzira na korišćenje |
| Prostor | 10 GiB uključeno, preko toga 0,10 po GB mesečno |

### Cena AKS-a

| Stavka | Cena |
| --- | --- |
| Upravljanje klasterom | Free nivo: 0; Standard: 0,10 na sat |
| **Nodovi (glavni trošak)** | npr. `D4as_v5` (4 vCPU): 0,208 na sat po nodu |
| Diskovi nodova | zavisi od tipa i veličine, npr. Premium P10: 21,68 mesečno |
| Javna IP adresa | 0,005 na sat po adresi |
| Load Balancer (Standard) | 0,025 na sat (do 5 pravila) i 0,005 po GB; AKS ga pravi i za izlazni saobraćaj |
| Izlazni saobraćaj ka internetu | naplaćuje se posebno; cena još nije proverena |
| Monitoring (Log Analytics) | po količini podataka; u prvoj vežbi ga ne uključujemo |

- **Ne naplaćuju se sami po sebi:** podovi, Deployment-i i Service-i. Service tipa `LoadBalancer` ili Gateway, međutim, može da napravi javnu IP adresu.
- **Proveriti pre faze 4:** u cenovniku postoji i stavka `FreeTierInfrastructureCost` (0,05 na sat). Dokumentacija kaže da je Free nivo besplatan, a objašnjenje za tu stavku nismo našli.

### Primer: koliko koštaju nodovi

| Varijanta | 3 sata | 24 sata | Mesec (730 sati) |
| --- | --- | --- | --- |
| 2 × `D4als_v6` (izabrano za [AKS vežbu](AKS_vezba.md)) | 1,16 | 9,31 | oko 283 |
| 2 × `D4as_v5` (prema zahtevima za system node pool) | 1,25 | 10 | oko 304 |
| 1 × `D2as_v5` (2 vCPU, ispod dokumentovanog minimuma) | 0,31 | 2,50 | oko 76 |

Dva `D4as_v5` noda za 24 sata potroše ceo mesečni budžet od 10 USD. Budžet samo šalje email i ne zaustavlja potrošnju.

### Kako se zaustavlja naplata

- **Brisanje cele resource group** (`az group delete`) uklanja klaster i sve ostalo u njoj. Tako završavamo svaku vežbu.
- **`az aks stop`** gasi control plane i nodove, ali se ACR i zadržana javna IP adresa i dalje naplaćuju.

Izvori:

- [Azure Retail Prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices)
- [Tip pretplate (offer)](https://learn.microsoft.com/azure/cost-management-billing/manage/switch-azure-offer)
- [ACR planovi](https://learn.microsoft.com/azure/container-registry/container-registry-skus)
- [Šta pokriva savings plan](https://learn.microsoft.com/azure/cost-management-billing/savings-plan/savings-plan-overview)
- [Otkazivanje savings plana](https://learn.microsoft.com/azure/cost-management-billing/savings-plan/manage-savings-plan)
- [AKS nivoi](https://learn.microsoft.com/azure/aks/free-standard-pricing-tiers)
- [Troškovi AKS-a](https://learn.microsoft.com/azure/architecture/aws-professional/eks-to-aks/cost-management)
- [Zahtevi za system node pool](https://learn.microsoft.com/azure/aks/use-system-pools)

## Izvori

- [Kubernetes koncepti](https://kubernetes.io/docs/concepts/)
- [kubectl podsetnik](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [AKS dokumentacija](https://learn.microsoft.com/azure/aks/)
- [Kurs: Kubernetes for Software Development: Deploying Your Code](https://app.pluralsight.com/ilx/video-courses/kubernetes-software-development-deploying-code/course-overview) (Pluralsight, potrebna prijava)

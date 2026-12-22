# Osnove Kubernetesa

Praktičan podsetnik uz projekat TodoApi. Dopunjuje se kako prolazimo faze.
Koraci su u fajlu [Steps TODO.md](../Steps%20TODO.md), a dnevnik u [CHANGES.md](../CHANGES.md).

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
- **ConfigMap i Secret** (kad ih dodamo) daju podovima podešavanja kroz env varijable.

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
| Ingress | HTTP pravila po hostu i putanji. Radi samo ako u klasteru postoji ingress controller | opciono |

**Secret nije enkripcija.** Vrednost u YAML-u je base64 i svako može da je pročita, zato pravi Secret ne ide u git.

### Tipovi Service-a

| Tip | Dostupan |
| --- | --- |
| ClusterIP (podrazumevan) | samo unutar klastera |
| NodePort | preko porta na svakom node-u |
| LoadBalancer | preko spoljne adrese; na AKS-u Azure pravi load balancer |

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

| Proba | Pitanje | Ako ne prolazi |
| --- | --- | --- |
| readiness | Da li pod može da prima zahteve? | Service mu ne šalje saobraćaj, pod se ne restartuje |
| liveness | Da li je aplikacija zaglavljena? | kontejner se restartuje |
| startup | Da li se aplikacija podigla? | ostale probe čekaju; posle previše neuspeha kontejner se restartuje |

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
| Izlistaj node-ove | `kubectl get nodes -o wide` |
| Vidi delove control plane-a (lokalni klaster) | `kubectl get pods -n kube-system` |
| Primeni manifeste | `kubectl apply -f k8s/` |
| Pokaži razliku pre primene | `kubectl diff -f k8s/` |
| Izlistaj podove | `kubectl get pods -n training -o wide` |
| Detalji i događaji poda | `kubectl describe pod <pod> -n training` |
| Logovi | `kubectl logs <pod> -n training` |
| Logovi pre restarta | `kubectl logs <pod> -n training --previous` |
| Otvori aplikaciju lokalno | `kubectl port-forward svc/todoapi 8080:80 -n training` |
| Promeni broj replika | `kubectl scale deploy/todoapi --replicas=3 -n training` |
| Prati rollout | `kubectl rollout status deploy/todoapi -n training` |
| Vrati prethodnu verziju | `kubectl rollout undo deploy/todoapi -n training` |
| Objašnjenje polja | `kubectl explain deployment.spec.replicas` |

Port-forward ovde pretpostavlja da Service sluša na portu 80. Vezuje se za **jedan** pod, pa ne pokazuje raspodelu saobraćaja.

**Pre `apply` i `delete` proveri kontekst.** Kad dodamo AKS, ista komanda može da ode na pogrešan klaster.

## Kad nešto ne radi

Redosled: `get pods`, pa `describe pod` (Events na dnu), pa `logs`.

| Simptom | Čest uzrok | Gde gledati |
| --- | --- | --- |
| ImagePullBackOff | pogrešno ime ili tag, nema prava na registry | `describe pod` |
| CrashLoopBackOff | aplikacija pada pri pokretanju ili liveness proba ne prolazi | `logs --previous` |
| Pending | nema dovoljno resursa na node-u | `describe pod` |
| Running, ali 0/1 READY | readiness proba ne prolazi | `describe pod` |
| Service ne odgovara | selector ne odgovara labeli ili pod nije spreman | `kubectl get endpointslices -n training` |

## Izvori

- [Kubernetes koncepti](https://kubernetes.io/docs/concepts/)
- [kubectl podsetnik](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [AKS dokumentacija](https://learn.microsoft.com/azure/aks/)

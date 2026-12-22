# Osnove Kubernetesa

Praktičan podsetnik uz projekat TodoApi. Dopunjuje se kako prolazimo faze.
Koraci i dnevnik su u fajlu [Steps TODO.md](../Steps%20TODO.md).

## Glavna ideja

Kubernetesu ne govoriš *kako* da nešto uradi, nego *šta želiš da postoji*.
Napišeš u YAML-u „želim 2 kopije aplikacije“, a Kubernetes stalno poredi želju sa stvarnim stanjem i ispravlja razliku.
Zato se obrisan pod koji pripada Deployment-u sam zameni novim.

## Kako su objekti povezani

```
zahtev --> Service --(selector: app=todoapi)--> Pod 1, Pod 2
                                                  ^
Deployment --> ReplicaSet ----- pravi i čuva -----+
                                                  ^
ConfigMap, Secret ----- env varijable ------------+
```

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

## Komande

`-n training` bira namespace. Bez njega komanda gleda namespace iz trenutnog konteksta, obično `default`.

| Šta hoću | Komanda |
| --- | --- |
| Na kom sam klasteru | `kubectl config current-context` |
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

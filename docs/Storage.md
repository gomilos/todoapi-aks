# Storage: gde podaci žive i koliko traju

Beleške sa slajda kursa „Kubernetes for Software Development: Kubernetes Foundations“ (Pluralsight), dopunjene vežbom za lokalni klaster.
Osnovni pojmovi su u [Osnovama Kubernetesa](Kubernetes_osnove.md), a napredak u fajlu [Steps TODO.md](../Steps%20TODO.md#dodatno-storage-lokalno).

## Zašto treba volume

Fajlovi upisani u sam kontejner nestaju kad se kontejner restartuje. **Volume** je folder koji pod montira u kontejner, a njegov tip određuje koliko podaci traju.

U manifestu se navodi na dva mesta, a povezuje ih isto ime:

- `volumes` (na nivou poda): šta je volume i odakle dolazi.
- `volumeMounts` (u kontejneru): u kom folderu se vidi.

## Tipovi volume-a

| Tip | Šta je | Koliko traju podaci | Kod nas |
| --- | --- | --- | --- |
| `emptyDir` | Prazan folder za privremene podatke. Mogu da ga dele kontejneri istog poda | Koliko i pod | U vežbi |
| `persistentVolumeClaim` | Trajan disk, bez detalja o tome gde se nalazi | Nezavisno od poda | U vežbi |
| `configMap` / `secret` | Podešavanja iz klastera kao fajlovi, samo za čitanje | Sadržaj dolazi iz ConfigMap-a ili Secret-a | `configMap` u vežbi, `secret` u [primeru sa MongoDB](#primer-sa-kursa-mongodb-sa-secret-om-i-trajnim-diskom) |
| `hostPath` | Folder sa samog node-a | Ostaju na tom node-u | Samo pojam: nosi bezbednosne rizike i treba ga izbegavati |
| `nfs` | Deljeni mrežni folder | Ostaju na NFS serveru | Samo pojam: traži NFS server koji već radi |
| Cloud | Disk ili deljeni folder kod cloud provajdera | Zavisi od podešavanja | [Na AKS-u](#kasnije-na-aks-u) |

## PVC, PV i StorageClass

```mermaid
flowchart LR
    pod["Pod"] -->|"claimName"| pvc["PVC<br/>zahtev: treba mi 100Mi"]
    pvc -->|"Bound"| pv["PV<br/>stvarni disk"]
    sc["StorageClass<br/>kako se disk pravi"] -.->|"pravi"| pv
```

- **PVC (PersistentVolumeClaim)** je zahtev za diskom: veličina i način pristupa.
- **PV (PersistentVolume)** je disk koji ispunjava taj zahtev.
- **StorageClass** određuje kako PV nastaje. Ako je u PVC-u izostavljen, koristi se podrazumevani. Kod nas je to `hostpath` iz Docker Desktopa.
- **Reclaim policy** kaže šta biva sa diskom kad se PVC obriše: `Delete` briše i disk, a `Retain` ga čuva. Kod nas je `Delete`.

Lokalni StorageClass `hostpath` nije isto što i tip `hostPath`: koristi se preko PVC-a, pa u manifestu poda nema putanje na node-u.

### Načini pristupa

| Način | Ko može da montira disk |
| --- | --- |
| `ReadWriteOnce` | Jedan **node**, za čitanje i pisanje. Više podova na tom node-u može da ga deli |
| `ReadWriteOncePod` | Samo jedan pod |
| `ReadOnlyMany` | Više node-ova, za čitanje |
| `ReadWriteMany` | Više node-ova, za čitanje i pisanje |

## Vežba: šta preživi restart i brisanje

Cilj: upisati isti fajl na tri mesta i videti šta ostaje. Koristi se zaseban probni pod, pa se TodoApi ne menja.

| Gde je fajl | Restart kontejnera | Brisanje poda | Brisanje PVC-a |
| --- | --- | --- | --- |
| Sam kontejner (`/tmp`) | nestaje | nestaje | - |
| `emptyDir` (`/privremeno`) | ostaje | nestaje | - |
| PVC (`/trajno`) | ostaje | ostaje | nestaje |

### Manifest

Sačuvaj kao `k8s/vezbe/storage-demo.yaml`. Folder je odvojen jer `kubectl apply -f k8s/` ne ulazi u podfoldere, pa se vežba ne meša sa aplikacijom.

```yaml
# Zahtev za diskom. StorageClass nije naveden, pa se koristi podrazumevani.
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: storage-demo
  namespace: training
spec:
  # Citanje i pisanje sa jednog node-a (ne "jednog poda").
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 100Mi
---
# Pod bez Deployment-a: kad se obrise, ne vraca se sam.
apiVersion: v1
kind: Pod
metadata:
  name: storage-demo
  namespace: training
spec:
  # Shell ne reaguje na signal za gasenje, pa ne cekamo podrazumevanih 30 sekundi.
  terminationGracePeriodSeconds: 1
  containers:
    - name: shell
      image: busybox:1.37
      # Radi dok ne nastane /tmp/stop. Tada izlazi, a Kubernetes ga restartuje.
      command: ["sh", "-c", "while [ ! -f /tmp/stop ]; do sleep 1; done"]
      volumeMounts:
        - name: privremeno
          mountPath: /privremeno
        - name: trajno
          mountPath: /trajno
        - name: podesavanja
          mountPath: /podesavanja
  volumes:
    - name: privremeno
      emptyDir: {}
    - name: trajno
      persistentVolumeClaim:
        claimName: storage-demo
    # Svaki kljuc iz ConfigMap-a postaje fajl u folderu.
    - name: podesavanja
      configMap:
        name: todoapi-config
```

### Deo 1: tri mesta za isti fajl

1. Proveri kontekst (mora da piše `docker-desktop`), pa manifest kroz dry run.

   ```powershell
   kubectl config current-context
   kubectl apply --dry-run=server -f k8s/vezbe/storage-demo.yaml
   ```

2. Primeni ga i sačekaj da pod bude spreman. Prvi put se `busybox` povlači sa interneta.

   ```powershell
   kubectl apply -f k8s/vezbe/storage-demo.yaml
   kubectl wait --for=condition=Ready pod/storage-demo -n training --timeout=120s
   kubectl get pvc,pv -n training
   ```

   Očekivano: PVC je `Bound`, a PV je nastao sam, iako ga nema u manifestu.

3. Upiši fajl na sva tri mesta i proveri.

   ```powershell
   kubectl exec storage-demo -n training -- sh -c "echo zdravo | tee /tmp/proba.txt /privremeno/proba.txt /trajno/proba.txt"
   kubectl exec storage-demo -n training -- ls /tmp /privremeno /trajno
   ```

   Očekivano: `proba.txt` je u sva tri foldera.

4. Restartuj samo kontejner, pa ponovi proveru.

   ```powershell
   kubectl exec storage-demo -n training -- touch /tmp/stop
   kubectl get pod storage-demo -n training
   kubectl exec storage-demo -n training -- ls /tmp /privremeno /trajno
   ```

   Očekivano: `RESTARTS` je `1`, `/tmp` je prazan, a fajl je i dalje u `/privremeno` i `/trajno`. Ako restart još nije gotov, sačekaj nekoliko sekundi i ponovi poslednje dve komande.

5. Obriši pod i napravi ga ponovo. PVC se ne dira.

   ```powershell
   kubectl delete pod storage-demo -n training
   kubectl apply -f k8s/vezbe/storage-demo.yaml
   kubectl wait --for=condition=Ready pod/storage-demo -n training --timeout=120s
   kubectl exec storage-demo -n training -- ls /tmp /privremeno /trajno
   ```

   Očekivano: `apply` za PVC piše `unchanged`, a fajl je ostao samo u `/trajno`.

### Deo 2: ConfigMap kao fajl

Env varijabla zadržava staru vrednost dok se pod ne zameni. ConfigMap montiran kao folder osvežava se sam, uz kašnjenje. Izuzetak je montiranje preko `subPath`, koje se ne osvežava.

1. Pročitaj trenutnu vrednost.

   ```powershell
   kubectl exec storage-demo -n training -- cat /podesavanja/APP_GREETING
   ```

2. U `k8s/configmap.yaml` promeni `APP_GREETING`, npr. u `"Pozdrav iz fajla"`, sačuvaj i primeni samo taj fajl. Ovu izmenu nemoj da commit-uješ.

   ```powershell
   kubectl apply -f k8s/configmap.yaml
   ```

3. Ponavljaj čitanje dok se vrednost ne promeni, pa uporedi sa env varijablom u TodoApi.

   ```powershell
   kubectl exec storage-demo -n training -- cat /podesavanja/APP_GREETING
   kubectl get pod storage-demo -n training
   kubectl exec deploy/todoapi -n training -- printenv APP_GREETING
   ```

   Očekivano: fajl ima novu vrednost bez novog restarta, a TodoApi i dalje staru.

4. Vrati staru vrednost u fajl, potvrdi da nema razlike u odnosu na git, pa primeni.

   ```powershell
   git diff k8s/configmap.yaml
   kubectl apply -f k8s/configmap.yaml
   ```

### Deo 3: brisanje PVC-a i čišćenje

Prvo se briše pod, jer PVC ne može da nestane dok ga pod koristi.

```powershell
kubectl delete pod storage-demo -n training
kubectl delete pvc storage-demo -n training
kubectl get pvc,pv -n training
```

Očekivano: nema ni PVC-a ni PV-a, pa ni podataka, jer je reclaim policy `Delete`. PV može da nestane nekoliko sekundi kasnije.

### Ako nešto ne radi

| Simptom | Gde gledati |
| --- | --- |
| PVC je `Pending` | `kubectl describe pvc storage-demo -n training` i `kubectl get storageclass` |
| Pod nije `Running` | `kubectl describe pod storage-demo -n training`, Events na dnu |
| Pod stoji u `ContainerCreating` | Proveri da postoji ConfigMap `todoapi-config` i da je PVC `Bound` |

## Primer sa kursa: MongoDB sa Secret-om i trajnim diskom

Primer je rađen na kursu „Kubernetes for Software Development: Kubernetes Foundations“ (Pluralsight). Spaja Secret, ConfigMap, PV/PVC i bazu koja čuva podatke na disku.

- [Uputstvo sa kursa](https://github.com/gomilos/DockerAndKubernetesCourseCode/blob/main/samples/secrets/readme.md)
- [Manifest sa kursa](https://github.com/gomilos/DockerAndKubernetesCourseCode/blob/main/samples/secrets/mongo.deployment.yml)
- [Originalni repo autora kursa](https://github.com/DanWahlin/DockerAndKubernetesCourseCode)

### Šta je u primeru

| Objekat | Uloga |
| --- | --- |
| Secret `db-passwords` | Lozinka baze. Pravi se komandom, pa nije u manifestu |
| ConfigMap `mongo-secrets-env` | Ime baze i korisničko ime |
| StorageClass `local-storage` | `no-provisioner`: ne pravi diskove, pa PV mora da se napiše ručno |
| PV `mongo-pv` | Ručno napisan disk: `hostPath` folder na node-u `docker-desktop` |
| PVC `mongo-pvc` | Zahtev koji se vezuje za taj PV |
| StatefulSet `mongo` | Jedan pod sa stalnim imenom `mongo-0` |

Secret se u podu koristi na dva načina:

- **Kao env varijabla** (`secretKeyRef`): ovako MongoDB dobija lozinku.
- **Kao fajl** u `/etc/db-passwords` (`secret` volume): samo primer, baza ga ne čita. Svaki ključ je jedan fajl, samo za čitanje, a čuva se u memoriji, ne na disku.

### Šta menjamo za naš klaster

| Na kursu | Kod nas | Zašto |
| --- | --- | --- |
| Ručni PV u folderu na Windows-u | PVC sa podrazumevanim StorageClass-om | Dokumentacija MongoDB image-a kaže da na Windows-u i macOS-u baza ne radi sa folderom sa računara. Na problem upozorava i uputstvo sa kursa |
| `image: mongo` | `image: mongo:8.0` | Bez taga se podrazumeva `latest` |
| Bez namespace-a | `training` | Da vežba bude uz ostale |
| `serviceName: mongo`, a Service ne postoji | Dodat headless Service `mongo` | StatefulSet ga traži za mrežna imena podova |
| Korisničko ime iz ConfigMap-a | Upisano u manifest | ConfigMap je već vežban, pa je primer kraći |

Reclaim policy je zato `Delete`, a ne `Retain` kao na kursu: brisanje PVC-a briše i podatke.

**Uz korak 7 u uputstvu sa kursa:** PV je posle brisanja poda i dalje `Bound` zato što PVC još postoji, a ne zbog `Retain`. `Retain` se vidi tek kad se obriše PVC: PV tada prelazi u `Released`, a podaci ostaju.

### Prilagođen manifest

Sačuvaj kao `k8s/vezbe/mongo-demo.yaml`.

```yaml
# Disk za bazu. PV pravi podrazumevani StorageClass.
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: mongo-pvc
  namespace: training
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests:
      storage: 1Gi
---
# Headless Service (clusterIP: None): daje podu stalno mrezno ime.
apiVersion: v1
kind: Service
metadata:
  name: mongo
  namespace: training
spec:
  clusterIP: None
  selector:
    app: mongo
  ports:
    - port: 27017
---
# StatefulSet: pod uvek ima isto ime (mongo-0), i kad se zameni.
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: mongo
  namespace: training
spec:
  serviceName: mongo
  replicas: 1
  selector:
    matchLabels:
      app: mongo
  template:
    metadata:
      labels:
        app: mongo
    spec:
      containers:
        - name: mongo
          image: mongo:8.0
          ports:
            - containerPort: 27017
          env:
            - name: MONGO_INITDB_ROOT_USERNAME
              value: admin
            # Lozinka iz Secret-a. Secret mora da postoji pre poda.
            - name: MONGO_INITDB_ROOT_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: db-passwords
                  key: db-password
          volumeMounts:
            - name: podaci
              mountPath: /data/db
            # Samo primer: isti Secret kao fajl. Baza ga ne cita.
            - name: tajne
              mountPath: /etc/db-passwords
              readOnly: true
      volumes:
        - name: podaci
          persistentVolumeClaim:
            claimName: mongo-pvc
        - name: tajne
          secret:
            secretName: db-passwords
```

### Koraci za MongoDB

1. Proveri kontekst (mora da piše `docker-desktop`) i napravi Secret. Koristi samo izmišljenu lozinku: komanda ostaje u istoriji terminala.

   ```powershell
   kubectl config current-context
   kubectl create secret generic db-passwords -n training --from-literal=db-password=probna-lozinka-123
   ```

2. Proveri manifest, primeni ga i sačekaj bazu. Prvi put se povlači image, pa može da potraje.

   ```powershell
   kubectl apply --dry-run=server -f k8s/vezbe/mongo-demo.yaml
   kubectl apply -f k8s/vezbe/mongo-demo.yaml
   kubectl rollout status statefulset/mongo -n training
   kubectl get pods,pvc -n training
   ```

   Očekivano: pod `mongo-0` je `1/1`, a PVC `mongo-pvc` je `Bound`.

3. Pogledaj Secret kao fajl. Ispisuje lozinku, pa ovo radi samo sa probnom vrednošću.

   ```powershell
   kubectl exec mongo-0 -n training -- cat /etc/db-passwords/db-password
   ```

4. Prijavi se u bazu. `mongosh` traži lozinku iz koraka 1. Ako veza još nije moguća, sačekaj nekoliko sekundi.

   ```powershell
   kubectl exec -it mongo-0 -n training -- mongosh -u admin
   ```

   Zatim u `mongosh` upiši jedan zapis i izađi:

   ```javascript
   use proba
   db.stavke.insertOne({ naslov: "Prezivela brisanje poda" })
   db.stavke.find()
   exit
   ```

5. Obriši pod i sačekaj zamenu.

   ```powershell
   kubectl delete pod mongo-0 -n training
   kubectl rollout status statefulset/mongo -n training
   kubectl get pods -n training
   ```

   Očekivano: novi pod ima isto ime, `mongo-0`. Kod Deployment-a bi ime bilo drugačije.

6. Ponovo se prijavi kao u koraku 4 i proveri zapis.

   ```javascript
   use proba
   db.stavke.find()
   exit
   ```

   Očekivano: zapis je i dalje tu, jer je na PVC-u. Todo stavke u TodoApi bi u istoj situaciji nestale.

7. Očisti. Secret nije u manifestu, pa se briše posebno.

   ```powershell
   kubectl delete -f k8s/vezbe/mongo-demo.yaml
   kubectl delete secret db-passwords -n training
   kubectl get pvc,pv -n training
   ```

   Očekivano: nema ni `mongo-pvc` ni njegovog PV-a.

**Zamka sa lozinkom:** korisnik i lozinka se postavljaju samo kad je folder sa podacima prazan. Ako kasnije promeniš Secret, a PVC ostane, baza i dalje prima staru lozinku.

## Kasnije, na AKS-u

PVC ostaje skoro isti, a menja se StorageClass:

| StorageClass | Azure resurs | Pristup |
| --- | --- | --- |
| `managed-csi` | Azure Disk | `ReadWriteOnce` |
| `azurefile-csi` | Azure Files | I `ReadWriteMany`, za podove na više node-ova |

- **Stari tipovi** `azureDisk` i `azureFile` uklonjeni su iz Kubernetesa (v1.27 i v1.30). Zamenili su ih CSI drajveri, koje ove klase koriste.
- **Troškovi:** iza PVC-a nastaje pravi Azure resurs. Zato se na kraju vežbe briše i PVC, a ne samo pod.
- **StatefulSet sa više replika,** gde svaki pod dobija svoj disk, može da bude sledeća vežba. Primer sa MongoDB ima samo jednu.

## Izvori

- [Tipovi volume-a](https://kubernetes.io/docs/reference/storage/volume-types/)
- [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Dynamic Volume Provisioning](https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/)
- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [StatefulSets](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [MongoDB image: podešavanja i ograničenja](https://hub.docker.com/_/mongo)
- [Storage na AKS-u](https://learn.microsoft.com/azure/aks/concepts-storage)

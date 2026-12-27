# Deployment opcije: nova verzija bez prekida rada

Beleške sa slajdova kursa, dopunjene primerima iz projekta TodoApi.
Osnovni pojmovi su u [Osnovama Kubernetesa](Kubernetes_osnove.md), a plan vežbi u fajlu [Steps TODO.md](../Steps%20TODO.md#dodatno-deployment-opcije-lokalno).

## Šta je zero-downtime deployment

**Zero-downtime deployment** znači da nova verzija aplikacije stiže u produkciju, a korisnici ne osete prekid.
U Kubernetesu to znači da se podovi zamenjuju tako da uvek postoji neki koji prima zahteve.

## Šta se u čemu nalazi

```mermaid
flowchart TB
    subgraph d["Deployment: verzija, broj replika, rollout"]
        subgraph rs["ReplicaSet: održava broj podova"]
            subgraph p["Pod: najmanja jedinica koju Kubernetes pokreće"]
                c["Kontejner: aplikacija"]
            end
        end
    end
```

Nova verzija image-a menja šablon poda, pa Deployment pravi **novi ReplicaSet** sa novim podovima.

## Pregled opcija

| Opcija | Ukratko | Ko prima zahteve tokom promene | Kako se vraća |
| --- | --- | --- | --- |
| Rolling update | Podovi se menjaju postepeno | Stara i nova verzija | `kubectl rollout undo` |
| Blue-green | Dva kompletna okruženja, saobraćaj se prebacuje odjednom | Samo jedna verzija | Selector Service-a se vrati na staru |
| Canary | Nova verzija prvo dobija mali deo saobraćaja | Obe, u zadatom odnosu | Canary se obriše ili svede na 0 replika |
| Rollback | Povratak na prethodnu reviziju | Zavisi od opcije iznad | Nije posebna isporuka, nego izlaz kad nova verzija ne valja |

Kubernetes ima ugrađen rolling update. Blue-green i canary se prave od običnih objekata: dva Deployment-a, labele i Service.

## Rolling update

```mermaid
flowchart LR
    subgraph k1["1. Početak"]
        a1["v1"]
        a2["v1"]
    end
    subgraph k2["2. Dodat novi pod"]
        b1["v1"]
        b2["v1"]
        b3["v2"]
    end
    subgraph k3["3. Uklonjen jedan stari, dodat novi"]
        c1["v1"]
        c2["v2"]
        c3["v2"]
    end
    subgraph k4["4. Kraj"]
        e1["v2"]
        e2["v2"]
    end
    k1 --> k2 --> k3 --> k4
```

Ovo je podrazumevana strategija i nju već koristimo. Tempo određuju dva podešavanja:

| Podešavanje | Značenje | Podrazumevano | Kod nas, za 2 replike |
| --- | --- | --- | --- |
| `maxSurge` | Koliko podova sme da bude viška | 25%, zaokružuje se naviše | 1 |
| `maxUnavailable` | Koliko podova sme da bude nedostupno | 25%, zaokružuje se naniže | 0 |

- **Readiness proba je ključna:** Service šalje zahteve novom podu tek kad je spreman. Bez probe bi pod važio za spreman čim se kontejner pokrene.
- **Dve verzije rade istovremeno,** pa API i podaci moraju da odgovaraju i staroj i novoj.
- **Druga strategija je `Recreate`:** prvo se gase svi stari podovi, pa se prave novi. Tu prekid postoji.

## Blue-green

```mermaid
flowchart LR
    u["Korisnici"] --> s["Service<br/>selector: version = blue"]
    s -->|"sav saobraćaj"| b["Deployment blue<br/>v1"]
    s -.->|"posle promene selectora"| g["Deployment green<br/>v2"]
    t["Test Service"] -.->|"provera pre prebacivanja"| g
```

1. Radi `blue` (v1) i prima sav saobraćaj.
2. Pored njega se pokrene `green` (v2) i proveri preko posebnog, test Service-a.
3. Selector glavnog Service-a se promeni sa `blue` na `green`.
4. Ako nešto ne valja, selector se vrati na `blue`, koji i dalje radi.

**Cena:** dok postoje oba okruženja, troši se približno duplo više resursa.

## Canary

```mermaid
flowchart LR
    u["Korisnici"] --> s["Service<br/>selector: app = todoapi"]
    s -->|"oko 75%"| st["Deployment stable<br/>v1, 3 replike"]
    s -->|"oko 25%"| ca["Deployment canary<br/>v2, 1 replika"]
```

1. Pored stabilne verzije (`track: stable`) pokrene se mali Deployment nove (`track: canary`).
2. Service bira samo zajedničku labelu `app`, bez `track`, pa šalje zahteve i jednima i drugima.
3. Prate se greške i logovi nove verzije.
4. Ako je sve u redu, nova verzija ide i u stabilni Deployment, a canary se uklanja.

**Odnos je približan:** zavisi od broja podova. Za tačan procenat treba nešto što deli saobraćaj po težini, npr. `HTTPRoute` iz Gateway API-ja.

## Rollback

`kubectl rollout undo` vraća prethodnu reviziju Deployment-a. To smo već isprobali, a detalji su u odeljku [Rollout i rollback](Kubernetes_osnove.md#rollout-i-rollback).

## Kad koju izabrati

- **Rolling update:** podrazumevan izbor, kad stara i nova verzija mogu da rade zajedno.
- **Blue-green:** kad ne smeju da rade zajedno, ili kad je važno da povratak bude brz.
- **Canary:** kad rizik treba proveriti na malom delu pravih korisnika.

## Na šta paziti u TodoApi

- **Todo stavke se gube** pri svakoj zameni podova, jer su u memoriji. Aplikacija radi bez prekida, ali podaci nisu sačuvani.
- **`port-forward` nije dobar za proveru:** drži se jednog poda, pa ne pokazuje raspodelu na canary ni prebacivanje na green. Zahteve treba slati iz klastera, na ime Service-a.
- **Selector Deployment-a ne može da se menja.** Naš traži samo `app: todoapi`, a za blue-green i canary svaki Deployment treba da ima svoju dodatnu labelu (`version` ili `track`). Zato će za vežbu trebati posebni manifesti.

## Kurs

[Kubernetes for Software Development: Deploying Your Code](https://app.pluralsight.com/ilx/video-courses/kubernetes-software-development-deploying-code/course-overview), Dan Wahlin, Pluralsight (potrebna prijava).
Deo je putanje „Kubernetes for Software Development“.

| Modul | Trajanje | Veza sa projektom |
| --- | --- | --- |
| 1. Kubernetes Deployments Overview | 26m 59s | Ponavljanje faze 1 |
| 2. Performing Rolling Update Deployments | 22m 57s | Rollout i rollback iz faze 2, uz `maxSurge` i `maxUnavailable` |
| 3. Performing Canary Deployments | 14m 19s | Nova vežba |
| 4. Performing Blue-green Deployments | 19m 50s | Nova vežba |
| 5. Running Jobs and CronJobs | 24m 44s | Novi pojam: zadaci koji se izvrše i završe, jednom ili po rasporedu |

## Izvori

- Slajdovi „Zero-downtime deployments“ i „Deployment Options“ sa Pluralsight kursa
- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Rolling update: podešavanje](https://kubernetes.io/docs/tasks/run-application/update-deployment-rolling/)
- [Canary deployments](https://kubernetes.io/docs/concepts/workloads/management/#canary-deployments)
- [Blue-green na Kubernetesu (blog iz 2018, princip i dalje važi)](https://kubernetes.io/blog/2018/04/30/zero-downtime-deployment-kubernetes-jenkins/)
- [Canary tutorijal sa labelama `track`](https://kubernetes.io/docs/tutorials/stateless-application/canary-deployment/)
- [HTTP traffic splitting u Gateway API-ju](https://gateway-api.sigs.k8s.io/guides/user-guides/traffic-splitting/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)

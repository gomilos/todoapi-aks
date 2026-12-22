# Dnevnik izmena

Šta je urađeno i zašto. Najnoviji datum i najnoviji unos idu na vrh.
Plan po fazama i tabela odluka su u fajlu [Steps TODO.md](Steps%20TODO.md).

Ako je nešto zapelo ili smo nešto naučili, ispod tabele za taj dan ide red **Zapelo:** ili **Naučeno:**.

## 2026-12-22

| Šta | Zašto |
| --- | --- |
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

## 2026-12-21

| Šta | Zašto |
| --- | --- |
| Napravljeni `Steps TODO.md` i `docs/Kubernetes_osnove.md` | Da se vidi dokle smo stigli i da pojmovi i komande budu na jednom mestu |
| Napravljen javni repo i prvi commit | Kod, manifesti i pipeline su zajedno, odvojeni od materijala sa kurseva |
| Pregledani aplikacija, Dockerfile i alati; lokalni klaster radi na verziji 1.36.1 | Da potvrdimo da je osnova ispravna pre rada sa Kubernetesom |

# Figure dei risultati

Questa pagina raccoglie le figure dei risultati per i tre aeroporti. Per Roma-Fiumicino, l'aeroporto più grande, sono stati eseguiti solo gli algoritmi evolutivi, perché i tempi di calcolo delle scalarizzazioni crescono troppo con la dimensione del problema. Clicca su un'immagine per vederla a dimensione piena.

[Trapani-Birgi](#trapani-birgi-lict) · [Catania-Fontanarossa](#catania-fontanarossa-licc) · [Roma-Fiumicino](#roma-fiumicino-lirf)

## Come leggere le figure

- **Soluzioni non dominate.** Ogni linea è una soluzione non dominata, disegnata in coordinate parallele sui sette obiettivi normalizzati (0 = valore ideale, 1 = valore anti-ideale). In rosso c'è la soluzione di compromesso, cioè quella più vicina al vettore ideale.
- **Archivio.** Il numero di soluzioni non dominate nell'archivio durante l'esecuzione: generazione per generazione negli algoritmi evolutivi, problema per problema nelle scalarizzazioni.
- **Popolazione finale** (solo algoritmi evolutivi). Le soluzioni non dominate della popolazione all'ultima generazione, senza l'archivio esterno.
- **Indicatori.** Per ogni metodo: numero di punti (n), frazione di punti non dominati dagli altri metodi (NOS, meglio se alta), spaziatura (SP, meglio se bassa) e ipervolume relativo (HI_rel, meglio se alto). La stella è la scalarizzazione di Chebyshev, eseguita una volta sola; i punti sono le esecuzioni dei metodi stocastici con semi diversi.
- **Indicatore ε.** La mappa riporta, per ogni coppia di metodi A e B, la media sui semi di I_ε(A, B), con la deviazione standard tra parentesi: più il valore è piccolo, meglio l'insieme A copre l'insieme B. Il grafico a coppie mostra lo stesso confronto seme per seme e conta in quanti semi è migliore ciascun metodo.
- **Versioni `tol` e `ott`.** I confronti che includono le scalarizzazioni esistono in due versioni: `tol` usa anche le soluzioni delle scalarizzazioni non certificate ottime ma con gap relativo entro il 5% (o gap assoluto entro 0,02), `ott` solo quelle con ottimalità certificata da CPLEX.

## Trapani-Birgi (LICT)

10 coppie di voli, 9 stand.

### Confronto tra i metodi

| Indicatori, versione `tol` | Indicatori, versione `ott` |
| --- | --- |
| <img src="Trapani/confronto_indicatori_tol.png" width="100%"> | <img src="Trapani/confronto_indicatori_ott.png" width="100%"> |

| Indicatori dei soli algoritmi evolutivi, `tol` | Indicatori dei soli algoritmi evolutivi, `ott` |
| --- | --- |
| <img src="Trapani/confronto_indicatori_evolutivi_tol.png" width="100%"> | <img src="Trapani/confronto_indicatori_evolutivi_ott.png" width="100%"> |

| Indicatore ε, mappa `tol` | Indicatore ε, mappa `ott` |
| --- | --- |
| <img src="Trapani/confronto_epsilon_mappa_tol.png" width="100%"> | <img src="Trapani/confronto_epsilon_mappa_ott.png" width="100%"> |

| Indicatore ε, coppie `tol` | Indicatore ε, coppie `ott` |
| --- | --- |
| <img src="Trapani/confronto_epsilon_coppie_tol.png" width="100%"> | <img src="Trapani/confronto_epsilon_coppie_ott.png" width="100%"> |

### NSGA-II

<img src="Trapani/NSGA2_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Trapani/NSGA2_archivio.png" width="100%"> | <img src="Trapani/NSGA2_popolazione.png" width="100%"> |

### MOEA/D

<img src="Trapani/MOEAD_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Trapani/MOEAD_archivio.png" width="100%"> | <img src="Trapani/MOEAD_popolazione.png" width="100%"> |

### SMS-EMOA

<img src="Trapani/SMSEMOA_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Trapani/SMSEMOA_archivio.png" width="100%"> | <img src="Trapani/SMSEMOA_popolazione.png" width="100%"> |

### Scalarizzazione di Chebyshev aumentata

| Soluzioni non dominate | Archivio |
| --- | --- |
| <img src="Trapani/Chebyshev_frontiera.png" width="100%"> | <img src="Trapani/Chebyshev_archivio.png" width="100%"> |

### Metodo degli ε-vincoli

| Soluzioni non dominate | Archivio |
| --- | --- |
| <img src="Trapani/EpsVincoli_frontiera.png" width="100%"> | <img src="Trapani/EpsVincoli_archivio.png" width="100%"> |

## Catania-Fontanarossa (LICC)

141 coppie di voli, 40 stand.

### Confronto tra i metodi

| Indicatori, versione `tol` | Indicatori, versione `ott` |
| --- | --- |
| <img src="Catania/confronto_indicatori_tol.png" width="100%"> | <img src="Catania/confronto_indicatori_ott.png" width="100%"> |

| Indicatori dei soli algoritmi evolutivi, `tol` | Indicatori dei soli algoritmi evolutivi, `ott` |
| --- | --- |
| <img src="Catania/confronto_indicatori_evolutivi_tol.png" width="100%"> | <img src="Catania/confronto_indicatori_evolutivi_ott.png" width="100%"> |

| Indicatore ε, mappa `tol` | Indicatore ε, mappa `ott` |
| --- | --- |
| <img src="Catania/confronto_epsilon_mappa_tol.png" width="100%"> | <img src="Catania/confronto_epsilon_mappa_ott.png" width="100%"> |

| Indicatore ε, coppie `tol` | Indicatore ε, coppie `ott` |
| --- | --- |
| <img src="Catania/confronto_epsilon_coppie_tol.png" width="100%"> | <img src="Catania/confronto_epsilon_coppie_ott.png" width="100%"> |

### NSGA-II

<img src="Catania/NSGA2_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Catania/NSGA2_archivio.png" width="100%"> | <img src="Catania/NSGA2_popolazione.png" width="100%"> |

### MOEA/D

<img src="Catania/MOEAD_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Catania/MOEAD_archivio.png" width="100%"> | <img src="Catania/MOEAD_popolazione.png" width="100%"> |

### SMS-EMOA

<img src="Catania/SMSEMOA_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Catania/SMSEMOA_archivio.png" width="100%"> | <img src="Catania/SMSEMOA_popolazione.png" width="100%"> |

### Scalarizzazione di Chebyshev aumentata

| Soluzioni non dominate | Archivio |
| --- | --- |
| <img src="Catania/Chebyshev_frontiera.png" width="100%"> | <img src="Catania/Chebyshev_archivio.png" width="100%"> |

### Metodo degli ε-vincoli

| Soluzioni non dominate | Archivio |
| --- | --- |
| <img src="Catania/EpsVincoli_frontiera.png" width="100%"> | <img src="Catania/EpsVincoli_archivio.png" width="100%"> |

## Roma-Fiumicino (LIRF)

572 coppie di voli, 144 stand. Solo algoritmi evolutivi.

### Confronto tra i metodi

<img src="Roma/confronto_indicatori.png" width="100%">

| Indicatore ε, mappa | Indicatore ε, coppie |
| --- | --- |
| <img src="Roma/confronto_epsilon_mappa.png" width="100%"> | <img src="Roma/confronto_epsilon_coppie.png" width="100%"> |

### NSGA-II

<img src="Roma/NSGA2_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Roma/NSGA2_archivio.png" width="100%"> | <img src="Roma/NSGA2_popolazione.png" width="100%"> |

### MOEA/D

<img src="Roma/MOEAD_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Roma/MOEAD_archivio.png" width="100%"> | <img src="Roma/MOEAD_popolazione.png" width="100%"> |

### SMS-EMOA

<img src="Roma/SMSEMOA_frontiera.png" width="100%">

| Archivio | Popolazione finale |
| --- | --- |
| <img src="Roma/SMSEMOA_archivio.png" width="100%"> | <img src="Roma/SMSEMOA_popolazione.png" width="100%"> |

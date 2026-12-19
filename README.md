# Assegnazione multiobiettivo degli stand aeroportuali (ASAP)

Codice MATLAB della mia tesi di laurea magistrale in Matematica, indirizzo Ricerca Operativa, all'Università degli Studi di Catania (anno accademico 2025-2026). Il titolo della tesi è *Ottimizzazione multiobiettivo per l'assegnazione di stand aeroportuali*; la relatrice è la prof.ssa Laura R. M. Scrimali.

Il codice risolve l'Airport Stand Allocation Problem (ASAP) con sette obiettivi, su dati reali degli aeroporti di Trapani, Catania e Roma-Fiumicino. Mette a confronto due metodi di scalarizzazione, risolti con CPLEX, e tre algoritmi evolutivi: NSGA-II, MOEA/D e SMS-EMOA.

> **English summary.** MATLAB code from my MSc thesis in Mathematics (Operations Research, University of Catania, 2026). It solves the multi-objective Airport Stand Allocation Problem (ASAP), with seven objectives, on real data from three Italian airports of increasing size: Trapani, Catania and Rome-Fiumicino. Two scalarization methods (augmented Chebyshev and ε-constraint, solved with IBM CPLEX on an exact integer reformulation, applied to Trapani and Catania) are compared with three evolutionary algorithms implemented in MATLAB (NSGA-II, MOEA/D, SMS-EMOA, applied to all three airports) using quality indicators over 30 seeds. Code and comments are in Italian.

[Il problema](#il-problema) · [Il modello](#il-modello) · [Casi studio](#casi-studio) · [Metodi](#metodi) · [Risultati](#risultati) · [Come si usa](#come-si-usa) · [Struttura del repository](#struttura-del-repository)

## Il problema

Ogni coppia di voli va assegnata a uno stand di sosta. Una coppia di voli è l'arrivo di un aeromobile abbinato alla sua partenza successiva; se nella giornata c'è solo l'arrivo o solo la partenza, si parla di sosta incompleta.

Un'assegnazione deve rispettare vincoli di compatibilità, occupazione e manovra, e si valuta con sette obiettivi che riguardano costi, tempi, preferenze delle compagnie e interferenze sul piazzale. Gli obiettivi sono in conflitto, quindi nessuna assegnazione è la migliore per tutti: si cerca un insieme di soluzioni non dominate, che approssima la frontiera di Pareto, e tra queste si sceglie un compromesso.

## Il modello

Il modello prende spunto dalla formulazione lineare binaria a sei obiettivi di Hegyi e Csonka (2023) e la estende con sette obiettivi, le soste incomplete, il vincolo sugli stand adiacenti e le piazzole sovrapposte oltre la configurazione MARS.

La variabile binaria $x_{v,s}$ vale 1 se la coppia di voli $v$ è assegnata allo stand $s$, 0 altrimenti. Dagli orari e dai tempi di rullaggio si ricavano, per ogni $v$ e $s$:

- $I_{v,s}$, l'intervallo di occupazione dello stand, dall'inizio della manovra di ingresso alla fine di quella di uscita, tempi cuscinetto compresi;
- $M_{v,s} \subseteq I_{v,s}$, le finestre di manovra, una in ingresso e una in uscita.

Nelle soste incomplete c'è una sola finestra di manovra e la durata della sosta è stimata come minimo tecnico più 30 minuti.

### Vincoli

Un'assegnazione è ammissibile se, per ogni $v \ne u$ e per ogni $s$ e $s'$, valgono:

```math
\begin{array}{llr}
\displaystyle\sum_{s} x_{v,s} = 1 & & (1) \\[8pt]
w_v\, x_{v,s} \le W_s, & \lvert \mathrm{sch}_v - \mathrm{SCH}_s \rvert\, x_{v,s} \le 1 & (2) \\[8pt]
x_{v,s} + x_{u,s'} \le 1 & \text{se } I_{v,s} \cap I_{u,s'} \ne \varnothing \text{ e } s' \in \{s\} \cup P(s) & (3) \\[8pt]
x_{v,s} + x_{u,s'} \le 1 & \text{se } M_{v,s} \cap M_{u,s'} \ne \varnothing \text{ e } s' \in A_{\mathrm{adj}}(s) & (4)
\end{array}
```

1. **Assegnamento**: ogni coppia di voli occupa un solo stand.
2. **Compatibilità**: l'apertura alare $w_v$ dell'aeromobile non supera il limite $W_s$ dello stand, e lo stand ammette il regime doganale del volo ($\mathrm{sch}_v$ vale −1 per i voli Schengen e 1 per i non-Schengen; $\mathrm{SCH}_s$ vale 0 se lo stand li accetta entrambi).
3. **Non sovrapposizione**: su uno stand sosta un solo aeromobile alla volta; lo stesso vale per le piazzole sovrapposte $P(s)$, cioè le configurazioni MARS e le file alternative dello stesso piazzale.
4. **Rullaggio**: su stand fisicamente adiacenti, $A_{\mathrm{adj}}(s)$, non avvengono manovre contemporanee.

### Funzioni obiettivo

I primi sei obiettivi sono lineari, $f_k(x) = \sum_{v,s} c_{v,s}^{(k)} x_{v,s}$, con i coefficienti indicati nella tabella.

| Obiettivo | Significato | Coefficiente $c_{v,s}^{(k)}$ | Verso |
| --- | --- | --- | --- |
| $f_1$ | costo di stazionamento: quota fissa e scaglioni di 30 minuti oltre la prima ora | $c_{\mathrm{fix},s} + c_{\mathrm{30m},s} \cdot \lceil \max(0, \Delta T_v - 60) / 30 \rceil$ | min |
| $f_2$ | costo del servizio bus verso le piazzole remote | $c_{h,s}$ | min |
| $f_3$ | costo della manovra di uscita (power-out o push-back) | $c_{l,s}$ | min |
| $f_4$ | tempo a piedi per raggiungere il terminal | $t_{\mathrm{wt},s} = d_s / 80$ | min |
| $f_5$ | tempo di rullaggio in ingresso e in uscita | $t_{\mathrm{st},s} = \tau_{\mathrm{in},s} + \theta_{\mathrm{out},s}$ | min |
| $f_6$ | gradimento delle compagnie aeree per gli stand assegnati | $c_{\mathrm{pr},v,s}$ | max |
| $f_7$ | interferenze di piazzale tra stand dello stesso gruppo operativo | quadratica, vedi sotto | min |

Qui $\Delta T_v$ è la durata della sosta in minuti e $d_s$ la distanza dal terminal in metri, percorsa a 80 metri al minuto; il gradimento $c_{\mathrm{pr},v,s}$ dipende dal tipo di compagnia (tradizionale o low-cost) e dalla modalità di imbarco dello stand. I simboli sono gli stessi dei file in `dati/`.

L'obiettivo $f_7$ è quadratico, perché dipende da coppie di assegnazioni. Per ogni coppia di aeromobili su stand diversi dello stesso gruppo operativo $G(s)$ conta i minuti di manovra contemporanea:

```math
f_7(x) = \sum_{v \lt u}\ \sum_{s}\ \sum_{s' \in G(s) \setminus \{s\}} \lvert M_{v,s} \cap M_{u,s'} \rvert\; x_{v,s}\, x_{u,s'}
```

Tra stand adiacenti le manovre contemporanee sono già vietate dal vincolo (4). Tra gli altri stand del gruppo sono ammesse, ma vengono misurate e minimizzate.

### Normalizzazione

Costi, tempi e preferenze hanno unità di misura diverse, quindi ogni obiettivo è normalizzato con il metodo min-max:

```math
\bar{f}_k(x) = \frac{f_k(x) - z_k^{\mathrm{id}}}{z_k^{\mathrm{anti}} - z_k^{\mathrm{id}}}
```

Il vettore ideale $z^{\mathrm{id}}$ e il vettore anti-ideale $z^{\mathrm{anti}}$ contengono il valore migliore e il valore peggiore di ogni obiettivo tra le assegnazioni ammissibili. Questi due vettori di riferimento si ottengono risolvendo con CPLEX 14 problemi a obiettivo singolo per aeroporto (minimo e massimo di ogni obiettivo), con `calcola_riferimenti.m` e `ideale_antiideale_cplex.m`. A Catania e Roma alcuni valori sono approssimati, perché il problema non è stato chiuso all'ottimo.

## Casi studio

Il modello è applicato a tre aeroporti di dimensione crescente, con i voli di domenica 8 novembre 2026.

| Aeroporto | Stand | Coppie di voli | Variabili binarie | Obiettivi |
| --- | ---: | ---: | ---: | ---: |
| Trapani-Birgi (LICT) | 9 | 10 | 90 | 6 |
| Catania-Fontanarossa (LICC) | 40 | 141 | 5.640 | 7 |
| Roma-Fiumicino (LIRF) | 144 | 572 | 82.368 | 7 |

Le coppie di voli comprendono le soste incomplete. A Trapani $f_3$ è costante, perché tutte le piazzole sono in self-manoeuvring, e viene escluso: i metodi lavorano sugli altri 6 obiettivi.

I voli sono ricavati dai siti ufficiali dei tre aeroporti. Le caratteristiche degli stand vengono dall'AIP Italia (carte di parcheggio) e dai regolamenti di scalo; le distanze dal terminal sono stimate dalle planimetrie dei piazzali. Le durate delle manovre sono ipotesi di modello, fissate in base alla posizione di ogni stand; anche i parametri di costo sono ipotesi di modello, uguali per i tre aeroporti ed espressi in unità monetarie.

La cartella `dati/` contiene un file Excel per ogni aeroporto (fogli `Rotazioni`, `Stand_Dettaglio`, `Preferenze` e altri) e il file `Vettori_ideale_antiideale_ASAP.xlsx` con i vettori di riferimento usati per la normalizzazione.

## Metodi

### Scalarizzazioni

Sono applicate a Trapani e Catania (cartella `scalarizzazione/`). Il problema è riscritto in forma lineare intera esatta: i vincoli (3) e (4) diventano vincoli a cricche e $f_7$ è linearizzata per segmenti temporali. Ogni problema è risolto con il branch-and-bound di CPLEX, con un limite di 90 secondi.

- **Chebyshev aumentata**: un problema per ogni vettore di una griglia regolare di pesi (56 a Trapani, 84 a Catania); il metodo è deterministico ed è eseguito una volta per aeroporto.
- **ε-vincoli**: altrettanti vettori di soglie estratti a caso, con potature esatte che chiudono alcuni problemi senza chiamare CPLEX.

### Algoritmi evolutivi

I tre algoritmi appartengono a famiglie diverse: NSGA-II si basa sulla dominanza di Pareto, SMS-EMOA su un indicatore di qualità, l'ipervolume, e MOEA/D sulla decomposizione in sottoproblemi scalari. Sono applicati ai tre aeroporti (cartelle `nsga2/`, `smsemoa/`, `moead/`) con circa 30.000 valutazioni ciascuno. Per un confronto alla pari usano gli stessi operatori, adattati al problema:

- **codifica**: ogni coppia di voli ha uno stand scelto tra quelli compatibili, quindi i vincoli (1) e (2) valgono per costruzione;
- **popolazione iniziale**: un'euristica greedy assegna le coppie di voli in ordine cronologico, usando per ogni individuo pesi diversi sugli obiettivi;
- **ricombinazione a taglio temporale**: le soste iniziate prima di un istante scelto a caso prendono lo stand dal primo genitore, le altre dal secondo, così i nuovi conflitti nascono solo a cavallo del taglio;
- **mutazione e riparazione**: in media due coppie di voli sono riassegnate a caso; poi le coppie in conflitto passano, una alla volta, allo stand con meno conflitti;
- **dominanza vincolata e archivio**: le soluzioni ammissibili precedono sempre le altre; un archivio esterno illimitato conserva tutte le non dominate trovate, senza influire sulla ricerca.

Ogni algoritmo ha poi le sue particolarità:

- **NSGA-II** scarta le soluzioni ripetute prima della selezione, perché le copie tendono a riempire la popolazione.
- **MOEA/D** ha un sottoproblema di Chebyshev aumentata per ogni vettore della griglia di pesi a due strati di Deb e Jain (2014), 147 a Trapani e 238 a Catania e Roma, e sceglie genitori e sostituzioni come in Li e Zhang (2009). Ogni nuova soluzione è migliorata con due passi di ricerca locale, non contati tra le valutazioni: ciascuno sposta una coppia di voli sullo stand libero migliore per il sottoproblema.
- **SMS-EMOA** genera una soluzione alla volta ed elimina quella che contribuisce meno all'ipervolume. I contributi sono esatti; a ogni passo si ricalcolano solo quelli che possono essere cambiati.

### Confronto dei metodi

Il confronto (cartella `indicatori/`) è fatto su 30 semi, appaiando seme per seme i metodi stocastici, con box plot e tabelle LaTeX. Gli indicatori sono il numero di punti (n), la frazione di punti non dominati dagli altri metodi (NOS), la spaziatura (SP), l'ipervolume relativo (HI<sub>rel</sub>) e l'indicatore ε-binario. NOS e HI<sub>rel</sub> sono migliori se alti, SP e l'indicatore ε-binario se bassi.

Lo script `scegli_compromesso.m` aiuta poi a scegliere l'assegnazione da usare tra quelle non dominate.

## Risultati

Nessun metodo è il migliore su tutti e tre gli aeroporti: la scelta dipende dalla dimensione dell'istanza.

<table>
  <tr>
    <th rowspan="2" align="left">Metodo</th>
    <th colspan="2">Trapani</th>
    <th colspan="2">Catania</th>
    <th colspan="2">Roma</th>
  </tr>
  <tr>
    <th>HI<sub>rel</sub></th><th>tempo (s)</th>
    <th>HI<sub>rel</sub></th><th>tempo (s)</th>
    <th>HI<sub>rel</sub></th><th>tempo (s)</th>
  </tr>
  <tr>
    <td>Chebyshev aumentata</td>
    <td align="right">0,4001</td><td align="right">11,0</td>
    <td align="right"><b>0,4893</b></td><td align="right">7.606,1</td>
    <td align="right">–</td><td align="right">–</td>
  </tr>
  <tr>
    <td>ε-vincoli</td>
    <td align="right">0,2917</td><td align="right">8,0</td>
    <td align="right">0,2720</td><td align="right">6.748,6</td>
    <td align="right">–</td><td align="right">–</td>
  </tr>
  <tr>
    <td>NSGA-II</td>
    <td align="right"><b>0,4257</b></td><td align="right"><b>3,1</b></td>
    <td align="right">0,4035</td><td align="right"><b>37,1</b></td>
    <td align="right">0,3040</td><td align="right"><b>379,2</b></td>
  </tr>
  <tr>
    <td>MOEA/D</td>
    <td align="right"><b>0,4257</b></td><td align="right">7,9</td>
    <td align="right">0,4267</td><td align="right">61,7</td>
    <td align="right"><b>0,3338</b></td><td align="right">551,9</td>
  </tr>
  <tr>
    <td>SMS-EMOA</td>
    <td align="right">0,4256</td><td align="right">30,1</td>
    <td align="right">0,4176</td><td align="right">1.374,4</td>
    <td align="right">0,3151</td><td align="right">5.183,7</td>
  </tr>
</table>

*Ipervolume relativo medio sui 30 semi (a Catania, insiemi con gap entro il 5%) e tempo di calcolo con il seme 1; in grassetto i valori migliori. I valori di ipervolume sono confrontabili solo all'interno dello stesso aeroporto. A Roma le scalarizzazioni non sono state eseguite.*

Per ogni aeroporto, la figura confronta i metodi su n, NOS, SP e HI<sub>rel</sub>: i punti sono le esecuzioni con semi diversi, la stella è la scalarizzazione di Chebyshev, eseguita una volta sola. Sotto la figura si possono aprire le soluzioni non dominate trovate da ciascun metodo, in coordinate parallele sugli obiettivi normalizzati (0 = valore ideale, 1 = valore anti-ideale); in rosso la soluzione di compromesso.

La [galleria delle figure](figure/README.md) contiene tutte le 54 figure, comprese l'andamento dell'archivio, la popolazione finale degli algoritmi evolutivi e l'indicatore ε-binario, e spiega come leggerle.

### Trapani-Birgi (piccola scala)

Tutti i problemi delle scalarizzazioni sono risolti all'ottimo. Chebyshev aumentata trova in 11 secondi 17 punti mai dominati, con circa il 94% dell'ipervolume relativo degli evolutivi. Gli ε-vincoli sono il metodo peggiore; tra gli evolutivi il migliore è NSGA-II, che è anche il più rapido.

<p align="center">
  <img src="figure/Trapani/confronto_indicatori_tol.png" alt="Indicatori di qualità per Trapani" width="80%">
</p>

<details>
<summary>Soluzioni non dominate trovate da ciascun metodo a Trapani</summary>

| Chebyshev aumentata | ε-vincoli |
| --- | --- |
| <img src="figure/Trapani/Chebyshev_frontiera.png" alt="Chebyshev aumentata, Trapani" width="100%"> | <img src="figure/Trapani/EpsVincoli_frontiera.png" alt="ε-vincoli, Trapani" width="100%"> |
| **NSGA-II** | **MOEA/D** |
| <img src="figure/Trapani/NSGA2_frontiera.png" alt="NSGA-II, Trapani" width="100%"> | <img src="figure/Trapani/MOEAD_frontiera.png" alt="MOEA/D, Trapani" width="100%"> |
| **SMS-EMOA** |   |
| <img src="figure/Trapani/SMSEMOA_frontiera.png" alt="SMS-EMOA, Trapani" width="100%"> |   |

</details>

### Catania-Fontanarossa (media scala)

Chebyshev aumentata dà l'approssimazione migliore, con un ipervolume relativo di circa il 15% più alto di MOEA/D, ma richiede più di due ore, contro meno di un minuto di NSGA-II e circa un minuto di MOEA/D. Tra gli evolutivi NSGA-II diventa ultimo.

<p align="center">
  <img src="figure/Catania/confronto_indicatori_tol.png" alt="Indicatori di qualità per Catania" width="80%">
</p>

<details>
<summary>Soluzioni non dominate trovate da ciascun metodo a Catania</summary>

| Chebyshev aumentata | ε-vincoli |
| --- | --- |
| <img src="figure/Catania/Chebyshev_frontiera.png" alt="Chebyshev aumentata, Catania" width="100%"> | <img src="figure/Catania/EpsVincoli_frontiera.png" alt="ε-vincoli, Catania" width="100%"> |
| **NSGA-II** | **MOEA/D** |
| <img src="figure/Catania/NSGA2_frontiera.png" alt="NSGA-II, Catania" width="100%"> | <img src="figure/Catania/MOEAD_frontiera.png" alt="MOEA/D, Catania" width="100%"> |
| **SMS-EMOA** |   |
| <img src="figure/Catania/SMSEMOA_frontiera.png" alt="SMS-EMOA, Catania" width="100%"> |   |

</details>

### Roma-Fiumicino (grande scala)

Le scalarizzazioni non sono state eseguite, perché i loro tempi di calcolo crescono troppo con la dimensione del problema. Tra gli evolutivi MOEA/D offre il miglior compromesso tra qualità e tempo: ha l'ipervolume relativo più alto, prevale su NSGA-II e SMS-EMOA in tutti i 30 semi e impiega poco più di 9 minuti. SMS-EMOA è il migliore per NOS e spaziatura, ma richiede circa 86 minuti; NSGA-II è il più rapido, ma il meno accurato.

<p align="center">
  <img src="figure/Roma/confronto_indicatori.png" alt="Indicatori di qualità per Roma" width="80%">
</p>

<details>
<summary>Soluzioni non dominate trovate da ciascun metodo a Roma</summary>

| NSGA-II | MOEA/D |
| --- | --- |
| <img src="figure/Roma/NSGA2_frontiera.png" alt="NSGA-II, Roma" width="100%"> | <img src="figure/Roma/MOEAD_frontiera.png" alt="MOEA/D, Roma" width="100%"> |
| **SMS-EMOA** |   |
| <img src="figure/Roma/SMSEMOA_frontiera.png" alt="SMS-EMOA, Roma" width="100%"> |   |

</details>

## Come si usa

### Requisiti

- **MATLAB**: la tesi usa la versione R2026b; il codice usa funzioni introdotte nelle versioni recenti, come `clim` (R2022a).
- **Statistics and Machine Learning Toolbox**.
- **Parallel Computing Toolbox**, solo per gli script che lavorano in parallelo (`esegui_semi_parallelo.m`, `verifica_risultati.m`, `scalarizzazione/esegui_scalarizzazione_semi.m`).
- **IBM ILOG CPLEX Optimization Studio** (la tesi usa la versione 22.1.2), solo per le scalarizzazioni e per il calcolo dei vettori di riferimento. Il codice chiama l'eseguibile `cplex.exe` dal percorso predefinito di installazione su Windows, `C:\Program Files\IBM\ILOG\CPLEX_Studio222\cplex\bin\x64_win64\cplex.exe`. Se CPLEX è installato altrove, il percorso va cambiato in `scalarizzazione/opzioni_cplex.m`, `calcola_riferimenti.m` e `ideale_antiideale_cplex.m`.

Gli algoritmi evolutivi non hanno bisogno di CPLEX, perché leggono i vettori di riferimento già calcolati in `dati/`.

### Esecuzione

Apri MATLAB nella cartella principale del repository.

**Un algoritmo evolutivo su un aeroporto.** Apri `nsga2/main_ASAP_NSGA2.m`, scegli aeroporto e seme all'inizio dello script ed eseguilo. MOEA/D e SMS-EMOA si lanciano allo stesso modo da `moead/main_ASAP_MOEAD.m` e `smsemoa/main_ASAP_SMSEMOA.m`. In alternativa, dalla riga di comando:

```matlab
addpath('comune', 'nsga2');
ris = esegui_NSGA2('Trapani', 1);   % aeroporto, seme
```

I risultati vanno nella cartella `risultati/`: un file Excel con la frontiera, la frontiera normalizzata e le assegnazioni, più le figure.

**Più semi.**

```matlab
esegui_semi('NSGA2', 'Catania', 1:10);                             % in sequenza
esegui_semi_parallelo('Catania', 1:30, [], {'SMSEMOA', 'NSGA2'});  % in parallelo
```

**Scalarizzazioni** (serve CPLEX). Apri `scalarizzazione/main_scalarizzazione.m`, scegli aeroporto e metodo (`'chebyshev'` oppure `'epsvincoli'`) ed eseguilo.

**Confronto dei metodi.** Esegui `indicatori/main_indicatori_tutti.m`, che chiede all'avvio gli aeroporti e i metodi da confrontare, e poi `indicatori/grafici_tabelle_tutti.m` per box plot e tabelle.

**Controllo delle soluzioni salvate.**

```matlab
T = verifica_risultati('Catania', 'NSGA2');
```

## Struttura del repository

```
dati/                        istanze dei tre aeroporti e vettori di riferimento (Excel)
comune/                      funzioni condivise: lettura dei dati, modello, vincoli,
                             obiettivi, normalizzazione, indicatori, salvataggio
nsga2/  moead/  smsemoa/     i tre algoritmi evolutivi (si lanciano da main_ASAP_*.m)
scalarizzazione/             Chebyshev aumentata ed ε-vincoli con CPLEX
indicatori/                  confronto dei metodi: indicatori, grafici, tabelle
figure/                      figure dei risultati per aeroporto e metodo, con galleria
risultati/                   cartella di uscita (i risultati non sono nel repository)

esegui_semi.m                più esecuzioni di un algoritmo evolutivo con semi diversi
esegui_semi_parallelo.m      come sopra, con più semi in parallelo
calcola_riferimenti.m        vettore ideale e anti-ideale di un aeroporto
ideale_antiideale_cplex.m    vettori ideale e anti-ideale dei tre aeroporti
esegui_riferimenti_e_semi.m  vettori di riferimento e poi semi, in sequenza
tabelle_ideale_antiideale.m  tabelle LaTeX dei vettori di riferimento
verifica_risultati.m         controllo indipendente dell'ammissibilità delle soluzioni
scegli_compromesso.m         scelta della soluzione di compromesso
controlla_codice.m           controlli statici sul codice (Code Analyzer)
```

## Autore e licenza

Francesco Crimi, laurea magistrale in Matematica (Ricerca Operativa), Università degli Studi di Catania, 2026.

Il codice è distribuito con licenza MIT: vedi il file [`LICENSE`](LICENSE). I dati in `dati/` sono stati costruiti a partire da fonti pubbliche: i siti ufficiali degli aeroporti, l'AIP Italia e i regolamenti di scalo.

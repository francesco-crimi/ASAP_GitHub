function mdl = costruisci_modello(ist)

% COSTRUISCI_MODELLO  Precalcola tutte le quantita' del modello ASAP.
%
%   mdl = costruisci_modello(ist)
%
%   Legge anche il vettore ideale e il vettore anti-ideale dello scalo dal file
%   Vettori_ideale_antiideale_ASAP.xlsx, nella stessa cartella del file dei dati
%   (ist.nome), foglio con il nome dello scalo (carica_riferimenti.m), e li
%   salva in mdl.rif. Se il file o il foglio mancano, si ferma con un errore.

%   CODIFICA DELLE SOLUZIONI
%   Nella tesi una soluzione e' il vettore binario x in {0,1}^{mn}, con
%   x_i = 1 (i = n(v-1)+s) se la coppia di voli v e' assegnata allo stand s.
%   Poiche' il vincolo di assegnamento impone un solo stand per ogni v,
%   nel codice si usa la codifica equivalente e molto piu' compatta
%
%        p = (p_1, ..., p_m),   p_v in {1,...,n} = stand assegnato a v,
%
%   che soddisfa il vincolo di assegnamento per costruzione.
%
%   Campi principali di "mdl" (m voli, n stand, k = 7 obiettivi):
%     compat (m x n)  vero se (v,s) rispetta i vincoli dimensionale e doganale
%     cand{v}         elenco degli stand compatibili con v
%     TIN, TOUT (m x n)   estremi di I_{v,s} = [t^in_{v,s}, t^out_{v,s}]
%     MinS (m x n), MinE (m x 1)    finestra M^in_{v,s}  = [MinS, MinE]
%     MoutS (m x 1), MoutE (m x n)  finestra M^out_{v,s} = [MoutS, MoutE]
%     SO  (n x n)     vero se s = s' oppure {s,s'} sono piazzole sovrapposte
%     ADJ (n x n)     vero se s' e' adiacente a s
%     GRP (n x n)     vero se s ~= s' appartengono allo stesso gruppo operativo
%     COEF (m x n x 6) coefficienti degli obiettivi lineari f1..f6
%                      (il sesto e' -c_pr: f6 va massimizzata)
%     ordineTempo     voli in ordine cronologico di inizio sosta
%     vicini{v}       voli che possono sovrapporsi nel tempo con v
%     spreco (m x n)  (W_s - w_v) / max W: sovradimensionamento dello stand
%     scala (1 x 7)   ampiezza per coppia di voli, (antiId - zid) / m
%     rif             vettore ideale rif.zid e vettore anti-ideale rif.antiId (1 x 7)

    v = ist.voli;  s = ist.stand;
    m = numel(v.w);  n = numel(s.id);  T = 1440;

    % ---------------------------------------------------------------------
    % 1) Estremi di sosta (Osservazione sulle soste incomplete)
    %    hatA = t_A se l'arrivo esiste, altrimenti max{0, t_D - (m_v + 30)}
    %    hatD = t_D se la partenza esiste, altrimenti min{T, t_A + m_v + 30}
    % ---------------------------------------------------------------------
    dA = double(v.haArr);  dD = double(v.haPar);       % delta^A_v, delta^D_v
    hatA = v.tA;  hatD = v.tD;
    k = ~v.haArr;  hatA(k) = max(0, v.tD(k) - (v.mv(k) + 30));
    k = ~v.haPar;  hatD(k) = min(T, v.tA(k) + v.mv(k) + 30);

    % ---------------------------------------------------------------------
    % 2) Intervallo di occupazione I_{v,s} (matrici m x n)
    %    t^in  = hatA - delta^A (t_BA + tau_in,s)
    %    t^out = hatD + delta^D (t_BD + theta_out,s)
    % ---------------------------------------------------------------------
    tau = s.tauIn';  theta = s.thetaOut';            % vettori riga 1 x n
    mdl.TIN  = hatA - dA .* (v.bA + tau);
    mdl.TOUT = hatD + dD .* (v.bD + theta);

    % ---------------------------------------------------------------------
    % 3) Finestre protette di manovra
    %    M^in  = [t_A - t_BA - tau_in,s , t_A]        (vuota se manca l'arrivo)
    %    M^out = [t_D , t_D + t_BD + theta_out,s]     (vuota se manca la partenza)
    %    Una finestra vuota e' codificata con inizio = +Inf e fine = -Inf:
    %    cosi' ogni intersezione con essa risulta automaticamente vuota.
    % ---------------------------------------------------------------------
    mdl.MinS  = v.tA - v.bA - tau;          mdl.MinS(~v.haArr, :)  =  Inf;
    mdl.MinE  = v.tA;                       mdl.MinE(~v.haArr)     = -Inf;
    mdl.MoutS = v.tD;                       mdl.MoutS(~v.haPar)    =  Inf;
    mdl.MoutE = v.tD + v.bD + theta;        mdl.MoutE(~v.haPar, :) = -Inf;

    % ---------------------------------------------------------------------
    % 4) Compatibilita' (vincoli dimensionale e doganale)
    %    w_v <= W_s   e   |sch_v - SCH_s| <= 1
    % ---------------------------------------------------------------------
    mdl.compat = (v.w <= s.W') & (abs(v.sch - s.SCH') <= 1);
    mdl.cand = cell(m, 1);
    for j = 1:m
        mdl.cand{j} = find(mdl.compat(j, :));
        if isempty(mdl.cand{j})
            error('La coppia di voli %s non ha stand compatibili.', v.id{j});
        end
    end

    % ---------------------------------------------------------------------
    % 5) Relazioni tra stand (matrici logiche n x n)
    % ---------------------------------------------------------------------
    ADJ = false(n);  SOV = false(n);
    for a = 1:n
        [~, b] = ismember(s.adiacenti{a}, s.id);    ADJ(a, b(b > 0)) = true;
        [~, b] = ismember(s.sovrapposti{a}, s.id);  SOV(a, b(b > 0)) = true;
    end
    ADJ = (ADJ | ADJ') & ~eye(n);       % relazioni simmetriche
    mdl.ADJ = ADJ;

    % stesso stand oppure piazzole sovrapposte
    SOV = (SOV | SOV') & ~eye(n);
    mdl.SO  = SOV | logical(eye(n));    
    
    % gruppi operativi: stesso gruppo e stand diversi
    [~, ~, idGruppo] = unique(s.gruppo);
    mdl.GRP = (idGruppo == idGruppo') & ~eye(n);

    % ---------------------------------------------------------------------
    % 6) Coefficienti degli obiettivi lineari f1, ..., f6
    % ---------------------------------------------------------------------
    % f1: c_st = c_fix + c_30m * ceil( max{0, DeltaT_v - 60} / 30 )
    blocchi = ceil(max(0, (hatD - hatA) - 60) / 30);            % m x 1
    COEF = zeros(m, n, 6);
    COEF(:, :, 1) = s.cfix' + blocchi .* s.c30';
    COEF(:, :, 2) = repmat(s.ch',  m, 1);                       % f2: bus
    COEF(:, :, 3) = repmat(s.cl',  m, 1);                       % f3: manovra
    COEF(:, :, 4) = repmat(s.twt', m, 1);                       % f4: terminal
    COEF(:, :, 5) = repmat(s.tst', m, 1);                       % f5: rullaggio
    % f6: c_pr = pi( tipo della compagnia di v , imbarco dello stand s )
    [~, a] = ismember(v.tipoVettore, ist.prefTipi);
    [~, b] = ismember(s.imbarco,     ist.prefModi);
    if any(a == 0) || any(b == 0)
        error('Tipo di vettore o modalita'' di imbarco non presente nella tabella delle preferenze.');
    end
    COEF(:, :, 6) = -ist.prefPi(a, b);          % segno meno: f6 si massimizza
    mdl.COEF = COEF;

    % ---------------------------------------------------------------------
    % 7) Quantita' di servizio per gli operatori dell'algoritmo
    % ---------------------------------------------------------------------
    % ordine cronologico dei voli (usato dalla ricombinazione) e inizio sosta
    mdl.hatA = hatA;
    [~, mdl.ordineTempo] = sort(hatA);

    % "vicini temporali" di ogni volo: i soli voli con cui puo' entrare in
    % conflitto o interferire, cioe' quelli il cui intervallo di occupazione
    % (preso sullo stand piu' sfavorevole) interseca il suo. Limitare i
    % controlli a questi voli riduce molto i tempi di calcolo.
    
    primo = min(mdl.TIN, [], 2);  ultimo = max(mdl.TOUT, [], 2);
    vicino = (primo <= ultimo') & (primo' <= ultimo) & ~eye(m);
    mdl.vicini = cell(m, 1);
    for j = 1:m 
        mdl.vicini{j} = find(vicino(j, :)); 
    end

    % spreco dimensionale: quanto lo stand e' piu' grande dell'aeromobile
    % (in [0,1]); serve a non occupare gli stand grandi con aerei piccoli
    mdl.spreco = (s.W' - v.w) / max(s.W);

    % vettore ideale e vettore anti-ideale dello scalo
    [cartDati, nomeFile] = fileparts(ist.nome);         % es. 'Catania_ASAP'
    scalo = regexprep(nomeFile, '_ASAP$', '');
    fileRif = fullfile(cartDati, 'Vettori_ideale_antiideale_ASAP.xlsx');
    rif = carica_riferimenti(fileRif, scalo);
    if isempty(rif)
        error('Vettori ideale e anti-ideale di %s non trovati in %s.', scalo, fileRif);
    end
    mdl.rif = rif;
    % scala di ogni obiettivo, usata solo nel punteggio della costruzione
    % golosa (genera_individuo.m). Il punteggio deve misurare la variazione
    % dell'obiettivo normalizzato  fn_k = (f_k - zid_k) / (antiId_k - zid_k);
    % poiche' la costruzione sceglie lo stand di UN volo alla volta, si usa
    % l'ampiezza per volo
    %     scala_k = (antiId_k - zid_k) / m,
    % cosi' somma_k w_k * coef_k / scala_k = m * (variazione di somma_k w_k fn_k)
    % e i pesi w hanno lo stesso significato che hanno sugli obiettivi
    % normalizzati. zid_k non compare perche', a parita' di volo, e' lo stesso
    % per tutti gli stand e non cambia la scelta. Un obiettivo costante
    % (antiId_k = zid_k, es. f3 a Trapani) non cambia la scelta: scala 1.

    mdl.scala = (rif.antiId - rif.zid) / m;
    mdl.scala(mdl.scala <= 0) = 1;

    mdl.m = m;  mdl.n = n;  mdl.k = 7;
    mdl.nomiObiettivi = {'f1 stazionamento', 'f2 bus', 'f3 manovra', ...
                         'f4 terminal', 'f5 rullaggio', 'f6 preferenze', 'f7 interferenze'};
end

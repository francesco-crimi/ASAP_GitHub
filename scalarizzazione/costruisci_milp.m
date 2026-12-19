function P = costruisci_milp(mdl)
% COSTRUISCI_MILP  Formulazione lineare intera (MILP) della regione X.
%
%   P = costruisci_milp(mdl)
%
%   Traduce i vincoli del modello ASAP in vincoli lineari sulle sole
%   variabili x_i = x_{v,s} con (v,s) compatibile (i vincoli dimensionale
%   e doganale sono quindi soddisfatti per costruzione: le variabili
%   incompatibili valgono 0 e vengono eliminate).
%
%   VINCOLI
%   (1) assegnamento           
%                   sum_s x_{v,s} = 1     per ogni v
%   (3) non sovrapposizione    
%                           per ogni stand s, e per ogni coppia
%       {s,s'} di piazzole sovrapposte, gli intervalli I_{v,s} attivi
%       devono essere disgiunti. Per intervalli chiusi della retta reale
%       due intervalli si intersecano se e solo se contengono entrambi il
%       maggiore dei due estremi sinistri; quindi il vincolo a coppie
%       x_i + x_j <= 1 equivale alle "disuguaglianze di cricca"
%            sum_{(v,s): t in I_{v,s}} x_{v,s} <= 1
%       scritte solo negli istanti t = estremi sinistri degli intervalli.
%   (4) rullaggio              
%                    per ogni coppia di stand adiacenti {s,s'}
%       le finestre di manovra M^in, M^out di voli su s e su s' non
%       devono intersecarsi. Stesso ragionamento: una cricca per ogni
%       istante t = inizio di una finestra, contenente le variabili di s
%       e di s' con una finestra che contiene t. (Due voli sullo stesso
%       stand con finestre contemporanee violerebbero gia' il vincolo 3,
%       perche' le finestre sono contenute negli intervalli I_{v,s}: la
%       disuguaglianza e' quindi valida ed esatta.)
%
%   OBIETTIVO f7 (quadratico)  f7 = sum_{(i,j) in Q} omega_ij x_i x_j
%   Elencare le coppie Q (a Roma quasi 9 milioni) renderebbe il problema
%   ingestibile. Si usa invece la forma equivalente per segmenti temporali
%   (vedi sotto): f7 = sum_k len_k * n_k (n_k - 1)/2, con n_k = B(k,:) x
%   numero di finestre di manovra attive nel segmento k di un gruppo.
%
%   Campi restituiti:
%     V, S (N x 1)    volo e stand della variabile i (N = n. compatibili)
%     Aeq, beq        vincoli di assegnamento
%     A, b            vincoli 3 e 4 (cricche)
%     C (N x 6)       coefficienti di f1..f6 (f6 con il suo segno naturale)
%     B (nseg x N), lenSeg, nmax   segmenti temporali per f7: matrice di
%                     copertura, durata (min) e n. massimo di finestre

    m = mdl.m;  n = mdl.n;
    [V, S] = find(mdl.compat);              % variabili compatibili
    [~, ord] = sortrows([V S]);  V = V(ord);  S = S(ord);
    N = numel(V);
    idx = V + (S - 1) * m;                  % indice lineare nelle matrici m x n
    P.V = V;  P.S = S;  P.N = N;  P.m = m;  P.n = n;

    % ---- (1) assegnamento ----------------------------------------------
    P.Aeq = sparse(V, (1:N)', 1, m, N);
    P.beq = ones(m, 1);

    % ---- dati di ogni variabile ------------------------------------------
    tin  = mdl.TIN(idx);   tout = mdl.TOUT(idx);
    % finestre di manovra: colonna 1 = M^in, colonna 2 = M^out
    wS = [mdl.MinS(idx), mdl.MoutS(V)];
    wE = [mdl.MinE(V),   mdl.MoutE(idx)];
    perStand = accumarray(S, (1:N)', [n 1], @(z) {z});
    perStand(cellfun(@isempty, perStand)) = {zeros(0, 1)};
    % perStand{s} contiene il vettore colonna degli indici $k \in \{1,\dots,N\}$ 
    % delle variabili $x_k$ assegnate allo stand $s$, evitando di chiamare 
    % find(S == s) a ogni iterazione dei vincoli

    righe = {};          % ogni cella: indici di una cricca

    % ---- (3) non sovrapposizione -----------------------------------------
    SOV = mdl.SO & ~eye(n);
    for a = 1:n
        if ~any(SOV(a, :))                  % stand senza piazzole sovrapposte
            righe = [righe; cricche_intervalli(perStand{a}, tin, tout)]; %#ok<AGROW>
        end
        for c = find(SOV(a, :))
            if c > a                        % coppia {a,c} di piazzole sovrapposte
                righe = [righe; cricche_intervalli([perStand{a}; perStand{c}], tin, tout)]; %#ok<AGROW>
            end
        end
    end

    % ---- (4) rullaggio tra stand adiacenti ---------------------------------
    [ia, ic] = find(triu(mdl.ADJ, 1));
    for r = 1:numel(ia)
        var = [perStand{ia(r)}; perStand{ic(r)}];
        % elenco delle finestre (variabile, inizio, fine), solo non vuote
        fv = [var; var];  fs = [wS(var, 1); wS(var, 2)];  fe = [wE(var, 1); wE(var, 2)];
        k = fs <= fe;  fv = fv(k);  fs = fs(k);  fe = fe(k);
        righe = [righe; cricche_intervalli_finestre(fv, fs, fe)]; %#ok<AGROW>
    end

    % eliminazione delle cricche ripetute
    chiavi = cellfun(@(z) sprintf('%d,', sort(z)), righe, 'UniformOutput', false);
    [~, u] = unique(chiavi);  righe = righe(u);
    nr = numel(righe);
    lung = cellfun(@numel, righe);
    P.A = sparse(repelem((1:nr)', lung), vertcat(righe{:}), 1, nr, N);
    P.b = ones(nr, 1);

    % ---- coefficienti di f1..f6 ------------------------------------------
    P.C = zeros(N, 6);
    for k = 1:6
        P.C(:, k) = mdl.COEF(idx + (k - 1) * m * n);
    end
    P.C(:, 6) = -P.C(:, 6);                % f6 con il segno naturale (c_pr)

    % ---- f7 per segmenti temporali ----------------------------------------
    % Per un gruppo operativo g e un istante t sia n_g(t) il numero di
    % finestre di manovra attive in t su stand di g. Ogni coppia di
    % finestre attive contemporaneamente (di voli diversi, su stand
    % distinti: sullo stesso stand e' impossibile per il vincolo 3)
    % contribuisce a f7 con la durata della sovrapposizione, quindi
    %       f7 = sum_g  integrale di  n_g(t) (n_g(t) - 1) / 2  dt.
    % Dividendo l'asse dei tempi nei segmenti elementari compresi tra due
    % estremi consecutivi di finestre, n_g e' costante su ogni segmento k:
    %       n_k = B(k,:) * x,      f7 = sum_k len_k * n_k (n_k - 1) / 2.
    % Si conservano solo i segmenti in cui possono esserci almeno due
    % finestre (nmax_k >= 2).
    [~, ~, gr] = unique(mdl.GRP | logical(eye(n)), 'rows');   % gruppo di ogni stand
    Br = {};  Bc = {};  lenSeg = {};  nmax = {};  nseg = 0;
    for g = 1:max(gr)
        var = vertcat(perStand{gr == g});
        if isempty(var), continue; end
        fv = [var; var];  fs = [wS(var, 1); wS(var, 2)];  fe = [wE(var, 1); wE(var, 2)];
        k = fs < fe;  fv = fv(k);  fs = fs(k);  fe = fe(k);
        if isempty(fv), continue; end
        ep = unique([fs; fe]);  K = numel(ep) - 1;
        if K < 1, continue; end
        [~, k1] = ismember(fs, ep);  [~, k2] = ismember(fe, ep);  k2 = k2 - 1;
        L = k2 - k1 + 1;                               % segmenti coperti
        rr = repelem((1:numel(fv))', L);
        kk = k1(rr) + (0:sum(L)-1)' - repelem(cumsum(L) - L, L);
        vv = fv(rr);
        % n. massimo di finestre contemporanee nel segmento: limitato dal
        % numero di stand distinti e dal numero di voli distinti
        nStand = accumarray(kk, P.S(vv), [K 1], @(z) numel(unique(z)));
        nVoli  = accumarray(kk, V(vv),   [K 1], @(z) numel(unique(z)));
        nm = min(nStand, nVoli);
        utile = find(nm >= 2);
        if isempty(utile), continue; end
        nuovo = zeros(K, 1);  nuovo(utile) = nseg + (1:numel(utile))';
        sel = nuovo(kk) > 0;
        Br{end+1, 1} = nuovo(kk(sel));  Bc{end+1, 1} = vv(sel);          %#ok<AGROW>
        lenSeg{end+1, 1} = ep(utile + 1) - ep(utile);                     %#ok<AGROW>
        nmax{end+1, 1} = nm(utile);                                       %#ok<AGROW>
        nseg = nseg + numel(utile);
    end
    if nseg > 0
        P.B = sparse(vertcat(Br{:}), vertcat(Bc{:}), 1, nseg, N);
        P.B = spones(P.B);                  % una variabile conta una volta
        P.lenSeg = vertcat(lenSeg{:});  P.nmax = vertcat(nmax{:});
    else
        P.B = sparse(0, N);  P.lenSeg = zeros(0, 1);  P.nmax = zeros(0, 1);
    end
end

% =========================================================================
function R = cricche_intervalli(var, tin, tout)
% Cricche massimali di intervalli chiusi [tin, tout] delle variabili "var":
% una per ogni estremo sinistro t, con le variabili il cui intervallo
% contiene t. Le cricche contenute in quella dell'istante successivo o
% precedente vengono scartate (non sono massimali).
    R = cricche_intervalli_finestre(var, tin(var), tout(var));
end

function R = cricche_intervalli_finestre(fv, fs, fe)
% Come sopra, ma per un elenco di intervalli (fv = variabile di ogni
% intervallo; una variabile puo' avere piu' intervalli).
    R = cell(0, 1);
    if numel(unique(fv)) < 2, return; end
    t = unique(fs);
    C = cell(numel(t), 1);
    for k = 1:numel(t)
        C{k} = unique(fv(fs <= t(k) & fe >= t(k)));
    end
    tieni = false(numel(t), 1);
    for k = 1:numel(t)
        if numel(C{k}) < 2, continue; end
        dominata = (k < numel(t) && all(ismember(C{k}, C{k+1}))) || ...
                   (k > 1        && all(ismember(C{k}, C{k-1})) && numel(C{k-1}) > numel(C{k}));
        tieni(k) = ~dominata;
    end
    R = C(tieni);
end

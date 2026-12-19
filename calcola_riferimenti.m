function ris = calcola_riferimenti(scalo, opz)
% CALCOLA_RIFERIMENTI  Vettore ideale e vettore anti-ideale di uno scalo, con CPLEX
%                      (branch and bound) seguito da una ricerca a grande vicinato.
%
%   ris = calcola_riferimenti(scalo)
%   ris = calcola_riferimenti(scalo, opz)
%
%   scalo  'Trapani' | 'Catania' | 'Roma'
%   opz    struct facoltativa (campi mancanti = valori predefiniti):
%            tempoBB     secondi di CPLEX sul problema intero        (200)
%            tempoLNS    secondi di ricerca a grande vicinato         (300)
%            tempoBBf7   come tempoBB, ma per f7                      (= tempoBB)
%            tempoLNSf7  come tempoLNS, ma per f7                     (= tempoLNS)
%            tempoSub    secondi massimi per ogni sottoproblema       (20)
%            nLiberi     voli liberati all'inizio (poi si adatta)     (40)
%            seme        seme per la scelta dei vicinati              (1)
%            thread      thread di CPLEX, 0 = tutti                   (0)
%            obiettivi   obiettivi da calcolare                       (1:7)
%
%   Per ogni obiettivo f_r si risolvono  min f_r(x)  e  max f_r(x),  x in X
%   (regione di costruisci_milp.m). Ideale = valore migliore, anti-ideale =
%   valore peggiore: per f1..f5 e f7 il minimo e il massimo, per f6
%   (preferenze, da massimizzare) il contrario.
%
%   OGNI PROBLEMA IN DUE FASI
%   1) Branch and bound di CPLEX sul problema intero per tempoBB secondi.
%      Dai registri di Roma: l'LP del nodo radice richiede 55-95 s e le
%      soluzioni intere compaiono subito dopo (euristiche della radice); il
%      resto del tempo va in tagli che spostano appena il limite. 200 s
%      bastano quindi a ottenere gli stessi valori di 900 s, e forniscono il
%      LIMITE dimostrato (inferiore per un minimo, superiore per un massimo).
%   2) Ricerca a grande vicinato (LNS, "fix-and-optimize", come
%      lns_scalare.m) per tempoLNS secondi, sempre con CPLEX: si liberano a
%      turno alcune decine di voli (vicini nel tempo, oppure che possono
%      andare su un gruppo operativo di stand, oppure a caso), gli altri
%      restano fermi sul loro stand e CPLEX risolve il problema ridotto
%      partendo dalla soluzione attuale. Si accetta solo un miglioramento,
%      quindi la soluzione resta sempre ammissibile. La LNS migliora il
%      VALORE ma non il limite.
%   Punto di partenza (MIP start) di ogni problema: la migliore, per
%   quell'obiettivo, tra le soluzioni gia' trovate in questa esecuzione
%   (per il primo problema nessuna). E' essenziale per f7, che viene
%   calcolato per ultimo.
%
%   FORMULAZIONI
%     f1..f6  lineari nelle variabili binarie x.
%     f7      forma compatta con le variabili intere n_s (finestre di
%             manovra attive nel segmento s):  n_s - B(s,:) x = 0,
%             f7 = sum_s len_s n_s (n_s - 1)/2.
%               min:  phi_s >= j n_s - j(j+1)/2  (j = 1..nmax_s-1),
%                     min sum_s len_s phi_s
%               max:  y_{s,k} binarie, sum_k y_{s,k} = 1, sum_k k y_{s,k} = n_s,
%                     max sum_s len_s sum_k k(k-1)/2 y_{s,k}
%             Rispetto a ideale_antiideale_cplex.m (tangenti scritte su
%             tutta la riga B(s,:) x, 31 milioni di coefficienti a Roma) il
%             problema e' molto piu' piccolo: l'LP della radice non occupa
%             piu' tutto il tempo.
%
%   ESITO di ogni valore (colonne "Esito" del file):
%     "ottimo"                    il valore coincide con il limite dimostrato;
%     "approssimato (limite L)"   migliore valore trovato; L = limite dimostrato
%                                 dal branch and bound.
%   Ogni soluzione finale viene ricontrollata con valuta.m.
%
%   USCITE
%     dati/Vettori_ideale_antiideale_ASAP.xlsx: il foglio dello scalo viene
%       riscritto da capo (stesse colonne di ideale_antiideale_cplex.m); gli
%       altri fogli non vengono toccati. Prima di scrivere se ne fa una copia
%       in risultati/cplex_riferimenti/.
%     risultati/cplex_riferimenti/: registro dell'esecuzione e soluzioni (.mat).
%   ATTENZIONE: i risultati gia' ottenuti per lo scalo sono normalizzati con
%   i riferimenti vecchi e vanno rifatti.
%
%   Tempo: 14 problemi x (tempoBB + tempoLNS) piu' la lettura dei dati;
%   con i valori predefiniti circa 2 ore.

    if nargin < 2, opz = struct(); end
    opz = completa_opz(opz);
    scalo = [upper(scalo(1)) lower(scalo(2:end))];
    radice = fileparts(mfilename('fullpath'));
    addpath(fullfile(radice, 'comune'), fullfile(radice, 'scalarizzazione'));
    cart = fullfile(radice, 'risultati', 'cplex_riferimenti');
    if ~exist(cart, 'dir'), mkdir(cart); end
    opz.cartCplex = fullfile(cart, 'cplex');
    opz.eseguibile = 'C:\Program Files\IBM\ILOG\CPLEX_Studio222\cplex\bin\x64_win64\cplex.exe';
    if ~exist(opz.eseguibile, 'file'), error('CPLEX non trovato: %s', opz.eseguibile); end
    fileUscita = fullfile(radice, 'dati', 'Vettori_ideale_antiideale_ASAP.xlsx');
    fileReg = fullfile(cart, sprintf('registro_riferimenti_%s_%s.txt', scalo, datestr(now, 'yyyymmdd_HHMMSS')));
    scrivi(fileReg, '===== %s  scalo %s  (B&B %d s + LNS %d s; f7: %d s + %d s) =====\n', ...
           datestr(now), scalo, opz.tempoBB, opz.tempoLNS, opz.tempoBBf7, opz.tempoLNSf7);
    rng(opz.seme);

    % ---- modello ---------------------------------------------------------------
    % costruisci_modello legge anche il foglio dei riferimenti, che qui puo'
    % essere incompleto o vecchio: si lavora su una copia dei dati con
    % riferimenti provvisori (non influiscono su X ne' sui coefficienti;
    % per f6, da massimizzare, l'ideale provvisorio 1 e' maggiore dell'anti-ideale 0).
    cartTmp = fullfile(tempdir, ['dati_rif_' scalo]);
    if ~exist(cartTmp, 'dir'), mkdir(cartTmp); end
    copyfile(fullfile(radice, 'dati', [scalo '_ASAP.xlsx']), cartTmp);
    nomiOb = {'f1 - costo di stazionamento (u.m.)', 'f2 - costo bus (u.m.)', ...
              'f3 - costo di manovra (u.m.)', 'f4 - tempo a piedi al terminal (min)', ...
              'f5 - tempo di rullaggio (min)', 'f6 - preferenze (da massimizzare)', ...
              'f7 - interferenze (min)'};
    Tprov = [{'Obiettivo', 'Vettore ideale', 'Esito ideale', 'Vettore anti-ideale', 'Esito anti-ideale', ...
              'Tempo ideale (s)', 'Tempo anti-ideale (s)'}; ...
             [nomiOb', num2cell([0 0 0 0 0 1 0]'), repmat({'provvisorio'}, 7, 1), num2cell([1 1 1 1 1 0 1]'), ...
              repmat({'provvisorio'}, 7, 1), num2cell(zeros(7, 1)), num2cell(zeros(7, 1))]];
    writecell(Tprov, fullfile(cartTmp, 'Vettori_ideale_antiideale_ASAP.xlsx'), 'Sheet', scalo, ...
              'WriteMode', 'overwritesheet');
    mdl = costruisci_modello(carica_istanza(fullfile(cartTmp, [scalo '_ASAP.xlsx'])));
    P = costruisci_milp(mdl);
    [~, ~, gr] = unique(mdl.GRP | logical(eye(mdl.n)), 'rows');     % gruppo operativo di ogni stand
    scrivi(fileReg, 'm = %d voli, n = %d stand, N = %d variabili x, K = %d segmenti di f7\n', ...
           P.m, P.n, P.N, size(P.B, 1));

    % ---- i 14 problemi -------------------------------------------------------------
    ideale = nan(7, 1);  anti = nan(7, 1);  esI = repmat({''}, 7, 1);  esA = esI;
    tI = nan(7, 1);  tA = nan(7, 1);
    archivio = zeros(P.N, 0);                     % soluzioni trovate finora (punti di partenza)
    ris = struct('scalo', scalo, 'problemi', struct([]));
    for r = opz.obiettivi(:)'
        for senso = ["min", "max"]
            tProb = tic;
            scrivi(fileReg, '\n--- f%d %s ---\n', r, senso);
            M = modello(P, r, senso);
            if r == 7, tBB = opz.tempoBBf7;  tLNS = opz.tempoLNSf7; else, tBB = opz.tempoBB;  tLNS = opz.tempoLNS; end

            % punto di partenza
            z0 = [];  x = [];
            if ~isempty(archivio)
                v = zeros(1, size(archivio, 2));
                for i = 1:numel(v), v(i) = M.valore(archivio(:, i)); end
                if senso == "min", [vMig, i0] = min(v); else, [vMig, i0] = max(v); end
                x = archivio(:, i0);  z0 = M.completa(x);
                scrivi(fileReg, 'partenza: soluzione %d dell''archivio, f%d = %.4f\n', i0, r, vMig);
            end

            % 1) branch and bound
            oc = opz_cplex(opz, tBB);
            if r == 7, oc.extra = {'set preprocessing aggregator 0'}; end   % le n_s restano esplicite
            [zc, ~, es] = milp_cplex_rif(M.f, M.intcon, M.A, M.b, M.Aeq, M.beq, M.lb, M.ub, z0, oc);
            limite = M.segno * es.limite;            % limite sul valore naturale di f_r
            if ~isempty(zc)
                xc = round(zc(1:P.N));
                if ammissibile(P, xc) && (isempty(x) || meglio(senso, M.valore(xc), M.valore(x)))
                    x = xc;
                end
            end
            if isempty(x)
                scrivi(fileReg, 'B&B: nessuna soluzione (%s): problema saltato\n', es.stato);
                continue;
            end
            scrivi(fileReg, 'B&B: %s, valore %.4f, limite %.4f, %.0f s\n', es.stato, M.valore(x), limite, es.tempo);

            % 2) ricerca a grande vicinato
            if es.stato ~= "ottimo" && tLNS > 0
                [x, info] = lns(M, P, mdl, gr, x, senso, tLNS, opz, fileReg);
                scrivi(fileReg, 'LNS: %d iterazioni, %d miglioramenti, valore %.4f\n', ...
                       info.iter, info.migliorie, M.valore(x));
            end

            % 3) verifica con valuta.m
            p = assegnazione(P, x);
            [F, viol] = valuta(mdl, p);
            Fnat = F;  Fnat(6) = -F(6);                % f6 con il segno naturale
            val = Fnat(r);
            if viol > 0 || abs(val - M.valore(x)) > 1e-6 * max(1, abs(val))
                scrivi(fileReg, 'ATTENZIONE: verifica non superata (violazioni %g, valuta %.4f, modello %.4f): problema saltato\n', ...
                       viol, val, M.valore(x));
                continue;
            end
            archivio(:, end + 1) = x;                  %#ok<AGROW>
            if es.stato == "ottimo" || (~isnan(limite) && abs(limite - val) <= 1e-6 * max(1, abs(val)))
                esito = 'ottimo';
            elseif ~isnan(limite)
                esito = ['approssimato (limite ' strrep(sprintf('%.1f', limite), '.', ',') ')'];
            else
                esito = 'approssimato (limite non disponibile)';
            end
            tempo = toc(tProb);
            scrivi(fileReg, 'RISULTATO f%d %s = %.4f | %s | %.0f s\n', r, senso, val, esito, tempo);
            migliore = (senso == "min") ~= (r == 6);   % f6 si massimizza
            if migliore, ideale(r) = val;  esI{r} = esito;  tI(r) = tempo;
            else,        anti(r) = val;    esA{r} = esito;  tA(r) = tempo; end
            ris.problemi(end + 1).r = r;  ris.problemi(end).senso = senso;
            ris.problemi(end).valore = val;  ris.problemi(end).esito = esito;
            ris.problemi(end).limite = limite;  ris.problemi(end).tempo = tempo;
            ris.problemi(end).p = p;
            save(fullfile(cart, sprintf('soluzioni_riferimenti_%s.mat', scalo)), 'ris');
        end
    end

    % ---- file dei riferimenti ----------------------------------------------------
    if exist(fileUscita, 'file')
        copia = fullfile(cart, sprintf('Vettori_ideale_antiideale_ASAP_prima_%s_%s.xlsx', scalo, ...
                                       datestr(now, 'yyyymmdd_HHMMSS')));
        copyfile(fileUscita, copia);
        scrivi(fileReg, '\ncopia del file dei riferimenti precedente: %s\n', copia);
    end
    T = [{'Obiettivo', 'Vettore ideale', 'Esito ideale', 'Vettore anti-ideale', 'Esito anti-ideale', ...
          'Tempo ideale (s)', 'Tempo anti-ideale (s)'}; ...
         [nomiOb', num2cell(ideale), esI, num2cell(anti), esA, num2cell(round(tI, 1)), num2cell(round(tA, 1))]];
    for q = 1:numel(T)
        if isnumeric(T{q}) && isscalar(T{q}) && isnan(T{q}), T{q} = []; end
    end
    writecell(T, fileUscita, 'Sheet', scalo, 'WriteMode', 'overwritesheet');
    ris.ideale = ideale;  ris.anti = anti;
    ris.completo = all(~isnan(ideale)) && all(~isnan(anti));
    scrivi(fileReg, 'foglio %s scritto in %s (completo: %d)\n', scalo, fileUscita, ris.completo);
    for r = 1:7
        scrivi(fileReg, '  f%d  ideale %14.4f  %-32s  anti-ideale %14.4f  %s\n', r, ideale(r), esI{r}, anti(r), esA{r});
    end
    scrivi(fileReg, 'FINE %s\n', datestr(now));
end

% =============================================================================
%  Formulazioni
% =============================================================================
function M = modello(P, r, senso)
% Problema "min M.f' z" per min f_r o max f_r. M.valore(x) = valore naturale di f_r.
    N = P.N;
    M.N = N;  M.haSeg = (r == 7);
    if r <= 6
        c = P.C(:, r);                                 % f6 con il segno naturale
        if senso == "min", M.f = c;  M.segno = 1; else, M.f = -c;  M.segno = -1; end
        M.A = P.A;  M.b = P.b;  M.Aeq = P.Aeq;  M.beq = P.beq;
        M.lb = zeros(N, 1);  M.ub = ones(N, 1);  M.intcon = (1:N)';
        M.completa = @(x) x;
        M.valore = @(x) c' * x;
        return;
    end
    K = size(P.B, 1);  nm = P.nmax(:);  len = P.lenSeg(:);  I = speye(K);
    if senso == "min"
        nA = K;  segAus = (1:K)';
        nt = max(nm - 1, 0);  s = repelem((1:K)', nt);
        j = cell2mat(arrayfun(@(t) (1:t)', nt, 'UniformOutput', false));
        rr = (1:numel(s))';
        M.A = [P.A, sparse(size(P.A, 1), K + nA); ...
               sparse(numel(s), N), sparse(rr, s, j, numel(s), K), sparse(rr, s, -1, numel(s), K)];
        M.b = [P.b; j .* (j + 1) / 2];
        M.Aeq = [P.Aeq, sparse(P.m, K + nA); -P.B, I, sparse(K, nA)];
        M.beq = [P.beq; zeros(K, 1)];
        M.f = [zeros(N + K, 1); len];
        M.lb = zeros(N + K + nA, 1);  M.ub = [ones(N, 1); nm; nm .* (nm - 1) / 2];
        M.intcon = (1:N + K)';  M.segno = 1;
    else
        nA = sum(nm + 1);  segAus = repelem((1:K)', nm + 1);
        k = cell2mat(arrayfun(@(t) (0:t)', nm, 'UniformOutput', false));
        M.A = [P.A, sparse(size(P.A, 1), K + nA)];  M.b = P.b;
        M.Aeq = [P.Aeq, sparse(P.m, K + nA); -P.B, I, sparse(K, nA); ...
                 sparse(K, N + K), sparse(segAus, (1:nA)', 1, K, nA); ...
                 sparse(K, N), -I, sparse(segAus, (1:nA)', k, K, nA)];
        M.beq = [P.beq; zeros(K, 1); ones(K, 1); zeros(K, 1)];
        M.f = [zeros(N + K, 1); -len(segAus) .* k .* (k - 1) / 2];
        M.lb = zeros(N + K + nA, 1);  M.ub = [ones(N, 1); nm; ones(nA, 1)];
        M.intcon = (1:N + K + nA)';  M.segno = -1;
    end
    M.K = K;  M.iN = N + (1:K)';  M.iAus = N + K + (1:nA)';  M.segAus = segAus;
    M.completa = @(x) completa_f7(P, senso, x);
    M.valore = @(x) f7_di(P, x);
end

function z = completa_f7(P, senso, x)
% [x; n; phi] (min) oppure [x; n; y] (max) corrispondente all'assegnazione x
    ns = full(P.B * x);  nm = P.nmax(:);
    if senso == "min"
        aus = ns .* (ns - 1) / 2;
    else
        inizio = [0; cumsum(nm + 1)];  aus = zeros(inizio(end), 1);
        aus(inizio(1:numel(ns)) + ns + 1) = 1;
    end
    z = [x; ns; aus];
end

function v = f7_di(P, x)
    ns = full(P.B * x);  v = sum(P.lenSeg(:) .* ns .* (ns - 1) / 2);
end

function ok = ammissibile(P, x)
    ok = all(x == 0 | x == 1) && all(P.A * x <= P.b + 1e-9) && all(abs(P.Aeq * x - P.beq) <= 1e-9);
end

function ok = meglio(senso, a, b)
    if senso == "min", ok = a < b - 1e-9; else, ok = a > b + 1e-9; end
end

function p = assegnazione(P, x)
    x = round(x);  p = zeros(1, P.m);  p(P.V(x == 1)) = P.S(x == 1);
end

% =============================================================================
%  Ricerca a grande vicinato
% =============================================================================
function [x, info] = lns(M, P, mdl, gr, x, senso, tempoTot, opz, fileReg)
    m = P.m;  nLib = opz.nLiberi;
    z = M.completa(x);  val = M.valore(x);
    isInt = false(numel(M.f), 1);  isInt(M.intcon) = true;
    gruppoVar = gr(P.S);
    info.iter = 0;  info.migliorie = 0;
    t0 = tic;
    while toc(t0) < tempoTot - 1
        info.iter = info.iter + 1;
        % ---- 1) voli da liberare ---------------------------------------------
        switch mod(info.iter, 3)
            case 1                                  % vicini nel tempo
                tc = min(mdl.hatA) + rand * (max(mdl.hatA) - min(mdl.hatA));
                [~, o] = sort(abs(mdl.hatA(:) - tc));
                liberi = o(1:min(nLib, m));
            case 2                                  % che possono andare su un gruppo di stand
                vg = unique(P.V(gruppoVar == gr(randi(numel(gr)))));
                if isempty(vg), vg = (1:m)'; end
                tc = mdl.hatA(vg(randi(numel(vg))));
                [~, o] = sort(abs(mdl.hatA(vg(:)) - tc));
                liberi = vg(o(1:min(nLib, numel(vg))));
                if numel(liberi) < nLib             % si completa con voli vicini nel tempo
                    [~, o] = sort(abs(mdl.hatA(:) - tc));
                    o = o(~ismember(o, liberi));
                    liberi = [liberi(:); o(1:min(nLib - numel(liberi), numel(o)))];
                end
            otherwise                               % a caso
                liberi = randperm(m, min(nLib, m))';
        end
        libero = false(m, 1);  libero(liberi) = true;
        cl = false(numel(M.f), 1);  cl(1:P.N) = libero(P.V);
        if M.haSeg                                  % n_s e variabili ausiliarie dei segmenti toccati
            segT = full(any(P.B(:, cl(1:P.N)), 2));
            cl(M.iN(segT)) = true;  cl(M.iAus(segT(M.segAus))) = true;
        end
        % ---- 2) sottoproblema: le variabili fisse passano nei termini noti ------
        A = M.A(:, cl);  b = M.b - M.A * z + A * z(cl);
        k = full(any(A, 2));  A = A(k, :);  b = b(k);
        Aeq = M.Aeq(:, cl);  beq = M.beq - M.Aeq * z + Aeq * z(cl);
        k = full(any(Aeq, 2));  Aeq = Aeq(k, :);  beq = beq(k);
        oc = opz_cplex(opz, max(1, min(opz.tempoSub, tempoTot - toc(t0))));
        tSub = tic;
        try
            [zs, ~, es] = milp_cplex_rif(M.f(cl), find(isInt(cl)), A, b, Aeq, beq, M.lb(cl), M.ub(cl), z(cl), oc);
        catch e                                     % un sottoproblema non riuscito non ferma la ricerca
            scrivi(fileReg, '  LNS it %d: sottoproblema non riuscito (%s)\n', info.iter, e.message);
            zs = [];  es = struct('stato', "nessuna soluzione");
        end
        tSub = toc(tSub);
        % ---- 3) accettazione ---------------------------------------------------
        if ~isempty(zs)
            zn = z;  zn(cl) = zs;  xn = round(zn(1:P.N));
            vn = M.valore(xn);
            if meglio(senso, vn, val) && ammissibile(P, xn)
                x = xn;  z = M.completa(x);  val = vn;  info.migliorie = info.migliorie + 1;
                scrivi(fileReg, '  LNS it %4d (%4.0f s, %3d voli): %.4f\n', info.iter, toc(t0), numel(liberi), val);
            end
        end
        % dimensione del vicinato: cresce se il sottoproblema si chiude in fretta,
        % cala se arriva al limite di tempo
        if es.stato == "ottimo" && tSub < 0.4 * opz.tempoSub
            nLib = min(m, round(1.2 * nLib));
        elseif es.stato ~= "ottimo"
            nLib = max(10, round(0.85 * nLib));
        end
    end
end

% =============================================================================
%  CPLEX (Interactive Optimizer, come scalarizzazione/milp_cplex.m)
% =============================================================================
function oc = opz_cplex(opz, tempo)
    oc = struct('eseguibile', opz.eseguibile, 'cartella', opz.cartCplex, 'tempo', tempo, ...
                'thread', opz.thread, 'extra', {{}});
end

function [z, fval, esito] = milp_cplex_rif(f, intcon, A, b, Aeq, beq, lb, ub, z0, oc)
% min f'z  s.t. A z <= b, Aeq z = beq, lb <= z <= ub, z_j intere per j in intcon
% esito.stato: "ottimo" | "non certificato" | "inammissibile" | "nessuna soluzione"
% esito.limite: limite inferiore dimostrato su f'z (NaN se non disponibile)
    if ~exist(oc.cartella, 'dir'), mkdir(oc.cartella); end
    [~, nome] = fileparts(tempname);  base = fullfile(oc.cartella, nome);
    fileLP = [base '.lp'];  fileMST = [base '.mst'];  fileSol = [base '.sol'];  fileLog = [base '.log'];
    scrivi_lp(fileLP, f, intcon, A, b, Aeq, beq, lb, ub);
    com = {['set logfile ' fileLog], ['read ' fileLP]};
    if ~isempty(z0), scrivi_mst(fileMST, z0);  com{end + 1} = ['read ' fileMST]; end
    com = [com, {sprintf('set timelimit %.10g', oc.tempo), sprintf('set threads %d', oc.thread), ...
                 'set mip tolerances mipgap 1e-6', 'set mip tolerances absmipgap 1e-7'}, oc.extra, ...
           {'optimize', ['write ' fileSol], 'quit'}];
    [~, uscita] = system(sprintf('cd /d "%s" && "%s" -c %s', oc.cartella, oc.eseguibile, sprintf('"%s" ', com{:})));
    z = [];  fval = NaN;
    esito = struct('stato', "nessuna soluzione", 'limite', NaN, 'tempo', NaN);
    reg = '';  if exist(fileLog, 'file'), reg = fileread(fileLog); end
    t = regexp(reg, 'Solution time\s*=\s*([0-9.]+)', 'tokens');
    if ~isempty(t), esito.tempo = str2double(t{end}{1}); end
    t = regexp(reg, 'best bound\s*=\s*([-+0-9.eE]+)', 'tokens');
    if ~isempty(t), esito.limite = str2double(t{end}{1}); end
    if exist(fileSol, 'file')
        sol = fileread(fileSol);
        stato = regexp(sol, 'solutionStatusString="([^"]*)"', 'tokens', 'once');
        fval = str2double(regexp(sol, 'objectiveValue="([^"]*)"', 'tokens', 'once'));
        v = regexp(sol, '<variable name="z(\d+)" index="\d+" value="([^"]*)"', 'tokens');
        v = vertcat(v{:});
        z = zeros(numel(f), 1);  z(str2double(v(:, 1))) = str2double(v(:, 2));
        z(intcon) = round(z(intcon));
        if ~isempty(stato) && startsWith(stato{1}, 'integer optimal')
            esito.stato = "ottimo";  esito.limite = fval;
        else
            esito.stato = "non certificato";
        end
    elseif contains(reg, {'Integer infeasible', 'Presolve - Infeasible'})
        esito.stato = "inammissibile";
    elseif contains([reg uscita], 'CPLEX Error')
        error('Errore di CPLEX (file in %s): %s', oc.cartella, strtrim([reg uscita]));
    end
    for fl = {fileLP, fileMST, fileSol, fileLog}
        if exist(fl{1}, 'file'), delete(fl{1}); end
    end
end

function scrivi_lp(file, f, intcon, A, b, Aeq, beq, lb, ub)
    n = numel(f);  intera = false(n, 1);  intera(intcon) = true;
    bin = intera & lb(:) == 0 & ub(:) == 1;
    fid = fopen(file, 'w');
    fprintf(fid, 'Minimize\n obj:');
    c = full(f(:))';  j = find(c);
    if isempty(j), fprintf(fid, ' 0 z1'); end
    termini(fid, c(j), j);
    fprintf(fid, '\nSubject To\n');
    vincoli(fid, A, b, '<=', 'c');
    vincoli(fid, Aeq, beq, '=', 'e');
    fprintf(fid, 'Bounds\n');
    for j = find(~bin)'
        fprintf(fid, ' %s <= z%d <= %s\n', num_lp(lb(j)), j, num_lp(ub(j)));
    end
    if any(bin), fprintf(fid, 'Binaries\n');  fprintf(fid, ' z%d\n', find(bin)); end
    if any(intera & ~bin), fprintf(fid, 'Generals\n');  fprintf(fid, ' z%d\n', find(intera & ~bin)); end
    fprintf(fid, 'End\n');  fclose(fid);
end

function vincoli(fid, A, b, segno, prefisso)
    if isempty(A), return; end
    [col, riga, val] = find(A');
    inizio = [0; cumsum(accumarray(riga, 1, [size(A, 1), 1]))];
    for r = 1:size(A, 1)
        if isinf(b(r)) && b(r) > 0, continue; end
        k = inizio(r) + 1 : inizio(r + 1);
        if isempty(k), continue; end
        fprintf(fid, ' %s%d:', prefisso, r);
        termini(fid, full(val(k))', col(k)');
        fprintf(fid, ' %s %.17g\n', segno, b(r));
    end
end

function termini(fid, coef, idx)
    for s = 1:6:numel(idx)
        q = s:min(s + 5, numel(idx));
        fprintf(fid, ' %+.17g z%d', [coef(q); idx(q)]);  fprintf(fid, '\n');
    end
end

function scrivi_mst(file, z0)
    n = numel(z0);  fid = fopen(file, 'w');
    fprintf(fid, '<?xml version="1.0" encoding="UTF-8"?>\n<CPLEXSolutions version="1.2">\n');
    fprintf(fid, ' <CPLEXSolution version="1.2">\n  <header problemName="p"/>\n  <variables>\n');
    fprintf(fid, '   <variable name="z%d" index="%d" value="%.17g"/>\n', [1:n; 0:n - 1; z0(:)']);
    fprintf(fid, '  </variables>\n </CPLEXSolution>\n</CPLEXSolutions>\n');  fclose(fid);
end

function s = num_lp(x)
    if isinf(x), if x > 0, s = '+inf'; else, s = '-inf'; end
    else, s = sprintf('%.17g', x); end
end

% =============================================================================
function opz = completa_opz(opz)
    d = struct('tempoBB', 200, 'tempoLNS', 300, 'tempoBBf7', [], 'tempoLNSf7', [], 'tempoSub', 20, ...
               'nLiberi', 40, 'seme', 1, 'thread', 0, 'obiettivi', 1:7);
    for c = fieldnames(d)'
        if ~isfield(opz, c{1}) || isempty(opz.(c{1})), opz.(c{1}) = d.(c{1}); end
    end
    if isempty(opz.tempoBBf7),  opz.tempoBBf7 = opz.tempoBB;   end
    if isempty(opz.tempoLNSf7), opz.tempoLNSf7 = opz.tempoLNS; end
end

function scrivi(fileReg, varargin)
% messaggio a video e nel registro (chiuso ogni volta: leggibile anche durante l'esecuzione)
    s = sprintf(varargin{:});
    fprintf('%s', s);
    fid = fopen(fileReg, 'a');  fprintf(fid, '%s', s);  fclose(fid);
end

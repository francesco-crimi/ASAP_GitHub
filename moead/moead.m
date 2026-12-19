function ris = moead(mdl, par)
% MOEAD  Algoritmo MOEA/D (decomposizione) per il problema ASAP multiobiettivo.
%
%   ris = moead(mdl, par)
%
%   Segue lo schema della tesi (Sezione "Algoritmi basati sulla
%   decomposizione: MOEA/D"):
%     1) Inizializzazione        N vettori di pesi, N individui, riferimento zhat
%     2) Vicinati                B(a) = indici dei T pesi piu' vicini a w^(a)
%     3) Generazione             insieme P di scelta: B(a) con probabilita'
%                                delta, altrimenti tutta la popolazione;
%                                due genitori da P, ricombinazione,
%                                mutazione, riparazione, miglioramento locale
%     4) Sostituzione            con 'tesi' y sostituisce x^(a) se
%                                g(y) < g(x^(a)); con 'vicinato' y sostituisce
%                                fino a nr soluzioni di P (Li e Zhang, 2009);
%                                aggiornamento di zhat
%     5) Arresto                 dopo maxGen generazioni
%   Con delta = 1 e sostituzione = 'tesi' si ritrova esattamente lo schema
%   della tesi (genitori solo dal vicinato, sostituzione del solo x^(a)).
%   Ogni sottoproblema usa la scalarizzazione di Chebychev aumentata sugli
%   obiettivi normalizzati fn (0 = vettore ideale, 1 = vettore anti-ideale):
%       g(x | w, zhat) = max_i w_i |fn_i(x) - zhat_i| + rho * sum_i (fn_i(x) - zhat_i)
%
%   Parametri (struct par):
%     H            divisioni dello strato esterno della griglia dei pesi
%     H2           (facoltativo) divisioni dello strato interno (griglia a
%                  due strati di Deb e Jain, genera_pesi.m); [] o 0 = un solo
%                  strato. Il numero N di sottoproblemi e' il numero di pesi
%                  generati
%     T            dimensione dei vicinati (esegui_MOEAD: il 10% di N)
%     delta        (facoltativo, predefinito 0.9) probabilita' di scegliere i
%                  genitori, e le soluzioni da sostituire, nel vicinato B(a);
%                  con probabilita' 1 - delta si usa tutta la popolazione
%     maxGen       numero di generazioni (ognuna aggiorna gli N sottoproblemi)
%     pc, pm       probabilita' di ricombinazione e di mutazione ([] = 2/m)
%     rho          coefficiente del termine aumentato
%     passiLocali  passi del miglioramento locale per ogni candidato (0 = nessuno)
%     sostituzione 'tesi'     il candidato puo' sostituire solo x^(a)
%                  'vicinato' il candidato puo' sostituire fino a nr
%                             soluzioni dell'insieme P da cui sono stati
%                             scelti i genitori (Li e Zhang, 2009)
%     nr           numero massimo di sostituzioni con 'vicinato'
%     rif          vettore ideale rif.zid e anti-ideale rif.antiId (1 x 7)
%     maxArchivio  (facoltativo) dimensione massima dell'archivio esterno;
%                  se manca, l'archivio non ha limiti
%     seme         seme del generatore casuale
%     stampaOgni   frequenza delle stampe a video
%
%   Risultato (struct ris), con gli stessi campi di nsga2.m:
%     X, F        archivio esterno delle soluzioni ammissibili non dominate
%     popX, popF  soluzioni ammissibili non dominate della popolazione finale
%     W           pesi dei sottoproblemi;  storia: andamento per generazione

    m = mdl.m;  k = mdl.k;
    if isempty(par.pm), par.pm = 2 / m; end
    if ~isfield(par, 'maxArchivio') || isempty(par.maxArchivio)
        par.maxArchivio = Inf;          % nessun limite all'archivio esterno
    end
    if ~isfield(par, 'H2'), par.H2 = []; end            % [] = un solo strato
    if ~isfield(par, 'delta') || isempty(par.delta), par.delta = 0.9; end
    passiRip = 5 * m;
    rng(par.seme);
    zid = par.rif.zid;  antiId = par.rif.antiId;
    noncostanti = antiId > zid;                 % obiettivi non costanti

    % =====================================================================
    % 1) INIZIALIZZAZIONE: pesi, individui, riferimento
    % =====================================================================
    Wnoncostanti = genera_pesi(nnz(noncostanti), par.H, par.H2);
    N = size(Wnoncostanti, 1);
    W = zeros(N, k);  W(:, noncostanti) = Wnoncostanti;
    X = zeros(N, m);  F = zeros(N, k);  viol = zeros(N, 1);
    for a = 1:N
        X(a, :) = genera_individuo(mdl, W(a, :));
        [F(a, :), viol(a)] = valuta(mdl, X(a, :));
    end
    Fn = normalizza(F, zid, antiId);
    % Riferimento iniziale zhat: minimo di ogni obiettivo normalizzato su
    % TUTTI gli individui iniziali ammissibili (non solo sul primo o su un
    % sottoinsieme). Se nessun individuo iniziale e' ammissibile si usano
    % tutti gli individui, segnalandolo: in quel caso zhat puo' essere
    % "troppo buono" (valori di soluzioni che violano i vincoli), ma viene
    % comunque aggiornato solo con candidati ammissibili.
    if any(viol == 0)
        zhat = min(Fn(viol == 0, :), [], 1);
    else
        zhat = min(Fn, [], 1);
        warning('MOEA/D: nessun individuo iniziale ammissibile; zhat calcolato su tutti gli individui.');
    end
    fprintf('Sottoproblemi: %d | individui iniziali ammissibili: %d\n', N, nnz(viol == 0));
    arch.X = zeros(0, m);  arch.F = zeros(0, k);
    arch = archivio_esterno(arch, X(viol == 0, :), F(viol == 0, :), par.maxArchivio);

    % =====================================================================
    % 2) VICINATI: i T pesi piu' vicini a ciascun peso (distanza euclidea)
    % =====================================================================
    T = min(par.T, N);
    dist = zeros(N);
    for a = 1:N
        dist(a, :) = sum((W - W(a, :)) .^ 2, 2)'; 
    end
    [~, ord] = sort(dist, 2);
    B = ord(:, 1:T);

    storia.ammissibili = zeros(par.maxGen, 1);
    storia.archivio    = zeros(par.maxGen, 1);
    storia.minimi      = nan(par.maxGen, k);
    for t = 1:par.maxGen
        nuoviX = zeros(0, m);  nuoviF = zeros(0, k);
        for a = 1:N
            % =============================================================
            % 3) GENERAZIONE DEL CANDIDATO y per il sottoproblema a
            % =============================================================
            % insieme P di scelta: il vicinato B(a) con probabilita'
            % delta, altrimenti tutta la popolazione (Li e Zhang, 2009)
            if rand < par.delta
                pool = B(a, :);
            else
                pool = 1:N;
            end
            gen = pool(randperm(numel(pool), 2));     % due genitori distinti random
            y = genera_figlio(mdl, X(gen(1), :), X(gen(2), :), par.pc, par.pm, passiRip);
            [Fy, vy] = valuta(mdl, y);
            if vy == 0 && par.passiLocali > 0
                [y, mosso] = miglioramento_locale(mdl, y, Fy, W(a, :), zhat, par.rho, zid, antiId, par.passiLocali);
                if mosso, [Fy, vy] = valuta(mdl, y); end
            end
            fny = normalizza(Fy, zid, antiId);
            if vy == 0, nuoviX(end+1, :) = y;  nuoviF(end+1, :) = Fy; end   %#ok<AGROW>

            % =============================================================
            % 4) SOSTITUZIONE e aggiornamento del riferimento
            % =============================================================
            if strcmp(par.sostituzione, 'tesi')
                dove = a;  maxSost = 1;
            else
                dove = pool(randperm(numel(pool)));  maxSost = par.nr;
            end
            if vy == 0, zProva = min(zhat, fny); else, zProva = zhat; end
            fatte = 0;
            for j = dove
                gy = valore_g(fny, W(j, :), zProva, par.rho);
                gx = valore_g(Fn(j, :), W(j, :), zProva, par.rho);
                migliore = (vy < viol(j)) || (vy == viol(j) && gy < gx - 1e-12);
                if migliore
                    X(j, :) = y;  F(j, :) = Fy;  Fn(j, :) = fny;  viol(j) = vy;
                    fatte = fatte + 1;
                    if fatte >= maxSost, break; end
                end
            end
            if fatte > 0, zhat = zProva; end
        end
        arch = archivio_esterno(arch, nuoviX, nuoviF, par.maxArchivio);

        % ---- storia e stampa ----------------------------------------------
        amm = (viol == 0);
        storia.ammissibili(t) = nnz(amm);
        storia.archivio(t) = size(arch.X, 1);
        if any(amm), storia.minimi(t, :) = min(F(amm, :), [], 1); end
        if rem(t, par.stampaOgni) == 0 || t == 1 || t == par.maxGen
            fprintf('gen %4d | ammissibili %3d | archivio %5d | min f1 %9.1f | min f7 %8.1f\n', ...
                    t, nnz(amm), size(arch.X, 1), storia.minimi(t, 1), storia.minimi(t, 7));
        end
    end

    % =====================================================================
    % 5) Risultato
    % =====================================================================
    rango = ordinamento_non_dominato(F, viol);
    buoni = find(rango == 1 & viol == 0);
    [~, unici] = unique(F(buoni, :), 'rows', 'stable');
    buoni = buoni(unici);
    ris.popX = X(buoni, :);  ris.popF = F(buoni, :);
    [~, ord] = sort(arch.F(:, 1));
    ris.X = arch.X(ord, :);  ris.F = arch.F(ord, :);
    ris.W = W;  ris.storia = storia;  ris.par = par;
    ris.nValutazioni = N * (par.maxGen + 1);
end

% =========================================================================
function g = valore_g(Fn, w, zhat, rho)
% Scalarizzazione di Chebychev aumentata sugli obiettivi normalizzati.
% Fn puo' avere piu' righe: g e' un vettore colonna, un valore per riga.
    scarto = Fn - zhat;
    g = max(w .* abs(scarto), [], 2) + rho * sum(scarto, 2);
end

% =========================================================================
function [p, mosso] = miglioramento_locale(mdl, p, F, w, zhat, rho, zid, antiId, nPassi)
% Miglioramento euristico locale basato su g(. | w, zhat).
% Per nPassi volte si sceglie a caso un volo v e lo si sposta sullo stand
% compatibile e senza conflitti che rende minimo g, se migliore dell'attuale.
% I nuovi obiettivi si ottengono senza rivalutare tutta la soluzione:
%   f1..f6 cambiano della differenza dei coefficienti di v sui due stand,
%   f7 della differenza delle interferenze di v (dF7 di conflitti_candidati).
    m = mdl.m;  n = mdl.n;  mosso = false;
    for passo = 1:nPassi
        v = randi(m);
        [K, cand, dF7] = conflitti_candidati(mdl, p, v);
        liberi = find(~any(K, 2));              % stand senza conflitti per v
        attuale = find(cand == p(v));
        if numel(liberi) < 2, continue; end
        Fc = repmat(F, numel(liberi), 1);
        for h = 1:6
            coef = mdl.COEF(v + (cand - 1) * m + (h - 1) * m * n);
         % indice lineare degli elementi (v, s, h) per tutti gli stand s di cand
            Fc(:, h) = F(h) + coef(liberi)' - coef(attuale);
        end
        Fc(:, 7) = F(7) + dF7(liberi) - dF7(attuale);
        Fc = round(Fc, 6);                      % stesso arrotondamento di valuta.m
        g    = valore_g(normalizza(Fc, zid, antiId), w, zhat, rho);   % uno per stand libero
        gAtt = valore_g(normalizza(F,  zid, antiId), w, zhat, rho);   % soluzione attuale
        [gMin, j] = min(g);
        if gMin < gAtt - 1e-12
            p(v) = cand(liberi(j));  F = Fc(j, :);  mosso = true;
        end
    end
end

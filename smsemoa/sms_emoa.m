function ris = sms_emoa(mdl, par)
% SMS_EMOA  Algoritmo SMS-EMOA (selezione con l'ipervolume) per il problema ASAP.
%
%   ris = sms_emoa(mdl, par)
%
%   Segue lo schema della tesi (Sezione "Algoritmi basati su indicatori:
%   SMS-EMOA"):
%     1) Inizializzazione   popolazione P_0 di N individui, punto di riferimento r
%     2) Variazione         due genitori, ricombinazione, mutazione,
%                           riparazione: un solo candidato q_t per iterazione
%     3) Ordinamento        livelli R_1, ..., R_l di U_t = P_t U {q_t}
%     4) Eliminazione       dall'ultimo livello si elimina l'individuo con
%                           il minimo contributo esclusivo all'ipervolume
%                           (selezione_sms.m, calcolo esatto)
%     5) Arresto            dopo maxGen * N iterazioni
%   L'ipervolume e' calcolato sugli obiettivi normalizzati (0 = vettore
%   ideale, 1 = vettore anti-ideale) rispetto al punto r = (par.r, ..., par.r).
%
%   Parametri (struct par):
%     N            dimensione della popolazione
%     maxGen       numero di "generazioni": le iterazioni sono maxGen * N,
%                  cosi' il numero di soluzioni valutate e' lo stesso di
%                  NSGA-II con gli stessi N e maxGen
%     pc, pm       probabilita' di ricombinazione e di mutazione ([] = 2/m)
%     r            coordinata del punto di riferimento (es. 1.1)
%     rif          vettore ideale rif.zid e anti-ideale rif.antiId (1 x 7)
%     maxArchivio  (facoltativo) dimensione massima dell'archivio esterno;
%                  se manca, l'archivio non ha limiti
%     seme         seme del generatore casuale
%     stampaOgni   frequenza delle stampe a video (in generazioni)
%
%   Risultato (struct ris), con gli stessi campi di nsga2.m:
%     X, F        archivio esterno delle soluzioni ammissibili non dominate
%     popX, popF  soluzioni ammissibili non dominate della popolazione finale
%     storia      andamento per generazione

    m = mdl.m;  k = mdl.k;  N = par.N;
    if isempty(par.pm), par.pm = 2 / m; end
    if ~isfield(par, 'maxArchivio') || isempty(par.maxArchivio)
        par.maxArchivio = Inf;          % nessun limite all'archivio esterno
    end
    passiRip = 5 * m;
    rng(par.seme);
    zid = par.rif.zid;  antiId = par.rif.antiId;
    noncostanti = antiId > zid;                 % obiettivi non costanti
    r = par.r * ones(1, nnz(noncostanti));

    % =====================================================================
    % 1) INIZIALIZZAZIONE
    % =====================================================================
    P = zeros(N, m);  F = zeros(N, k);  viol = zeros(N, 1);
    for j = 1:N
        if j <= k, w = zeros(1, k);  w(j) = 1; else, w = []; end
        P(j, :) = genera_individuo(mdl, w);
        [F(j, :), viol(j)] = valuta(mdl, P(j, :));
    end
    fprintf('Popolazione iniziale: %d individui ammissibili su %d\n', nnz(viol == 0), N);
    arch.X = zeros(0, m);  arch.F = zeros(0, k);
    arch = archivio_esterno(arch, P(viol == 0, :), F(viol == 0, :), par.maxArchivio);

    storia.ammissibili = zeros(par.maxGen, 1);
    storia.archivio    = zeros(par.maxGen, 1);
    storia.minimi      = nan(par.maxGen, k);
    nuoviX = zeros(0, m);  nuoviF = zeros(0, k);
    contributoH = nan(N, 1);                    % contributi all'ipervolume gia' noti
    for it = 1:par.maxGen * N
        % =================================================================
        % 2) VARIAZIONE: un candidato q
        % =================================================================
        gen = randperm(N, 2);
        q = genera_figlio(mdl, P(gen(1), :), P(gen(2), :), par.pc, par.pm, passiRip);
        [Fq, vq] = valuta(mdl, q);
        if vq == 0, nuoviX(end+1, :) = q;  nuoviF(end+1, :) = Fq; end      %#ok<AGROW>
        U = [P; q];  FU = [F; Fq];  violU = [viol; vq];

        % =================================================================
        % 3) ORDINAMENTO: livelli di U (dominanza vincolata)
        % =================================================================
        [~, fronti] = ordinamento_non_dominato(FU, violU);
        R = fronti{end};                        % ultimo livello

        % =================================================================
        % 4) ELIMINAZIONE: minimo contributo all'ipervolume in R
        % =================================================================
        Fn = normalizza(FU, zid, antiId);
        [via, contributoH] = selezione_sms(Fn(:, noncostanti), R, contributoH, r);
        tieni = true(N + 1, 1);  tieni(via) = false;
        P = U(tieni, :);  F = FU(tieni, :);  viol = violU(tieni);

        % ---- a fine "generazione": archivio, storia e stampa ---------------
        if rem(it, N) == 0
            t = it / N;
            arch = archivio_esterno(arch, nuoviX, nuoviF, par.maxArchivio);
            nuoviX = zeros(0, m);  nuoviF = zeros(0, k);
            amm = (viol == 0);
            storia.ammissibili(t) = nnz(amm);
            storia.archivio(t) = size(arch.X, 1);
            if any(amm), storia.minimi(t, :) = min(F(amm, :), [], 1); end
            if rem(t, par.stampaOgni) == 0 || t == 1 || t == par.maxGen
                fprintf('gen %4d | ammissibili %3d | archivio %5d | min f1 %9.1f | min f7 %8.1f\n', ...
                        t, nnz(amm), size(arch.X, 1), storia.minimi(t, 1), storia.minimi(t, 7));
            end
        end
    end

    % =====================================================================
    % 5) Risultato
    % =====================================================================
    rango = ordinamento_non_dominato(F, viol);
    buoni = find(rango == 1 & viol == 0);
    [~, unici] = unique(F(buoni, :), 'rows', 'stable');
    buoni = buoni(unici);
    ris.popX = P(buoni, :);  ris.popF = F(buoni, :);
    [~, ord] = sort(arch.F(:, 1));
    ris.X = arch.X(ord, :);  ris.F = arch.F(ord, :);
    ris.storia = storia;  ris.par = par;
    ris.nValutazioni = N * (par.maxGen + 1);
end

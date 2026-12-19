function ris = nsga2(mdl, par)
% NSGA2  Algoritmo NSGA-II per il problema ASAP multiobiettivo.
%
%   ris = nsga2(mdl, par)
%
%   Segue lo schema della tesi (Sezione "Algoritmi basati sulla dominanza
%   di Pareto: NSGA-II"):
%     1) Inizializzazione        popolazione P_0 di N individui
%     2) Ordinamento e diversita' livelli di non dominanza + crowding distance
%     3) Generazione             torneo binario, ricombinazione, mutazione
%     4) Selezione               P_{t+1} dai migliori di U_t = P_t U Q_t
%     5) Arresto                 dopo maxGen generazioni
%
%   Parametri (struct par):
%     N            dimensione della popolazione
%     maxGen       numero massimo di generazioni
%     pc           probabilita' di ricombinazione
%     pm           probabilita' di mutazione di ogni gene ([] = 2/m)
%     noDuplicati  vero = elimina gli individui ripetuti da U_t
%     gruppi       obiettivi usati dalla selezione, es. {1,2,3,4,5,6,7}
%                  oppure {[1 2 3],4,5,6,7} per sommare i tre costi
%     maxArchivio  (facoltativo) dimensione massima dell'archivio esterno;
%                  se manca, l'archivio non ha limiti
%     seme         seme del generatore di numeri casuali
%     stampaOgni   frequenza delle stampe a video
%
%   Risultato (struct ris):
%     X, F       archivio delle soluzioni ammissibili non dominate trovate
%                (una per riga, codifica p) e relativi vettori obiettivo
%                (f1,...,f5,-f6,f7)
%    popX, popF  soluzioni non dominate della popolazione finale, ND_F(P_t)
%    storia      andamento per generazione: n. di ammissibili, dimensione
%                di R_1 e dell'archivio, minimo di ogni obiettivo

    m = mdl.m;  N = par.N;
    if isempty(par.pm)
        par.pm = 2 / m; 
    end
    if ~isfield(par, 'maxArchivio') || isempty(par.maxArchivio)
        par.maxArchivio = Inf;          % nessun limite all'archivio esterno
    end
    passiRip = 5 * m;                   % passi massimi di riparazione per discendente
    rng(par.seme);

    % Matrice di aggregazione A (kSel x 7): la selezione lavora sugli
    % obiettivi Fs = F * A'. Con par.gruppi = {1,2,3,4,5,6,7} A e'
    % l'identita' (sette obiettivi distinti); con {[1 2 3],4,5,6,7} i tre
    % costi vengono sommati in un solo obiettivo, e cosi' via.

    A = zeros(numel(par.gruppi), mdl.k);
    
    for g = 1:numel(par.gruppi)
        A(g, par.gruppi{g}) = 1; 
    end

    % =====================================================================
    % 1) INIZIALIZZAZIONE: popolazione P_0
    % =====================================================================
    P = zeros(N, m);  F = zeros(N, mdl.k);  viol = zeros(N, 1);
    for j = 1:N
        % pesi della costruzione golosa: i primi 7 individui privilegiano
        % un solo obiettivo ciascuno, gli altri usano pesi casuali
        if j <= mdl.k
            w = zeros(1, mdl.k);  w(j) = 1;
        else
            w = [];
        end
        P(j, :) = genera_individuo(mdl, w);
        [F(j, :), viol(j)] = valuta(mdl, P(j, :));
    end
    fprintf('Popolazione iniziale: %d individui ammissibili su %d\n', nnz(viol == 0), N);

    % Archivio esterno: raccoglie tutte le soluzioni ammissibili non
    % dominate incontrate durante la ricerca. 
    % Non influisce sull'evoluzione (genitori e selezione usano solo la popolazione), 
    % ma evita di perdere buone soluzioni: con molti obiettivi quasi tutti gli individui sono
    % tra loro non dominati e la selezione, affidata alla sola distanza di
    % affollamento, puo' scartare soluzioni di buon compromesso.
    % L'archivio e' aggiornato da archivio_esterno.m (lo stesso di MOEA/D e
    % SMS-EMOA): la dominanza e' valutata sui sette obiettivi del modello,
    % anche quando la selezione usa obiettivi aggregati (par.gruppi).
    arch.X = zeros(0, m);  arch.F = zeros(0, mdl.k);
    arch = archivio_esterno(arch, P(viol == 0, :), F(viol == 0, :), par.maxArchivio);

    rango = ordinamento_non_dominato(F * A', viol);   % livelli di P_0

    storia.ammissibili = zeros(par.maxGen, 1);
    storia.fronte      = zeros(par.maxGen, 1);
    storia.archivio    = zeros(par.maxGen, 1);
    storia.minimi      = nan(par.maxGen, mdl.k);

    for t = 1:par.maxGen
        % =================================================================
        % 2) ORDINAMENTO E DIVERSITA' della popolazione P_t
        %    (i livelli sono gia' noti dalla selezione precedente: basta
        %    calcolare la distanza di affollamento in ciascun livello)
        % =================================================================
        affoll = affollamento_per_livello(F * A', rango);

        % =================================================================
        % 3) GENERAZIONE DEI DISCENDENTI Q_t
        % =================================================================
        Q = zeros(N, m);  FQ = zeros(N, mdl.k);  violQ = zeros(N, 1);
        for j = 1:N
            % -- selezione dei due genitori con torneo binario
            g1 = P(torneo(rango, affoll), :);
            g2 = P(torneo(rango, affoll), :);

            % -- ricombinazione "a taglio temporale", mutazione e
            %    riparazione dei vincoli violati (genera_figlio.m, gli
            %    stessi operatori di MOEA/D e SMS-EMOA), poi valutazione
            figlio = genera_figlio(mdl, g1, g2, par.pc, par.pm, passiRip);
            Q(j, :) = figlio;
            [FQ(j, :), violQ(j)] = valuta(mdl, figlio);
        end

        % i discendenti ammissibili vengono proposti all'archivio esterno
        arch = archivio_esterno(arch, Q(violQ == 0, :), FQ(violQ == 0, :), par.maxArchivio);

        % =================================================================
        % 4) SELEZIONE DELLA NUOVA POPOLAZIONE da U_t = P_t U Q_t
        % =================================================================
        U = [P; Q];  FU = [F; FQ];  violU = [viol; violQ];

        % eliminazione degli individui ripetuti (se ne restano almeno N):
        % in un problema combinatorio le copie tendono a riempire la
        % popolazione e a ridurre la diversita'
        if par.noDuplicati
            [~, primi] = unique(U, 'rows', 'stable');
            if numel(primi) >= N
                U = U(primi, :);  FU = FU(primi, :);  violU = violU(primi);
            end
        end

        [~, fronti] = ordinamento_non_dominato(FU * A', violU);
        scelti = [];  rangoSel = [];
        for j = 1:numel(fronti)
            R = fronti{j};
            if numel(scelti) + numel(R) <= N
                scelti = [scelti; R]; %#ok<AGROW>      % il livello entra tutto
                rangoSel = [rangoSel; repmat(j, numel(R), 1)]; %#ok<AGROW>
            else
                % il livello non entra tutto: si tengono gli individui
                % con distanza di affollamento maggiore
                c = distanza_affollamento(FU(R, :) * A');
                [~, ord] = sort(c, 'descend');
                nRest = N - numel(scelti);
                scelti = [scelti; R(ord(1:nRest))]; %#ok<AGROW>
                rangoSel = [rangoSel; repmat(j, nRest, 1)]; %#ok<AGROW>
                break;
            end
        end
        P = U(scelti, :);  F = FU(scelti, :);  viol = violU(scelti);
        % I livelli di P_{t+1} coincidono con quelli di U_t: P_{t+1} contiene
        % per intero i livelli precedenti a quello tagliato, quindi chi
        % dominava un individuo e' ancora presente. Non serve ricalcolarli.
        rango = rangoSel;

        % =================================================================
        % 5) Storia e stampa
        % =================================================================
        amm = (viol == 0);
        storia.ammissibili(t) = nnz(amm);
        if any(amm), storia.minimi(t, :) = min(F(amm, :), [], 1); end
        storia.fronte(t) = nnz(rango == 1 & amm);
        storia.archivio(t) = size(arch.X, 1);
        if rem(t, par.stampaOgni) == 0 || t == 1 || t == par.maxGen
            fprintf('gen %4d | ammissibili %3d | |R_1| %3d | archivio %5d | min f1 %9.1f | min f7 %8.1f\n', ...
                    t, storia.ammissibili(t), storia.fronte(t), size(arch.X, 1), ...
                    storia.minimi(t, 1), storia.minimi(t, 7));
        end
    end

    % =====================================================================
    % Risultato
    %   ris.X, ris.F       archivio esterno: approssimazione della frontiera
    %   ris.popX, ris.popF ND_F(P_t): soluzioni non dominate e ammissibili
    %                      della popolazione finale (schema della tesi)
    % =====================================================================
    rango = ordinamento_non_dominato(F * A', viol);
    buoni = find(rango == 1 & viol == 0);
    [~, unici] = unique(F(buoni, :), 'rows', 'stable');     % un rappresentante per punto
    buoni = buoni(unici);
    ris.popX = P(buoni, :);  ris.popF = F(buoni, :);

    if isempty(arch.X)
        warning('Nessuna soluzione ammissibile trovata: aumentare maxGen o N.');
    end
    [~, ord] = sort(arch.F(:, 1));                          % ordinate per f1 crescente
    ris.X = arch.X(ord, :);  ris.F = arch.F(ord, :);
    ris.storia = storia;
    ris.par = par;
end

% =========================================================================
function affoll = affollamento_per_livello(F, rango)
% Distanza di affollamento di ogni individuo, calcolata nel suo livello.
    affoll = zeros(size(F, 1), 1);
    for j = 1:max(rango)
        R = find(rango == j);
        affoll(R) = distanza_affollamento(F(R, :));
    end
end

% =========================================================================
function vincitore = torneo(rango, affoll)
% Torneo binario: tra due individui estratti a caso vince quello con rango
% minore; a parita' di rango quello con distanza di affollamento maggiore;
% in caso di ulteriore parita' si sceglie a caso.
    N = numel(rango);
    a = randi(N);  b = randi(N);
    if     rango(a) < rango(b),   vincitore = a;
    elseif rango(b) < rango(a),   vincitore = b;
    elseif affoll(a) > affoll(b), vincitore = a;
    elseif affoll(b) > affoll(a), vincitore = b;
    elseif rand < 0.5,            vincitore = a;
    else,                         vincitore = b;
    end
end

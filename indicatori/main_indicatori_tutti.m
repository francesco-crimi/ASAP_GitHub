%% ========================================================================
%  MAIN_INDICATORI_TUTTI
%  Confronto di TUTTI i metodi: metodi DETERMINISTICI (un solo file di
%  risultati, es. Chebyshev aumentato con la griglia di pesi, somma pesata)
%  e metodi STOCASTICI (un file per seme, es. NSGA-II, MOEA/D, SMS-EMOA,
%  epsilon-vincoli con le soglie estratte a caso). I risultati vengono
%  stampati nella finestra dei comandi e salvati in un file .mat, da cui
%  grafici_tabelle_tutti.m produce box plot e tabelle.
%  (Il confronto dei soli metodi evolutivi e' in main_indicatori_evolutivi.m.)
%
%  ALL'AVVIO il programma chiede: gli scali, i metodi deterministici (per
%  ognuno cerca UN file: Risultati_<Metodo>_<Scalo>.xlsx, oppure, se manca,
%  il file _seme<k> con il seme piu' basso), i metodi stocastici (per
%  ognuno cerca i file Risultati_<Metodo>_<Scalo>_seme<k>.xlsx dei semi
%  scelti) e i semi. Si usano i semi comuni a tutti i metodi stocastici.
%  Accanto a ogni .xlsx si leggono i .mat (_soluzioni.mat e, per le
%  scalarizzazioni, il .mat completo), molto piu' veloci.
%
%  SCALARIZZAZIONI: TRE INSIEMI. Per ogni file di una scalarizzazione,
%  frontiere_scalarizzazioni.m costruisce da TUTTI i sottoproblemi con
%  soluzione ammissibile tre insiemi non dominati:
%    A_ott  solo ottimi certificati da CPLEX (Stato == "ottimo");
%    A_tol  ottimi, oppure gap relativo <= tolRel %, oppure gap assoluto
%           <= tolAbs (predefiniti 5% e 0,02);
%    A_all  tutte le soluzioni (nessun filtro sul gap).
%  Ogni confronto viene fatto TRE VOLTE, una per livello: nel confronto del
%  livello L ogni scalarizzazione entra con il suo insieme A_L, i metodi
%  evolutivi con il loro archivio (uguale nei tre livelli). La tabella di
%  sensibilita' affianca, per ogni scalarizzazione, i valori nei tre livelli:
%  mostra quanto i risultati dipendono dalla tolleranza scelta.
%  Un insieme vuoto (es. A_ott di Chebyshev su Catania) ha n = 0 e tutti
%  gli altri indicatori NaN.
%
%  INDICATORI (obiettivi normalizzati non costanti, tutti da minimizzare)
%    n      numero di punti dell'insieme
%    ND     punti dell'insieme non dominati dagli altri insiemi confrontati
%    NOS    ND / n
%    Quota  ND / |R|, R = punti non dominati dell'unione degli insiemi
%    SP     spaziatura (spaziatura.m)
%    HV     ipervolume rispetto a r (ipervolume.m);  HI_rel = HV / r^k
%    I_eps  indicatore epsilon-binario (indicatore_epsilon.m)
%
%  CONFRONTO SEME PER SEME. Per ogni seme s comune ai metodi stocastici:
%  nel confronto entrano tutti i metodi stocastici con il seme s e TUTTI i
%  metodi deterministici (lo stesso insieme in ogni seme). Si calcolano ND,
%  NOS, Quota sull'unione e I_eps(A_s, B_s) per ogni coppia ordinata.
%  Poi media e deviazione standard sui semi:
%    - metodi stocastici: tutti gli indicatori;
%    - metodi deterministici: n, SP, HV e HI_rel sono un valore unico (lo
%      stesso insieme), mentre ND, NOS, Quota e I_eps cambiano da seme a
%      seme perche' cambiano gli insiemi con cui sono confrontati, quindi
%      ne vengono riportate media e deviazione standard.
%  n, SP, HV e HI_rel di ogni insieme sono calcolati una sola volta.
%
%  IPERVOLUME. Esatto (WFG) fino a maxEsatto punti, Monte Carlo con
%  nCampioni campioni oltre.
%
%  RISULTATI SALVATI. Con salva = true, nella cartella dei risultati:
%      Indicatori_tutti_<data_ora>.mat
%  con la struct "ind" (un elemento per scalo, campi descritti in fondo
%  allo script) e la struct "impostazioni". Con scriviFrontiere = true si
%  scrive anche, per ogni file di scalarizzazione, l'Excel delle tre
%  frontiere con le assegnazioni:  risultati/frontiere/Frontiere_<...>.xlsx
%
%  Servono le funzioni della cartella comune (file_risultati, leggi_frontiera,
%  insieme_non_dominato, rapporto_non_dominati, spaziatura, ipervolume,
%  indicatore_epsilon, normalizza, carica_riferimenti) e
%  frontiere_scalarizzazioni.m (in questa cartella).
% =========================================================================
clear; clc;
cartIndicatori = fileparts(mfilename('fullpath'));
radice = fileparts(cartIndicatori);                         % cartella principale
addpath(fullfile(radice, 'comune'), cartIndicatori);
tInizio = tic;

%% 1) Impostazioni (non chieste all'avvio) ---------------------------------------
cartella  = fullfile(radice, 'risultati');                  % file dei risultati
r         = 1.1;            % punto di riferimento dell'ipervolume (obiettivi normalizzati)
% maxEsatto = Inf;          % ipervolume sempre esatto
maxEsatto = 3000;           % esatto fino a questo numero di punti, Monte Carlo oltre
nCampioni = 700000;         % campioni della stima Monte Carlo
semeMC    = 1;              % seme del generatore casuale (stima Monte Carlo)
tolEps    = 1e-9;           % I_eps <= tolEps conta come copertura completa
tolRel    = 5;              % A_tol: gap relativo <= tolRel (%) ...
tolAbs    = 0.02;           % ... oppure gap assoluto <= tolAbs
scriviFrontiere = true;     % true = Excel delle tre frontiere di ogni file di scalarizzazione
stampaSemi = false;         % true = stampa anche i valori di ogni seme
salva     = true;           % true = salva i risultati in un file .mat
% metodi riconosciuti come scalarizzazioni anche senza il .mat completo
% (purche' l'Excel abbia il foglio 'Parametri')
scalarizzazioniNote = {'Chebyshev', 'EpsVincoli', 'SommaPesata'};
% nomi accettati all'avvio (maiuscole/minuscole indifferenti) e nomi da stampare
noti = {'NSGA2', 'MOEAD', 'SMSEMOA', 'Chebyshev', 'EpsVincoli', 'SommaPesata'};
nomi = struct('NSGA2', 'NSGA-II', 'MOEAD', 'MOEA/D', 'SMSEMOA', 'SMS-EMOA', ...
              'Chebyshev', 'Chebyshev aum.', 'EpsVincoli', 'eps-vincoli', ...
              'SommaPesata', 'Somma pesata');
pm = char(177);             % simbolo +-

%% 2) Scelte all'avvio -----------------------------------------------------------
riga();  fprintf('CONFRONTO DI TUTTI I METODI (deterministici e stocastici)\n');  riga();
fprintf('Cartella dei risultati: %s\n\n', cartella);
scali = chiedi_scali('Scali, separati da spazi [Catania]: ', 'Catania');
det   = chiedi_metodi('Metodi DETERMINISTICI, un solo file ciascuno ("-" = nessuno) [Chebyshev]: ', ...
                      'Chebyshev', noti);
sto   = chiedi_metodi('Metodi STOCASTICI, un file per seme ("-" = nessuno) [NSGA2 MOEAD SMSEMOA EpsVincoli]: ', ...
                      'NSGA2 MOEAD SMSEMOA EpsVincoli', noti);
comuni = intersect(lower(det), lower(sto));
if ~isempty(comuni)
    error('Un metodo non puo'' essere sia deterministico sia stocastico: %s', strjoin(comuni, ', '));
end
if isempty(det) && isempty(sto), error('Nessun metodo scelto.'); end
semi = [];
if ~isempty(sto), semi = chiedi_semi('Semi dei metodi stocastici [1:30]: '); end

metodi = [det, sto];  J = numel(metodi);
stoc = [false(1, numel(det)), true(1, numel(sto))];
nomeM = cell(1, J);
for j = 1:J
    if isfield(nomi, metodi{j}), nomeM{j} = nomi.(metodi{j}); else, nomeM{j} = metodi{j}; end
end
livelli     = {'ott', 'tol', 'all'};
nomiLivelli = {'A_ott', sprintf('A_%g%%', tolRel), 'A_all'};
descrLivelli = {'solo ottimi certificati', ...
                sprintf('ottimi, o gap relativo <= %g%%, o gap assoluto <= %g', tolRel, tolAbs), ...
                'tutte le soluzioni ammissibili'};
col      = {'n', 'ND', 'NOS', 'Quota', 'SP', 'HV', 'HI_rel'};
cifre    = [1 1 3 3 4 4 4];
colUnari = [1 5 6 7];       % n, SP, HV, HI_rel: propri dell'insieme
colDiag  = {'problemi', 'ottimo', 'non certificato', 'inammissibile', 'nessuna soluzione', ...
            'non ammissibile', 'gruppo ott', 'gruppo tol', '|A_ott|', '|A_tol|', '|A_all|', 'tempo (s)'};
colSens  = {'sottoproblemi', 'n', 'ND', 'NOS', 'Quota', 'SP', 'HV', 'HI_rel'};
opzFr    = struct('tolRel', tolRel, 'tolAbs', tolAbs);
cartFront = fullfile(cartella, 'frontiere');

%% 3) Scalo per scalo ---------------------------------------------------------------
ind = [];
for a = 1:numel(scali)
    scalo = scali{a};
    fprintf('\n');  riga();  fprintf('SCALO %s\n', upper(scalo));  riga();

    % --- file dei metodi deterministici: uno per metodo -----------------------------
    presente = false(1, J);  fileDet = cell(1, J);  semiM = cell(1, J);  fileSto = cell(1, J);
    for j = find(~stoc)
        [f, s, nTrov] = file_deterministico(cartella, metodi{j}, scalo);
        if isempty(f)
            fprintf('  %-16s deterministico: nessun file, escluso\n', nomeM{j});  continue;
        end
        fileDet{j} = f;  presente(j) = true;
        [~, b] = fileparts(f);
        if isnan(s)
            fprintf('  %-16s deterministico: %s\n', nomeM{j}, b);
        elseif nTrov > 1
            fprintf('  %-16s deterministico: %s (trovati %d file con seme: uso il seme %d)\n', ...
                    nomeM{j}, b, nTrov, s);
        else
            fprintf('  %-16s deterministico: %s\n', nomeM{j}, b);
        end
    end
    % --- file dei metodi stocastici: uno per seme -------------------------------------
    for j = find(stoc)
        [Ff, Sm] = file_risultati(cartella, metodi{j}, scalo);
        ok = ~isnan(Sm) & ismember(Sm, semi);
        if ~any(ok)
            fprintf('  %-16s stocastico: nessun file con i semi scelti, escluso\n', nomeM{j});  continue;
        end
        fileSto{j} = Ff(ok);  semiM{j} = Sm(ok);  presente(j) = true;
        mancanti = setdiff(semi, Sm(ok));
        fprintf('  %-16s stocastico: %d file', nomeM{j}, nnz(ok));
        if ~isempty(mancanti), fprintf(' (mancano i semi %s)', mat2str(mancanti)); end
        fprintf('\n');
    end
    pres = find(presente);
    js = pres(stoc(pres));
    if numel(pres) < 2
        fprintf('%s: meno di due metodi con file dei risultati, scalo saltato.\n', scalo);  continue;
    end
    if isempty(js)
        sc = NaN;                                   % solo deterministici: un solo confronto
    else
        sc = semi(:)';
        for j = js, sc = intersect(sc, semiM{j}); end
        if isempty(sc)
            fprintf('%s: nessun seme comune ai metodi stocastici, scalo saltato.\n', scalo);  continue;
        end
        for j = js
            esclusi = setdiff(semiM{j}, sc);
            if ~isempty(esclusi)
                fprintf('  %s: semi senza corrispondenza negli altri metodi stocastici, esclusi: %s\n', ...
                        nomeM{j}, mat2str(esclusi));
            end
        end
    end
    nS = numel(sc);
    fprintf('Semi usati: %s\n', mat2str(sc));

    % --- lettura degli insiemi ----------------------------------------------------------
    % Aset{j, h, L}: insieme del metodo j, seme h, livello L. Per i metodi
    % deterministici si usa solo h = 1, per i metodi non scalarizzati solo L = 1.
    scal = false(1, J);
    Aset = cell(J, nS, 3);  fileUsati = cell(J, nS);
    nSott = nan(J, 3, nS);  diagn = nan(J, numel(colDiag), nS);
    for j = pres
        if stoc(j), hh = 1:nS; else, hh = 1; end
        tLett = tic;
        for h = hh
            if stoc(j), f = fileSto{j}{semiM{j} == sc(h)}; else, f = fileDet{j}; end
            if h == hh(1), scal(j) = e_scalarizzazione(f, metodi{j}, scalarizzazioniNote); end
            if scal(j)
                opzF = opzFr;
                if scriviFrontiere
                    [~, b] = fileparts(f);
                    opzF.fileExcel = fullfile(cartFront, [regexprep(b, '^Risultati_', 'Frontiere_') '.xlsx']);
                end
                fr = frontiere_scalarizzazioni(f, opzF);
                Aset{j, h, 1} = fr.ott.Fn;  Aset{j, h, 2} = fr.tol.Fn;  Aset{j, h, 3} = fr.all.Fn;
                c = fr.conteggi;
                d = [c.problemi, c.ottimo, c.nonCertificato, c.inammissibile, c.nessunaSoluzione, ...
                     c.nonAmmissibile, c.gruppoOtt, c.gruppoTol, size(fr.ott.F, 1), size(fr.tol.F, 1), ...
                     size(fr.all.F, 1), c.tempo];
                ns = [c.gruppoOtt, c.gruppoTol, c.validi];
            else
                Aset{j, h, 1} = leggi_frontiera(f);
                d = nan(1, numel(colDiag));  ns = nan(1, 3);
            end
            if stoc(j)
                diagn(j, :, h) = d;  nSott(j, :, h) = ns;  fileUsati{j, h} = f;
            else
                for h2 = 1:nS, diagn(j, :, h2) = d;  nSott(j, :, h2) = ns;  fileUsati{j, h2} = f; end
            end
        end
        if scal(j), tipo = 'scalarizzazione, 3 insiemi'; else, tipo = 'un insieme'; end
        fprintf('  letto %-16s (%s, %d file) in %.1f s\n', nomeM{j}, tipo, numel(hh), toc(tLett));
    end

    % --- obiettivi non costanti: quelli che variano in almeno un insieme letto -------
    mn = inf(1, 7);  mx = -inf(1, 7);
    for t = 1:numel(Aset)
        A = Aset{t};
        if ~isempty(A), mn = min(mn, min(A, [], 1));  mx = max(mx, max(A, [], 1)); end
    end
    nc = mx > mn;  k = nnz(nc);
    for j = pres
        if stoc(j), hh = 1:nS; else, hh = 1; end
        if scal(j), LL = 1:3; else, LL = 1; end
        for h = hh
            for L = LL
                A = Aset{j, h, L};
                if isempty(A), Aset{j, h, L} = zeros(0, k); else, Aset{j, h, L} = A(:, nc); end
            end
        end
    end
    fprintf('Obiettivi non costanti: %d (%s)\n', k, mat2str(find(nc)));

    % --- n, SP, HV, HI_rel di ogni insieme (una sola volta) ------------------------------
    Un = nan(J, nS, 3, 4);  HVerr = nan(J, nS, 3);  HVmet = repmat({''}, J, nS, 3);
    for j = pres
        if stoc(j), hh = 1:nS; else, hh = 1; end
        if scal(j), LL = 1:3; else, LL = 1; end
        tHV = tic;
        for h = hh
            for L = LL
                A = Aset{j, h, L};
                if isempty(A)
                    Un(j, h, L, :) = [0, NaN, NaN, NaN];  HVmet{j, h, L} = '-';
                else
                    [hv, err, met] = ipervolume_insieme(A, r, maxEsatto, nCampioni, semeMC);
                    Un(j, h, L, :) = [size(A, 1), spaziatura(A), hv, hv / r ^ k];
                    HVerr(j, h, L) = err;  HVmet{j, h, L} = met;
                end
            end
        end
        fprintf('  ipervolume e spaziatura di %-16s in %.1f s\n', nomeM{j}, toc(tHV));
    end

    % --- confronti seme per seme, un livello alla volta --------------------------------------
    V = cell(1, 3);  E = cell(1, 3);  media = cell(1, 3);  ds = cell(1, 3);
    epsMedia = cell(1, 3);  epsDs = cell(1, 3);  epsMed = cell(1, 3);
    frazMeglio = cell(1, 3);  frazCopre = cell(1, 3);
    for L = 1:3
        VL = nan(J, 7, nS);  EL = nan(J, J, nS);
        for h = 1:nS
            A = cell(1, J);  u = nan(J, 4);
            for j = pres
                if stoc(j), hj = h; else, hj = 1; end
                if scal(j), Lj = L; else, Lj = 1; end
                A{j} = Aset{j, hj, Lj};
                u(j, :) = squeeze(Un(j, hj, Lj, :))';
            end
            ne = pres(~cellfun(@isempty, A(pres)));          % insiemi non vuoti
            nos = [];  quota = [];  nND = [];
            if ~isempty(ne), [nos, quota, nND] = rapporto_non_dominati(A(ne)); end
            for j = pres
                t = find(ne == j, 1);
                if isempty(t)
                    VL(j, :, h) = [u(j, 1), NaN, NaN, NaN, NaN, NaN, NaN];
                else
                    VL(j, :, h) = [u(j, 1), nND(t), nos(t), quota(t), u(j, 2), u(j, 3), u(j, 4)];
                end
            end
            for i1 = pres
                for j1 = pres
                    if i1 ~= j1, EL(i1, j1, h) = indicatore_epsilon(A{i1}, A{j1}); end
                end
            end
        end
        V{L} = VL;  E{L} = EL;
        media{L} = mean(VL, 3, 'omitnan');
        ds{L} = std(VL, 0, 3, 'omitnan');
        % I_eps: media, deviazione standard, mediana e frazioni sui semi
        Mea = nan(J);  Dse = nan(J);  Med = nan(J);  Meglio = nan(J);  Copre = nan(J);
        for i1 = pres
            for j1 = pres
                if i1 == j1, continue; end
                eij = squeeze(EL(i1, j1, :));  eji = squeeze(EL(j1, i1, :));
                v = eij(isfinite(eij));
                if ~isempty(v)
                    Mea(i1, j1) = mean(v);  Dse(i1, j1) = std(v);  Med(i1, j1) = median(v);
                    Copre(i1, j1) = mean(v <= tolEps);
                end
                okk = isfinite(eij) & isfinite(eji);
                if any(okk), Meglio(i1, j1) = mean(eij(okk) < eji(okk)); end
            end
        end
        epsMedia{L} = Mea;  epsDs{L} = Dse;  epsMed{L} = Med;
        frazMeglio{L} = Meglio;  frazCopre{L} = Copre;

        % --- stampa del livello ------------------------------------------------------------
        fprintf('\n%s, confronto %s (%s), %d semi: media %s deviazione standard\n', ...
                upper(scalo), nomiLivelli{L}, descrLivelli{L}, nS, pm);
        fprintf('%-30s', 'Metodo');  fprintf('%20s', col{:});  fprintf('\n');
        for j = pres
            fprintf('%-30s', etichetta_metodo(nomeM{j}, stoc(j), scal(j), nomiLivelli{L}));
            for c = 1:7
                if ~stoc(j) && ismember(c, colUnari)
                    s = numero(media{L}(j, c), cifre(c));
                else
                    s = [numero(media{L}(j, c), cifre(c)) ' ' pm ' ' numero(ds{L}(j, c), cifre(c))];
                end
                fprintf('%20s', s);
            end
            fprintf('\n');
        end
        if any(~stoc(pres))
            fprintf(['(*) deterministico: n, SP, HV e HI_rel sono un valore unico; ND, NOS e Quota ' ...
                     'sono media %s dev. st. sui semi\n'], pm);
        end
        nomiP = nomeM(pres);
        for t = 1:numel(pres), if ~stoc(pres(t)), nomiP{t} = [nomiP{t} '*']; end, end
        stampa_matrice(sprintf('I_eps(A_s, B_s), %s: media sui semi (A = riga, B = colonna)', nomiLivelli{L}), ...
                       nomiP, Mea(pres, pres), '%16.4f');
        stampa_matrice('I_eps(A_s, B_s): deviazione standard sui semi', nomiP, Dse(pres, pres), '%16.4f');
        stampa_matrice('frazione di semi con I_eps(A_s, B_s) < I_eps(B_s, A_s)', nomiP, ...
                       Meglio(pres, pres), '%16.2f');
        stampa_matrice('frazione di semi con I_eps(A_s, B_s) <= 0 (A_s copre B_s)', nomiP, ...
                       Copre(pres, pres), '%16.2f');
        if stampaSemi
            fprintf('\nValori di ogni seme (%s)\n%-30s %5s', nomiLivelli{L}, 'Metodo', 'seme');
            fprintf('%10s', col{:});  fprintf('\n');
            for h = 1:nS
                for j = pres
                    fprintf('%-30s %5d', etichetta_metodo(nomeM{j}, stoc(j), scal(j), nomiLivelli{L}), sc(h));
                    fprintf('%10.4f', VL(j, :, h));  fprintf('\n');
                end
            end
        end
    end

    % --- ipervolume: dove e' stato stimato con Monte Carlo ------------------------------------
    for j = pres
        mc = strcmp(squeeze(HVmet(j, :, :)), 'montecarlo');
        if any(mc(:))
            e = HVerr(j, :, :);
            fprintf('Ipervolume di %s stimato con Monte Carlo in %d casi (max err(HV) = %.6f)\n', ...
                    nomeM{j}, nnz(mc), max(e(:), [], 'omitnan'));
        end
    end

    % --- tabella di sensibilita' alla tolleranza (scalarizzazioni) ----------------------------
    SensM = nan(J, 3, numel(colSens));  SensD = nan(J, 3, numel(colSens));
    jsc = pres(scal(pres));
    if ~isempty(jsc)
        fprintf('\nTABELLA DI SENSIBILITA'' ALLA TOLLERANZA (%s): media %s dev. st. sui semi\n', upper(scalo), pm);
        fprintf('%-18s %-8s', 'Metodo', 'Insieme');  fprintf('%18s', colSens{:});  fprintf('\n');
        for j = jsc
            for L = 1:3
                ns = squeeze(nSott(j, L, :));
                SensM(j, L, :) = [mean(ns, 'omitnan'), media{L}(j, 1:7)];
                SensD(j, L, :) = [std(ns, 'omitnan'), ds{L}(j, 1:7)];
                fprintf('%-18s %-8s', [nomeM{j} ternario(stoc(j), '', '*')], nomiLivelli{L});
                cf = [1, cifre];
                for c = 1:numel(colSens)
                    if ~stoc(j) && (c == 1 || ismember(c - 1, colUnari))
                        s = numero(SensM(j, L, c), cf(c));
                    else
                        s = [numero(SensM(j, L, c), cf(c)) ' ' pm ' ' numero(SensD(j, L, c), cf(c))];
                    end
                    fprintf('%18s', s);
                end
                fprintf('\n');
            end
        end

        % --- esiti dei sottoproblemi -----------------------------------------------------------
        fprintf('\nSOTTOPROBLEMI DELLE SCALARIZZAZIONI (%s): media sui semi per i metodi stocastici\n', upper(scalo));
        fprintf('%-18s', 'Metodo');  fprintf('%13s', colDiag{:});  fprintf('\n');
        for j = jsc
            fprintf('%-18s', [nomeM{j} ternario(stoc(j), '', '*')]);
            fprintf('%13.1f', mean(diagn(j, :, :), 3, 'omitnan'));  fprintf('\n');
        end
        fprintf(['(gruppo ott/tol = sottoproblemi che entrano nel gruppo, prima del filtro di non ' ...
                 'dominanza; |A_x| = punti non dominati)\n']);
    end

    % --- risultati dello scalo per il file .mat -------------------------------------------------
    taglia3 = @(X) X(pres, :, :);
    s = struct('scalo', scalo, 'metodi', {metodi(pres)}, 'nomiMetodi', {nomeM(pres)}, ...
               'stocastico', stoc(pres), 'scalarizzazione', scal(pres), 'semi', sc(:)', ...
               'livelli', {livelli}, 'nomiLivelli', {nomiLivelli}, 'descrizioneLivelli', {descrLivelli}, ...
               'obiettiviUsati', find(nc), 'colonne', {col}, ...
               'V', {cellfun(taglia3, V, 'UniformOutput', false)}, ...
               'E', {cellfun(@(X) X(pres, pres, :), E, 'UniformOutput', false)}, ...
               'media', {cellfun(@(X) X(pres, :), media, 'UniformOutput', false)}, ...
               'ds', {cellfun(@(X) X(pres, :), ds, 'UniformOutput', false)}, ...
               'epsMedia', {cellfun(@(X) X(pres, pres), epsMedia, 'UniformOutput', false)}, ...
               'epsDs', {cellfun(@(X) X(pres, pres), epsDs, 'UniformOutput', false)}, ...
               'epsMediana', {cellfun(@(X) X(pres, pres), epsMed, 'UniformOutput', false)}, ...
               'frazioneMeglio', {cellfun(@(X) X(pres, pres), frazMeglio, 'UniformOutput', false)}, ...
               'frazioneCopre', {cellfun(@(X) X(pres, pres), frazCopre, 'UniformOutput', false)}, ...
               'nSottoproblemi', nSott(pres, :, :), ...
               'diagnostica', diagn(pres, :, :), 'colonneDiagnostica', {colDiag}, ...
               'sensibilitaMedia', SensM(pres, :, :), 'sensibilitaDs', SensD(pres, :, :), ...
               'colonneSensibilita', {colSens}, ...
               'HVerr', HVerr(pres, :, :), 'metodoHV', {HVmet(pres, :, :)}, ...
               'file', {fileUsati(pres, :)});
    if isempty(ind), ind = s; else, ind(end+1) = s; end %#ok<SAGROW>
end

%% 4) Salvataggio dei risultati -----------------------------------------------------------
tempoTotale = toc(tInizio);
fprintf('\nTempo totale: %.1f s\n', tempoTotale);
if salva && ~isempty(ind)
    impostazioni = struct('scali', {scali}, 'deterministici', {det}, 'stocastici', {sto}, ...
                          'semiRichiesti', semi, 'cartella', cartella, 'r', r, ...
                          'maxEsatto', maxEsatto, 'nCampioni', nCampioni, 'semeMC', semeMC, ...
                          'tolEps', tolEps, 'tolRel', tolRel, 'tolAbs', tolAbs, ...
                          'data', datestr(now, 'yyyy-mm-dd HH:MM:SS'), ...
                          'versioneMatlab', version, 'tempoTotale', tempoTotale); %#ok<TNOW1,DATST>
    fileMat = fullfile(cartella, sprintf('Indicatori_tutti_%s.mat', datestr(now, 'yyyymmdd_HHMMSS'))); %#ok<TNOW1,DATST>
    save(fileMat, 'ind', 'impostazioni');
    fprintf('Risultati salvati in %s\n', fileMat);
    fprintf('Box plot e tabelle: eseguire grafici_tabelle_tutti.m\n');
end
%  CONTENUTO DI ind(g) (uno per scalo; J = metodi presenti, S = semi, L = 3 livelli)
%    scalo, metodi, nomiMetodi        scalo e metodi (nell'ordine delle righe)
%    stocastico (1 x J)               true per i metodi stocastici
%    scalarizzazione (1 x J)          true per i metodi con tre insiemi A_ott, A_tol, A_all
%    semi (1 x S)                     semi usati (NaN se tutti deterministici)
%    livelli, nomiLivelli, descrizioneLivelli   {'ott','tol','all'}, {'A_ott','A_5%','A_all'}, ...
%    obiettiviUsati                   indici degli obiettivi non costanti (k = numero)
%    colonne                          {'n','ND','NOS','Quota','SP','HV','HI_rel'}
%    V        {1 x 3}  (J x 7 x S)    V{L}(j, c, h) = indicatore c del metodo j, seme h, livello L
%    E        {1 x 3}  (J x J x S)    E{L}(i, j, h) = I_eps(A_h, B_h), A = metodo i, B = metodo j
%    media, ds {1 x 3} (J x 7)        media e deviazione standard di V{L} sui semi
%    epsMedia, epsDs, epsMediana, frazioneMeglio, frazioneCopre  {1 x 3} (J x J)
%    nSottoproblemi (J x 3 x S)       sottoproblemi dei gruppi ott, tol, all (NaN se non scalarizzazione)
%    diagnostica (J x 12 x S), colonneDiagnostica   esiti dei sottoproblemi, |A_ott|, |A_tol|, |A_all|, tempo
%    sensibilitaMedia, sensibilitaDs (J x 3 x 8), colonneSensibilita   tabella di sensibilita'
%    HVerr (J x S x 3), metodoHV (J x S x 3)   errore e metodo dell'ipervolume (deterministici: solo h = 1;
%                                               non scalarizzazioni: solo L = 1)
%    file (J x S)                     file dei risultati usati

%% ==================================================================================
%  Funzioni locali
% ==================================================================================
function [hv, err, met] = ipervolume_insieme(A, r, maxEsatto, nCampioni, semeMC)
% ipervolume di un insieme gia' non dominato: esatto fino a maxEsatto punti, altrimenti Monte Carlo
    if size(A, 1) <= maxEsatto, met = 'esatto'; else, met = 'montecarlo'; end
    rng(semeMC);
    [hv, err, met] = ipervolume(A, r, met, nCampioni, true);
end

function [f, seme, nTrovati] = file_deterministico(cartella, metodo, scalo)
% il file unico Risultati_<metodo>_<scalo>.xlsx, oppure il file con il seme piu' basso
    f = '';  seme = [];  nTrovati = 0;
    unico = fullfile(cartella, sprintf('Risultati_%s_%s.xlsx', metodo, scalo));
    if exist(unico, 'file') == 2 || exist(strrep(unico, '.xlsx', '_soluzioni.mat'), 'file') == 2
        f = unico;  seme = NaN;  nTrovati = 1;  return;
    end
    [Ff, Sm] = file_risultati(cartella, metodo, scalo);
    if ~isempty(Ff), f = Ff{1};  seme = Sm(1);  nTrovati = numel(Ff); end
end

function s = e_scalarizzazione(file, metodo, note)
% vero se il file contiene i dati dei sottoproblemi (.mat completo con
% 'dettaglio', oppure foglio 'Parametri' per i metodi di scalarizzazione noti)
    [c, b] = fileparts(file);
    fTot = fullfile(c, [b '.mat']);
    s = false;
    if exist(fTot, 'file') == 2
        v = whos('-file', fTot);
        s = any(strcmp({v.name}, 'dettaglio'));
        if s, return; end
    end
    if any(strcmpi(metodo, note)) && exist(file, 'file') == 2
        try
            s = any(strcmp(sheetnames(file), 'Parametri'));
        catch
            s = false;
        end
        if ~s
            fprintf('  ATTENZIONE: %s non ha i dati dei sottoproblemi: usata solo la frontiera salvata.\n', b);
        end
    end
end

function et = etichetta_metodo(nome, stocastico, scalarizzazione, livello)
% nome da stampare: [livello] per le scalarizzazioni, * per i deterministici
    et = nome;
    if scalarizzazione, et = [et ' [' livello ']']; end
    if ~stocastico, et = [et ' *']; end
end

function s = numero(x, cifre)
    if ~isfinite(x), s = '-'; else, s = sprintf('%.*f', cifre, x); end
end

function s = ternario(c, a, b)
    if c, s = a; else, s = b; end
end

function scali = chiedi_scali(domanda, predefinito)
    validi = {'Trapani', 'Catania', 'Roma'};
    while true
        s = strtrim(input(domanda, 's'));
        if isempty(s), s = predefinito; end
        t = strsplit(strrep(s, ',', ' '));  t = t(~cellfun(@isempty, t));
        [ok, pos] = ismember(lower(t), lower(validi));
        if ~isempty(t) && all(ok), scali = validi(unique(pos, 'stable'));  return; end
        fprintf('  scali ammessi: Trapani, Catania, Roma.\n');
    end
end

function lista = chiedi_metodi(domanda, predefinito, noti)
% metodi separati da spazi; i nomi noti vengono scritti come nei file
    s = strtrim(input(domanda, 's'));
    if isempty(s), s = predefinito; end
    lista = {};
    if strcmp(s, '-'), return; end
    t = strsplit(strrep(s, ',', ' '));  t = t(~cellfun(@isempty, t));
    for i = 1:numel(t)
        p = find(strcmpi(t{i}, noti), 1);
        if ~isempty(p), t{i} = noti{p}; end
    end
    [~, u] = unique(lower(t), 'stable');
    lista = t(u);
end

function semi = chiedi_semi(domanda)
    while true
        s = strtrim(input(domanda, 's'));
        if isempty(s), s = '1:30'; end
        try, semi = eval(s); catch, semi = []; end
        if isnumeric(semi) && ~isempty(semi) && all(semi(:) >= 1) && all(semi(:) == round(semi(:))) ...
                && numel(unique(semi)) == numel(semi)
            semi = sort(semi(:))';  return;
        end
        fprintf('  inserire interi positivi distinti, es. 1:30 oppure [1 2 5].\n');
    end
end

function stampa_matrice(titolo, nomi, M, formato)
% matrice con i nomi su righe e colonne; la diagonale (NaN) resta vuota
    fprintf('\n%s\n%-16s', titolo, '');
    fprintf('%16s', nomi{:});  fprintf('\n');
    for i = 1:numel(nomi)
        fprintf('%-16s', nomi{i});
        for j = 1:numel(nomi)
            if isnan(M(i, j)), fprintf('%16s', '-'); else, fprintf(formato, M(i, j)); end
        end
        fprintf('\n');
    end
end

function riga()
    fprintf('%s\n', repmat('=', 1, 78));
end

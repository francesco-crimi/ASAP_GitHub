%% %% ========================================================================
%  MAIN_INDICATORI_EVOLUTIVI
%  Indicatori di qualita' dei metodi evolutivi (NSGA-II, MOEA/D, SMS-EMOA)
%  sui semi, con confronto appaiato seme per seme. I risultati vengono
%  stampati nella finestra dei comandi e salvati in un file .mat.
%  (Il confronto di tutti i metodi, scalarizzazioni comprese, con un solo
%  seme e' in main_indicatori_tutti.m.)
%
%  INDICATORI (obiettivi normalizzati non costanti, tutti da minimizzare)
%    n      numero di punti dell'insieme
%    ND     punti dell'insieme non dominati dagli altri insiemi confrontati
%    NOS    ND / n: frazione dell'insieme non dominata dagli altri
%    Quota  ND / |R|, con R = punti non dominati dell'unione degli insiemi
%           confrontati: parte del fronte comune dovuta all'insieme
%    SP     spaziatura (spaziatura.m): uniformita' della distribuzione
%    HV     ipervolume rispetto a r (ipervolume.m);  HI_rel = HV / r^k
%    I_eps  indicatore epsilon-binario (indicatore_epsilon.m)
%  ND, NOS, Quota e I_eps dipendono dagli insiemi confrontati; n, SP e HV
%  sono propri di ogni insieme.
%
%  CONFRONTO APPAIATO PER SEME. Per ogni seme s comune ai metodi:
%    - n, SP, HV, HI_rel sull'archivio di ogni metodo con il seme s;
%    - ND, NOS e Quota sull'unione degli archivi dei metodi con il seme s;
%    - I_eps(A_s, B_s) per ogni coppia ordinata di metodi (A, B).
%  In console: media e deviazione standard sui semi; metodo ed errore
%  standard massimo dell'ipervolume Monte Carlo; per ogni coppia (A, B)
%  la mediana di I_eps(A_s, B_s), la frazione di semi in cui
%  I_eps(A_s, B_s) < I_eps(B_s, A_s) (A_s copre B_s meglio di quanto B_s
%  copra A_s) e la frazione in cui I_eps(A_s, B_s) <= 0 (A_s copre
%  interamente B_s). Con stampaSemi = true anche i valori di ogni seme.
%
%  INSIEMI LETTI. Gli archivi esterni sono gia', per costruzione, insiemi di
%  punti distinti e a due a due non dominati (archivio_esterno.m), quindi
%  vengono usati cosi' come sono, senza ripassarli in insieme_non_dominato.
%  leggi_frontiera.m legge il file _soluzioni.mat quando c'e' (molto piu'
%  veloce dell'Excel).
%
%  IPERVOLUME. Calcolo esatto (algoritmo WFG) per gli insiemi con al piu'
%  maxEsatto punti, stima Monte Carlo con nCampioni campioni per quelli piu'
%  grandi (con maxEsatto = Inf sempre esatto). Per ogni metodo e seme sono
%  salvati anche errore standard della stima (HVerr, HIrelErr) e metodo usato.
%
%  RISULTATI SALVATI. Con salva = true, nella cartella dei risultati:
%      Indicatori_evolutivi_<data_ora>.mat
%  con la struct "ind" (un elemento per scalo, campi descritti in fondo
%  allo script) e la struct "impostazioni" con le scelte usate.
%
%  COME SI USA
%    1) i file Risultati_<Metodo>_<Scalo>_seme<k>.xlsx (e _soluzioni.mat)
%       devono stare nella cartella "cartella" (predefinita: risultati);
%    2) scegliere gli scali e i metodi qui sotto (scali e metodi senza file
%       vengono saltati);
%    3) eseguire lo script.
%  Servono le funzioni della cartella comune: file_risultati,
%  leggi_frontiera, rapporto_non_dominati, spaziatura, ipervolume,
%  indicatore_epsilon.
% =========================================================================
clear; clc;
radice = fileparts(fileparts(mfilename('fullpath')));       % cartella principale
addpath(fullfile(radice, 'comune'));
tInizio = tic;

%% 1) Scelte -------------------------------------------------------------------
% aeroporti = {'Trapani', 'Catania', 'Roma'};                 % scali da confrontare
aeroporti = {'Roma'};
evolutivi = {'NSGA2', 'MOEAD', 'SMSEMOA'};                  % metodi da confrontare
cartella  = fullfile(radice, 'risultati');                  % file dei risultati
r         = 1.1;            % punto di riferimento dell'ipervolume (obiettivi normalizzati)
% maxEsatto = Inf;          % ipervolume sempre esatto
maxEsatto = 3000;           % esatto fino a questo numero di punti, Monte Carlo oltre
nCampioni = 700000;         % campioni della stima Monte Carlo
semeMC    = 1;              % seme del generatore casuale (stima Monte Carlo)
tolEps    = 1e-9;           % I_eps <= tolEps conta come copertura completa
stampaSemi = false;         % true = stampa anche i valori di ogni seme
salva     = true;           % true = salva i risultati in un file .mat

% nomi da stampare (un metodo non elencato viene stampato con il suo nome)
nomi = struct('NSGA2', 'NSGA-II', 'MOEAD', 'MOEA/D', 'SMSEMOA', 'SMS-EMOA');
pm = char(177);             % simbolo +-

%% 2) Lettura degli insiemi ---------------------------------------------------------
nE = numel(evolutivi);
nomeM = cell(1, nE);
for j = 1:nE
    if isfield(nomi, evolutivi{j}), nomeM{j} = nomi.(evolutivi{j}); else, nomeM{j} = evolutivi{j}; end
end
scali = {};  fronti = {};  fileRis = {};  semiFile = {};  kScalo = [];  ncScalo = {};
fprintf('LETTURA DEI RISULTATI (cartella %s)\n', cartella);
for a = 1:numel(aeroporti)
    nome = [upper(aeroporti{a}(1)) lower(aeroporti{a}(2:end))];
    Fs = cell(1, nE);  Ff = cell(1, nE);  Sm = cell(1, nE);
    for j = 1:nE
        [Ff{j}, Sm{j}] = file_risultati(cartella, evolutivi{j}, nome);
        Fs{j} = cellfun(@(f) leggi_frontiera(f), Ff{j}, 'UniformOutput', false);
    end
    nFile = cellfun(@numel, Ff);
    if all(nFile == 0)
        fprintf('  %-8s nessun file dei risultati: scalo saltato\n', nome);
        continue;
    end
    % obiettivi non costanti: quelli che variano in almeno un insieme dello scalo
    tutti = [Fs{:}];  U = vertcat(tutti{:});
    nc = max(U, [], 1) > min(U, [], 1);
    for j = 1:nE, Fs{j} = cellfun(@(A) A(:, nc), Fs{j}, 'UniformOutput', false); end
    scali{end+1} = nome;  fronti{end+1} = Fs;  fileRis{end+1} = Ff;       %#ok<SAGROW>
    semiFile{end+1} = Sm;  kScalo(end+1) = nnz(nc);  ncScalo{end+1} = nc; %#ok<SAGROW>
    fprintf('  %-8s obiettivi non costanti: %d | file letti: %s\n', nome, nnz(nc), ...
            strjoin(arrayfun(@(j) sprintf('%s %d', evolutivi{j}, nFile(j)), 1:nE, ...
            'UniformOutput', false), ', '));
end
nS = numel(scali);
if nS == 0, error('Nessun file dei risultati trovato in %s.', cartella); end

%% 3) Indicatori, confronto appaiato per seme --------------------------------------
riga(); fprintf('METODI EVOLUTIVI, CONFRONTO SEME PER SEME\n'); riga();
col = {'n', 'ND', 'NOS', 'Quota', 'SP', 'HV', 'HI_rel'};
ind = struct('scalo', {}, 'metodi', {}, 'nomiMetodi', {}, 'semi', {}, 'obiettiviUsati', {}, ...
             'colonne', {}, 'V', {}, 'E', {}, 'media', {}, 'ds', {}, 'medianaEps', {}, ...
             'frazioneMeglio', {}, 'frazioneCopre', {}, ...
             'HVerr', {}, 'HIrelErr', {}, 'metodoHV', {}, 'file', {});
for g = 1:nS
    disp1 = find(cellfun(@numel, fileRis{g}) > 0);
    sc = [];
    if numel(disp1) >= 2
        sc = semiFile{g}{disp1(1)};
        for j = disp1(2:end), sc = intersect(sc, semiFile{g}{j}); end
        sc = sc(~isnan(sc));
    end
    if isempty(sc)
        fprintf('\n%s: servono i file _seme<k> di almeno due metodi con semi comuni.\n', scali{g});
        continue;
    end
    for j = disp1
        esclusi = setdiff(semiFile{g}{j}, sc);
        if ~isempty(esclusi)
            fprintf('%s, %s: semi senza corrispondenza negli altri metodi, esclusi: %s\n', ...
                    scali{g}, evolutivi{j}, mat2str(esclusi));
        end
    end
    k = kScalo(g);  nSemi = numel(sc);
    % V(j, :, h) = [n, ND, NOS, Quota, SP, HV, HI_rel] del metodo j con il seme sc(h)
    V = nan(nE, 7, nSemi);  E = nan(nE, nE, nSemi);  fileUsati = cell(nE, nSemi);
    HVerr = nan(nE, nSemi);  HIrelErr = nan(nE, nSemi);  HVmet = cell(nE, nSemi);
    for h = 1:nSemi
        A = cell(1, nE);
        for j = disp1
            pos = find(semiFile{g}{j} == sc(h), 1);
            A{j} = fronti{g}{j}{pos};  fileUsati{j, h} = fileRis{g}{j}{pos};
        end
        tStep = tic;
        fprintf('Inizio calcolo di NOS, Quota e ND relativi al seme %d...\n', sc(h));
        [nos, quota, nND] = rapporto_non_dominati(A(disp1));
        toc(tStep);

        for t = 1:numel(disp1)
            j = disp1(t);
            tStep = tic;
            fprintf('Inizio calcolo dell''ipervolume relativo a %s (seme %d)...\n', nomeM{j}, sc(h));
            [hv, err, met] = ipervolume_insieme(A{j}, r, maxEsatto, nCampioni, semeMC);
            V(j, :, h)     = [size(A{j}, 1), nND(t), nos(t), quota(t), spaziatura(A{j}), hv, hv / r ^ k];
            HVerr(j, h)    = err;
            HIrelErr(j, h) = err / r ^ k;
            HVmet{j, h}    = met;
            toc(tStep);
        end
        for i = disp1
            for j = disp1
                if i ~= j, E(i, j, h) = indicatore_epsilon(A{i}, A{j}); end
            end
        end
    end

    % --- stampa: media e deviazione standard sui semi --------------------------------
    media = mean(V, 3);
    if nSemi > 1, ds = std(V, 0, 3); else, ds = zeros(size(media)); end
    fprintf('\n%s, %d semi comuni (%s): media %s deviazione standard\n', ...
            upper(scali{g}), nSemi, mat2str(sc), pm);
    cifre = [1 1 3 3 4 4 4];
    fprintf('%-10s', 'Metodo');  fprintf('%20s', col{:});  fprintf('\n');
    for j = disp1
        fprintf('%-10s', nomeM{j});
        for c = 1:7
            fprintf('%20s', sprintf('%.*f %s %.*f', cifre(c), media(j, c), pm, cifre(c), ds(j, c)));
        end
        fprintf('\n');
    end

    % --- stampa: errore standard Monte Carlo dell'ipervolume -------------------------
    fprintf('\nIpervolume: metodo ed errore standard massimo sui %d semi\n', nSemi);
    for j = disp1
        nMC = nnz(strcmp(HVmet(j, :), 'montecarlo'));
        if nMC == 0
            fprintf('  %-10s esatto su tutti i semi\n', nomeM{j});
        else
            fprintf('  %-10s Monte Carlo su %d/%d semi (%d campioni) | max err(HV) = %.6f | max err(HI_rel) = %.6f\n', ...
                    nomeM{j}, nMC, nSemi, nCampioni, max(HVerr(j, :)), max(HIrelErr(j, :)));
        end
    end

    % --- stampa: indicatore epsilon ---------------------------------------------------
    fprintf('\nIndicatore epsilon-binario, A = riga, B = colonna (%d semi)\n', nSemi);
    Med = nan(nE);  Meglio = nan(nE);  Copre = nan(nE);
    for i = disp1
        for j = disp1
            if i == j, continue; end
            eij = squeeze(E(i, j, :));  eji = squeeze(E(j, i, :));
            Med(i, j) = median(eij);
            Meglio(i, j) = mean(eij < eji);
            Copre(i, j) = mean(eij <= tolEps);
        end
    end
    stampa_matrice('mediana di I_eps(A_s, B_s)', nomeM(disp1), Med(disp1, disp1), '%16.4f');
    stampa_matrice('frazione di semi con I_eps(A_s, B_s) < I_eps(B_s, A_s)', nomeM(disp1), ...
                   Meglio(disp1, disp1), '%16.2f');
    stampa_matrice('frazione di semi con I_eps(A_s, B_s) <= 0 (A_s copre B_s)', nomeM(disp1), ...
                   Copre(disp1, disp1), '%16.2f');

    % --- (facoltativo) valori di ogni seme ---------------------------------------------
    if stampaSemi
        fprintf('\nValori di ogni seme\n%-10s %5s', 'Metodo', 'seme');
        fprintf('%10s', col{:});  fprintf('%10s\n', 'err_HV');
        for h = 1:nSemi
            for j = disp1
                fprintf('%-10s %5d', nomeM{j}, sc(h));
                fprintf('%10.4f', V(j, :, h));
                fprintf('%10.6f\n', HVerr(j, h));
            end
        end
        fprintf('\nI_eps(A_s, B_s) di ogni seme\n%-22s', 'A -> B');
        fprintf('%9d', sc);  fprintf('\n');
        for i = disp1
            for j = disp1
                if i == j, continue; end
                fprintf('%-22s', [nomeM{i} ' -> ' nomeM{j}]);
                fprintf('%9.4f', squeeze(E(i, j, :)));  fprintf('\n');
            end
        end
    end

    % --- risultati dello scalo per il file .mat -----------------------------------------
    ind(end+1) = struct('scalo', scali{g}, 'metodi', {evolutivi(disp1)}, ...
                        'nomiMetodi', {nomeM(disp1)}, 'semi', sc(:)', ...
                        'obiettiviUsati', find(ncScalo{g}), 'colonne', {col}, ...
                        'V', V(disp1, :, :), 'E', E(disp1, disp1, :), ...
                        'media', media(disp1, :), 'ds', ds(disp1, :), ...
                        'medianaEps', Med(disp1, disp1), 'frazioneMeglio', Meglio(disp1, disp1), ...
                        'frazioneCopre', Copre(disp1, disp1), ...
                        'HVerr', HVerr(disp1, :), 'HIrelErr', HIrelErr(disp1, :), ...
                        'metodoHV', {HVmet(disp1, :)}, 'file', {fileUsati(disp1, :)}); %#ok<SAGROW>
end

%% 4) Salvataggio dei risultati ---------------------------------------------------------
tempoTotale = toc(tInizio);
fprintf('\nTempo totale: %.1f s\n', tempoTotale);
if salva && ~isempty(ind)
    impostazioni = struct('aeroporti', {aeroporti}, 'evolutivi', {evolutivi}, 'cartella', cartella, ...
                          'r', r, 'maxEsatto', maxEsatto, 'nCampioni', nCampioni, 'semeMC', semeMC, ...
                          'tolEps', tolEps, 'data', datestr(now, 'yyyy-mm-dd HH:MM:SS'), ...
                          'versioneMatlab', version, 'tempoTotale', tempoTotale); %#ok<TNOW1,DATST>
    fileMat = fullfile(cartella, sprintf('Indicatori_evolutivi_%s.mat', datestr(now, 'yyyymmdd_HHMMSS'))); %#ok<TNOW1,DATST>
    save(fileMat, 'ind', 'impostazioni');
    fprintf('Risultati salvati in %s\n', fileMat);
end
%  CONTENUTO DI ind(g) (uno per scalo)
%    scalo, metodi, nomiMetodi   scalo e metodi confrontati (nell'ordine delle righe)
%    semi                        semi comuni usati (1 x S)
%    obiettiviUsati              indici degli obiettivi non costanti (k = numero)
%    colonne                     {'n','ND','NOS','Quota','SP','HV','HI_rel'}
%    V        (J x 7 x S)        V(j, c, h) = indicatore c del metodo j con il seme semi(h)
%    E        (J x J x S)        E(i, j, h) = I_eps(A_h, B_h), A = metodo i, B = metodo j
%    media, ds (J x 7)           media e deviazione standard di V sui semi
%    medianaEps, frazioneMeglio, frazioneCopre (J x J)   le tre matrici stampate
%    HVerr    (J x S)            errore standard Monte Carlo di HV (0 se esatto)
%    HIrelErr (J x S)            errore standard Monte Carlo di HI_rel = HVerr / r^k
%    metodoHV (J x S)            'esatto' oppure 'montecarlo' per ogni metodo e seme
%    file     (J x S)            file dei risultati usati

%% ==================================================================================
%  Funzioni locali
% ==================================================================================
function [hv, err, met] = ipervolume_insieme(A, r, maxEsatto, nCampioni, semeMC)
% ipervolume di un insieme gia' non dominato: esatto fino a maxEsatto punti, altrimenti Monte Carlo
    if size(A, 1) <= maxEsatto, met = 'esatto'; else, met = 'montecarlo'; end
    rng(semeMC);
    [hv, err, met] = ipervolume(A, r, met, nCampioni, true);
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
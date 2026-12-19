function esegui_semi_parallelo(aeroporto, semi, nWorker, algoritmi)
% ESEGUI_SEMI_PARALLELO  Come esegui_semi, ma con piu' semi insieme sui core della CPU.
%
%   esegui_semi_parallelo(aeroporto)
%   esegui_semi_parallelo(aeroporto, semi)
%   esegui_semi_parallelo(aeroporto, semi, nWorker)
%   esegui_semi_parallelo(aeroporto, semi, nWorker, algoritmi)
%
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   semi       vettore dei semi (predefinito 1:10)
%   nWorker    numero di esecuzioni contemporanee ([] = scelta automatica)
%   algoritmi  'SMSEMOA' (predefinito) | 'NSGA2' | 'MOEAD', oppure un elenco
%              da eseguire uno dopo l'altro, es. {'SMSEMOA', 'NSGA2'}
%
%   Ogni seme gira su un "worker" (una copia di MATLAB in background) e
%   produce, come con esegui_semi, i file
%       risultati/Risultati_<Alg>_<Scalo>_seme<k>.xlsx  e  ..._soluzioni.mat
%   I risultati sono identici a quelli di esegui_semi con gli stessi semi.
%   Con piu' algoritmi, il secondo parte quando sono finiti tutti i semi
%   del primo. Per ogni algoritmo si scrive in risultati/ un registro .txt
%   con tempi ed errori.
%
%   RIPRESA DOPO UN'INTERRUZIONE. Un seme il cui file .xlsx e il file
%   _soluzioni.mat sono gia' presenti in risultati/ viene saltato: se il PC
%   si spegne a meta' lavoro, basta rilanciare lo stesso comando e si
%   ripartira' dai semi mancanti. Per rieseguire un seme gia' fatto bisogna
%   prima spostare o cancellare i suoi due file.
%
%   Serve il Parallel Computing Toolbox; senza, i semi girano uno alla
%   volta come in esegui_semi.
%
%   SCELTA AUTOMATICA DEI WORKER (pensata per MSI Cyborg 15 A13VF,
%   Intel i7-13620H: 6 core veloci P + 4 core efficienti E):
%     1) al piu' nCoreVeloci worker (sotto, sezione "Hardware");
%     2) non piu' di quanti ne permette la RAM libera;
%     3) a parita' di "giri", il numero minimo di worker
%        (30 semi: 6 worker = 5 giri; 10 semi: 5 worker = 2 giri).
%
%   ATTENZIONE AI TEMPI: in parallelo ogni seme e' un po' piu' lento che da
%   solo (i core condividono frequenza e cache). Il tempo nel foglio Info
%   dei file prodotti va quindi letto come tempo "in parallelo". Per
%   confrontare i tempi fra metodi nella tesi usare esecuzioni sequenziali
%   (esegui_semi) oppure dichiarare la modalita'.
%
%   Esempi:
%     esegui_semi_parallelo('Trapani')                          % SMS-EMOA, semi 1:10
%     esegui_semi_parallelo('Roma', 1:30, [], {'SMSEMOA', 'NSGA2'})
%     delete(gcp('nocreate'))                                   % chiude i worker a fine lavoro

    %% Argomenti -----------------------------------------------------------
    if nargin < 2 || isempty(semi),      semi = 1:30; end
    if nargin < 3,                       nWorker = []; end
    if nargin < 4 || isempty(algoritmi), algoritmi = 'SMSEMOA'; end
    semi = semi(:)';
    if numel(unique(semi)) < numel(semi)
        error('Il vettore dei semi contiene ripetizioni: due worker scriverebbero lo stesso file.');
    end
    algoritmi = upper(cellstr(algoritmi));
    for a = 1:numel(algoritmi)
        if ~any(strcmp(algoritmi{a}, {'NSGA2', 'MOEAD', 'SMSEMOA'}))
            error('Algoritmo non riconosciuto: %s', algoritmi{a});
        end
    end
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];

    radice = fileparts(mfilename('fullpath'));
    addpath(fullfile(radice, 'comune'), fullfile(radice, 'nsga2'), ...
        fullfile(radice, 'moead'), fullfile(radice, 'smsemoa'));
    cartRis = fullfile(radice, 'risultati');
    if ~exist(cartRis, 'dir'), mkdir(cartRis); end

    %% Hardware ------------------------------------------------------------
    nCoreVeloci = 6;     % i7-13620H: 6 core P. Su un altro PC: numero di core "veri"
    riservaGB   = 3;     % RAM lasciata a Windows e alla sessione principale
    switch lower(aeroporto)          % RAM stimata per worker (stima prudente)
        case 'roma',    gbPerWorker = 1.5;
        otherwise,      gbPerWorker = 1.0;
    end

    nFisici = numero_core();
    ramLibera = ram_libera_gb();
    parallelo = esiste_parallel_toolbox();
    if ~parallelo
        fprintf(['Parallel Computing Toolbox non disponibile: i semi girano uno alla volta ' ...
                 '(come in esegui_semi).\n']);
        nWorker = 1;
    elseif isempty(nWorker)
        nWorker = min([numel(semi), nCoreVeloci, nFisici]);
        if ~isnan(ramLibera)
            nWorker = min(nWorker, max(1, floor((ramLibera - riservaGB) / gbPerWorker)));
        end
        giri = ceil(numel(semi) / nWorker);
        nWorker = ceil(numel(semi) / giri);      % meno worker, stessi giri
    else
        nWorker = max(1, min(round(nWorker), numel(semi)));
    end
    fprintf('Core fisici: %d | RAM libera: %s | worker: %d\n', nFisici, testo_gb(ramLibera), nWorker);

    %% Apertura dei worker (una volta sola per tutti gli algoritmi) ---------
    if parallelo && nWorker > 1
        pool = gcp('nocreate');
        if isempty(pool)
            fprintf('Avvio di %d worker (la prima volta richiede 30-60 secondi)...\n', nWorker);
            pool = parpool(nWorker);
        elseif pool.NumWorkers < nWorker
            fprintf('Uso il pool gia'' aperto con %d worker.\n', pool.NumWorkers);
            nWorker = pool.NumWorkers;
        end
    end

    %% Un algoritmo dopo l'altro ---------------------------------------------
    for a = 1:numel(algoritmi)
        esegui_algoritmo(algoritmi{a}, nomeScalo, semi, nWorker, cartRis);
    end
end

%% ========================================================================
function esegui_algoritmo(nomeAlg, nomeScalo, semi, nWorker, cartRis)
% Tutti i semi di un algoritmo, in parallelo, con riepilogo e registro.

    % semi gia' completati (Excel e .mat presenti): vengono saltati
    fatto = false(size(semi));
    for j = 1:numel(semi)
        base = fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d', nomeAlg, nomeScalo, semi(j)));
        fatto(j) = exist([base '.xlsx'], 'file') == 2 && exist([base '_soluzioni.mat'], 'file') == 2;
    end
    daFare = semi(~fatto);
    nSemi = numel(daFare);

    fprintf('\n===== %s, %s: %d semi da eseguire', nomeAlg, nomeScalo, nSemi);
    if any(fatto), fprintf(' (gia'' presenti e saltati: %s)', mat2str(semi(fatto))); end
    fprintf(' | worker: %d | giri: %d =====\n', nWorker, ceil(nSemi / nWorker));
    if nSemi == 0, return; end

    tempi  = nan(nSemi, 1);
    nSol   = nan(nSemi, 1);
    errori = cell(nSemi, 1);
    inizio = datestr(now, 'yyyy-mm-dd HH:MM:SS'); %#ok<TNOW1,DATST>
    tTot = tic;
    parfor (j = 1:nSemi, nWorker)
        [tempi(j), nSol(j), errori{j}] = esegui_un_seme(nomeAlg, nomeScalo, daFare(j), cartRis);
    end
    tempoTotale = toc(tTot);

    % riepilogo a video e nel registro
    righe = cell(nSemi + 5, 1);
    righe{1} = sprintf('Riepilogo %s, %s (inizio %s, %d worker)', nomeAlg, nomeScalo, inizio, nWorker);
    righe{2} = sprintf('%6s %12s %12s  %s', 'seme', 'soluzioni', 'tempo (s)', 'esito');
    for j = 1:nSemi
        if isempty(errori{j}), esito = 'ok'; else, esito = ['ERRORE: ' errori{j}]; end
        righe{j + 2} = sprintf('%6d %12s %12s  %s', daFare(j), testo_num(nSol(j), '%d'), ...
                               testo_num(tempi(j), '%.1f'), esito);
    end
    ok = cellfun(@isempty, errori);
    righe{nSemi + 3} = sprintf('Semi completati: %d di %d', nnz(ok), nSemi);
    righe{nSemi + 4} = sprintf('Tempo totale: %.1f s (%.2f ore)', tempoTotale, tempoTotale / 3600);
    righe{nSemi + 5} = sprintf('Somma dei tempi dei semi: %.1f s', sum(tempi(ok)));
    if nWorker > 1 && any(ok)
        % ris.tempo esclude lettura dei dati e scrittura dell'Excel: la stima
        % del guadagno e' quindi leggermente per difetto.
        righe{end + 1} = sprintf('Guadagno rispetto a un seme alla volta: circa %.1f volte', ...
                                 sum(tempi(ok)) / tempoTotale);
    end
    if any(fatto)
        righe{end + 1} = sprintf('Semi saltati perche'' gia'' presenti: %s', mat2str(semi(fatto)));
    end
    fprintf('\n%s\n', strjoin(righe, newline));

    fileReg = fullfile(cartRis, sprintf('Registro_%s_%s_parallelo_%s.txt', nomeAlg, nomeScalo, ...
                       datestr(now, 'yyyymmdd_HHMMSS'))); %#ok<TNOW1,DATST>
    fid = fopen(fileReg, 'w');
    if fid > 0
        fprintf(fid, '%s\n', righe{:});
        if nWorker > 1
            fprintf(fid, ['Nota: i tempi sono misurati con piu'' semi in esecuzione contemporanea ' ...
                          'e sono maggiori di quelli di un seme da solo.\n']);
        end
        fclose(fid);
        fprintf('Registro salvato in %s\n', fileReg);
    end
end

function [tempo, nSol, err] = esegui_un_seme(nomeAlg, nomeScalo, k, cartRis)
% Un seme su un worker. Un errore viene registrato e non ferma gli altri semi.
    tempo = NaN;  nSol = NaN;  err = '';
    switch nomeAlg
        case 'NSGA2',   esegui = @esegui_NSGA2;
        case 'MOEAD',   esegui = @esegui_MOEAD;
        case 'SMSEMOA', esegui = @esegui_SMSEMOA;
    end
    try
        % Stesso tipo di generatore della sessione normale (Mersenne Twister):
        % la rng(par.seme) interna all'algoritmo da' cosi' gli stessi numeri
        % casuali, e gli stessi risultati, di esegui_semi.
        rng(0, 'twister');
        fprintf('Inizio %s, %s, seme %d\n', nomeAlg, nomeScalo, k);
        opz = struct('fileUscita', fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d.xlsx', ...
                     nomeAlg, nomeScalo, k)), 'grafici', false);
        ris = esegui(nomeScalo, k, opz);
        tempo = ris.tempo;  nSol = size(ris.F, 1);
        fprintf('Fine %s, %s, seme %d: %d soluzioni in %.1f s\n', nomeAlg, nomeScalo, k, nSol, tempo);
    catch e
        err = e.message;
        fprintf('ERRORE %s, %s, seme %d: %s\n', nomeAlg, nomeScalo, k, err);
    end
end

function s = esiste_parallel_toolbox()
    s = exist('gcp', 'file') == 2 && license('test', 'Distrib_Computing_Toolbox') ...
        && ~isempty(ver('parallel'));
end

function n = numero_core()
    try
        n = feature('numcores');
    catch
        n = 1;
    end
end

function g = ram_libera_gb()
% RAM fisica disponibile in GB (solo Windows; altrove NaN = nessun limite).
    g = NaN;
    if ispc && exist('memory', 'file')
        try
            [~, sis] = memory;
            g = sis.PhysicalMemory.Available / 2^30;
        catch
        end
    end
end

function t = testo_gb(g)
    if isnan(g), t = 'non rilevata'; else, t = sprintf('%.1f GB', g); end
end

function t = testo_num(x, formato)
    if isnan(x), t = '-'; else, t = sprintf(formato, x); end
end

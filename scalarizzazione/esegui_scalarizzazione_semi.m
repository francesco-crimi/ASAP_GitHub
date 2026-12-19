%% ========================================================================
%  ESEGUI_SCALARIZZAZIONE_SEMI
%  Lancia i 30 semi in parallelo (parfor) dividendo i core tra piu' worker.
%  Funziona sia nella cartella principale sia nella sottocartella
%  scalarizzazione: i percorsi sono calcolati qui sotto.
%
%  FUNZIONALITA':
%    - 3 worker in parallelo x 2 thread CPLEX ciascuno (totale 6 thread,
%      ottimo equilibrio tra velocita', RAM e temperature su MSI Cyborg 15).
%    - Pre-carica dati, MILP e blocco LP base UNA sola volta per scalo.
%    - Per Chebyshev con par.pesi = 'griglia' esegue 1 solo seme (i pesi
%      sono fissi: ripetere 30 volte sarebbe ridondante). Con 'casuali'
%      esegue tutti i semi.
%    - Ripresa automatica (checkpoint): salta i semi il cui file .mat
%      finale esiste gia' su disco.
%    - VETTORI IDEALE E ANTI-IDEALE (come in esegui_riferimenti_e_semi.m):
%      all'avvio chiede, per ogni scalo scelto, se ricalcolare il foglio
%      dello scalo in dati/Vettori_ideale_antiideale_ASAP.xlsx con
%      calcola_riferimenti.m (CPLEX + ricerca a grande vicinato, circa 2 ore
%      con i tempi predefiniti). Se si ricalcola, i risultati gia' presenti
%      per lo scalo e i metodi scelti sono normalizzati con i riferimenti
%      vecchi (e i loro semi verrebbero saltati): il programma propone di
%      spostarli (non cancellarli) in risultati/precedenti/<data e ora>/.
%      Tutte le domande vengono fatte all'inizio; poi il programma lavora
%      da solo. Uno scalo con il foglio dei riferimenti incompleto o non
%      valido viene saltato.
% =========================================================================
clear; clc;

cartScript = fileparts(mfilename('fullpath'));
if exist(fullfile(cartScript, 'comune'), 'dir')
    radice = cartScript;
else
    radice = fileparts(cartScript);
end
addpath(radice, fullfile(radice, 'comune'));     % radice: calcola_riferimenti.m
if exist(fullfile(radice, 'scalarizzazione'), 'dir')
    addpath(fullfile(radice, 'scalarizzazione'));
end
cartDati = fullfile(radice, 'dati');
cartRis  = fullfile(radice, 'risultati');
if ~exist(cartRis, 'dir'), mkdir(cartRis); end

%% 1) Configurazione esecuzione e parallelismo (MSI Cyborg 15) -------------
% scali  = {'Trapani', 'Catania', 'Roma'};    % scali da eseguire
scali  = {'Catania'};
% metodi = {'chebyshev', 'epsvincoli'};       % metodi da eseguire
metodi = {'epsvincoli'};
semi   = 1:30;                              % semi da eseguire

% Impostazione scelta: 3 worker x 2 thread CPLEX = 6 thread totali
% (ottima efficienza sui P-core, RAM sotto controllo e temperature piu' basse).
nWorker         = 3;
threadPerWorker = 2;
conGrafici      = false;

%% 2) Parametri comuni dei metodi ------------------------------------------
par = struct();
par.tempoBB  = 90;         % secondi totali di CPLEX per problema (es. 90 o 120)
par.tempoLNS = 0;          % 0 = LNS esterna disattivata
par.partenza = 'nessuna';  % 'nessuna' | 'archivio' (warm start accelera ancora)

% Opzioni CPLEX:
%   - polishAfter = 70 (ultimi 20 s di Polishing se non chiude; 0 = spento)
%   - workmem 1024 + mip strategy file 3: evita di saturare i 16 GB di RAM
%     con piu' worker attivi contemporaneamente su Roma
par.cplex = opzioni_cplex('thread', threadPerWorker, ...
                          'polishAfter', 0, ...
                          'extra', {'set workmem 1024', 'set mip strategy file 3'});

% --- Chebyshev aumentato ---
par.pesi  = 'griglia';     % 'griglia' -> 1 solo run | 'casuali' -> tutti i 30 semi
par.nPesi = 84;
par.rho   = 0.01;
par.tau   = 0.01;

% --- epsilon-vincoli ---
par.hPrincipale = 1 ;
par.livelli     = [0.20 0.40 0.60 0.80 1]; % livelli delle soglie (obiettivi normalizzati)
% nSoglie (numero massimo di vettori di soglie per ogni h) dipende dallo scalo: vedi il punto 4
% par.rhoEps      = 1e-4;                 % versione aumentata (ottimi forti + chiusura piu' rapida)
par.rhoEps      = 0;                    % 0 = metodo classico della tesi

%% 2b) Vettori ideale e anti-ideale: domande --------------------------------
% Come in esegui_riferimenti_e_semi.m. Tutte le scelte qui, prima di partire.
fileRif    = fullfile(cartDati, 'Vettori_ideale_antiideale_ASAP.xlsx');
calcolaRif = false(1, numel(scali));     % ricalcolare il foglio dello scalo?
opzRif     = cell(1, numel(scali));      % tempi per calcola_riferimenti.m
vecchi     = cell(1, numel(scali));      % file vecchi da spostare
fprintf('=== Vettori ideale e anti-ideale ===\n');
for is = 1:numel(scali)
    nomeScalo = [upper(scali{is}(1)) lower(scali{is}(2:end))];
    r = lower(strtrim(input(sprintf('Ricalcolare ideale e anti-ideale di %s con CPLEX? (s/n) [n]: ', ...
                                    nomeScalo), 's')));
    calcolaRif(is) = ~isempty(r) && r(1) == 's';
    if ~calcolaRif(is), continue; end
    o = struct('tempoBB', 200, 'tempoLNS', 300);          % secondi per ciascuno dei 12 problemi f1..f6
    s = strtrim(input('  Secondi di B&B e di ricerca locale per f1..f6 [200 300]: ', 's'));
    if ~isempty(s)
        v = str2num(s); %#ok<ST2NM>
        if numel(v) == 2 && all(v >= 0), o.tempoBB = v(1);  o.tempoLNS = v(2);
        else, fprintf('  valori non validi: si usano 200 e 300.\n'); end
    end
    o.tempoBBf7  = o.tempoBB  + 100;                      % +100 s di B&B per min e max di f7
    o.tempoLNSf7 = o.tempoLNS + 300;                      % +300 s di ricerca locale per min e max di f7
    opzRif{is} = o;
    % risultati gia' presenti per lo scalo e i metodi scelti
    el = [];
    for im = 1:numel(metodi)
        switch lower(metodi{im})
            case 'chebyshev',  nm = 'Chebyshev';
            case 'epsvincoli', nm = 'EpsVincoli';
            otherwise, error('Metodo non riconosciuto: %s', metodi{im});
        end
        el = [el; dir(fullfile(cartRis, sprintf('Risultati_%s_%s_seme*', nm, nomeScalo)))]; %#ok<AGROW>
    end
    if ~isempty(el)
        fprintf(['  In risultati/ ci sono gia'' %d file di %s per questi metodi: sono normalizzati\n' ...
                 '  con i riferimenti vecchi, e i semi gia'' completati verrebbero SALTATI.\n'], numel(el), nomeScalo);
        r = lower(strtrim(input('  Spostarli in risultati/precedenti/ per rifarli da capo? (s/n) [s]: ', 's')));
        if isempty(r) || r(1) == 's'
            vecchi{is} = cellfun(@(c, n) fullfile(c, n), {el.folder}, {el.name}, 'UniformOutput', false);
        end
    end
end
if any(calcolaRif)
    fprintf('\n--- Riepilogo riferimenti ---\n');
    for is = find(calcolaRif)
        o = opzRif{is};
        ore = (12 * (o.tempoBB + o.tempoLNS) + 2 * (o.tempoBBf7 + o.tempoLNSf7)) / 3600;
        if isempty(vecchi{is}), txt = 'nessuno spostato'; else, txt = sprintf('%d da spostare', numel(vecchi{is})); end
        fprintf('%s: ricalcolati (B&B %g s + LNS %g s per f1..f6; %g s + %g s per f7, circa %.1f ore) | file vecchi: %s\n', ...
                scali{is}, o.tempoBB, o.tempoLNS, o.tempoBBf7, o.tempoLNSf7, ore, txt);
    end
    r = lower(strtrim(input('Avviare? (s/n) [s]: ', 's')));
    if ~(isempty(r) || r(1) == 's'), fprintf('Annullato.\n'); return; end
end

%% 2c) Vettori ideale e anti-ideale: calcolo e controllo ---------------------
scaloOk = true(1, numel(scali));
for is = 1:numel(scali)
    nomeScalo = [upper(scali{is}(1)) lower(scali{is}(2:end))];
    if calcolaRif(is)
        if ~isempty(vecchi{is})
            cartPrec = fullfile(cartRis, 'precedenti', datestr(now, 'yyyymmdd_HHMMSS')); %#ok<TNOW1,DATST>
            if ~exist(cartPrec, 'dir'), mkdir(cartPrec); end
            for i = 1:numel(vecchi{is}), movefile(vecchi{is}{i}, cartPrec); end
            fprintf('%d file di %s spostati in %s\n', numel(vecchi{is}), nomeScalo, cartPrec);
        end
        fprintf('\n--- Riferimenti di %s con CPLEX (inizio %s) ---\n', nomeScalo, datestr(now)); %#ok<TNOW1,DATST>
        try
            calcola_riferimenti(nomeScalo, opzRif{is});
        catch e
            fprintf('ERRORE nel calcolo dei riferimenti di %s: %s\n', nomeScalo, e.message);
            scaloOk(is) = false;
            continue;
        end
    end
    % il foglio dello scalo deve essere completo prima dei semi
    try
        rif = carica_riferimenti(fileRif, nomeScalo);
    catch e
        rif = [];  fprintf('%s\n', e.message);
    end
    if isempty(rif) || any(rif.antiId < rif.zid)
        fprintf('Foglio %s del file dei riferimenti INCOMPLETO o non valido: scalo saltato.\n', nomeScalo);
        scaloOk(is) = false;
    else
        fprintf('Riferimenti di %s (forma da minimizzare, f6 con il segno cambiato):\n', nomeScalo);
        fprintf('  ideale      %s\n  anti-ideale %s\n', mat2str(rif.zid, 6), mat2str(rif.antiId, 6));
    end
end
if ~any(scaloOk), fprintf('Nessuno scalo con riferimenti validi: fine.\n'); return; end
fprintf('\n');

%% 3) Apertura pool parallelo (se disponibile e nWorker > 1) ---------------
usaParallelo = false;
if nWorker > 1 && license('test', 'Distrib_Computing_Toolbox')
    pool = gcp('nocreate');
    if isempty(pool)
        pool = parpool('local', nWorker);
    elseif pool.NumWorkers ~= nWorker
        delete(pool);
        pool = parpool('local', nWorker);
    end
    usaParallelo = true;
    fprintf('Pool parallelo attivo: %d worker x %d thread CPLEX.\n\n', ...
            nWorker, threadPerWorker);
else
    fprintf('Esecuzione sequenziale (nWorker = %d o Parallel Computing Toolbox assente).\n\n', nWorker);
end

%% 4) Ciclo sugli scali e sui metodi ---------------------------------------
tGlobale = tic;
for is = 1:numel(scali)
    if ~scaloOk(is), continue; end                % riferimenti non validi
    aeroporto = scali{is};
    nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];

    parScalo = par;
    switch lower(aeroporto)
        case 'trapani',  parScalo.H = 3;  parScalo.nSoglie = 56;
        case 'catania',  parScalo.H = 3;  parScalo.nSoglie = 84;
        case 'roma',     parScalo.H = 3;  parScalo.nSoglie = 84;
        otherwise, error('Scalo non riconosciuto: %s', aeroporto);
    end

    fprintf('========================================================================\n');
    fprintf('SCALO: %s  (pre-caricamento dati, MILP e blocco LP base...)\n', nomeScalo);
    fprintf('========================================================================\n');
    tPrep = tic;
    ist = carica_istanza(fullfile(cartDati, [nomeScalo '_ASAP.xlsx']));
    mdl = costruisci_modello(ist);
    P   = costruisci_milp(mdl);
    S   = base_scalare(P, mdl.rif);
    precaricato = struct('ist', ist, 'mdl', mdl, 'S', S);
    fprintf('Modello pronto in %.1f s (m = %d voli, n = %d stand, N = %d var).\n\n', ...
            toc(tPrep), mdl.m, mdl.n, P.N);

    for im = 1:numel(metodi)
        metodo = lower(metodi{im});
        switch metodo
            case 'chebyshev',  nomeMetodo = 'Chebyshev';
            case 'epsvincoli', nomeMetodo = 'EpsVincoli';
            otherwise, error('Metodo non riconosciuto: %s', metodo);
        end

        % Con Chebyshev a griglia fissa i pesi non dipendono dal seme: 1 solo run
        if strcmp(metodo, 'chebyshev') && strcmpi(parScalo.pesi, 'griglia')
            semiMetodo = semi(1);
            fprintf('--- %s (%s): pesi a ''griglia'' fissi -> eseguo solo seme %d ---\n', ...
                    nomeMetodo, nomeScalo, semiMetodo);
        else
            semiMetodo = semi;
            fprintf('--- %s (%s): %d semi da eseguire ---\n', ...
                    nomeMetodo, nomeScalo, numel(semiMetodo));
        end

        % Filtra i semi gia' completati (checkpoint: esiste il .mat finale)
        daFare = [];
        for s = semiMetodo(:)'
            baseFile = fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d', nomeMetodo, nomeScalo, s));
            if exist([baseFile '.mat'], 'file') == 2
                fprintf('  [gia'' completato] %s %s seme %d -> saltato\n', nomeMetodo, nomeScalo, s);
            else
                daFare(end+1) = s; %#ok<SAGROW>
            end
        end
        if isempty(daFare), continue; end

        % Se resta 1 solo seme (es. Chebyshev a griglia), diamo tutti i core a CPLEX
        parRun = parScalo;
        if numel(daFare) == 1
            parRun.cplex.thread = 0;
        end

        if usaParallelo && numel(daFare) > 1
            parfor k = 1:numel(daFare)
                s = daFare(k);
                fileOut = fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d.xlsx', nomeMetodo, nomeScalo, s));
                esegui_scalarizzazione(aeroporto, metodo, s, parRun, fileOut, conGrafici, precaricato);
            end
        else
            for k = 1:numel(daFare)
                s = daFare(k);
                fileOut = fullfile(cartRis, sprintf('Risultati_%s_%s_seme%d.xlsx', nomeMetodo, nomeScalo, s));
                esegui_scalarizzazione(aeroporto, metodo, s, parRun, fileOut, conGrafici, precaricato);
            end
        end
    end
end

fprintf('\n=== TUTTE LE ESECUZIONI COMPLETATE IN %.1f ore ===\n', toc(tGlobale) / 3600);


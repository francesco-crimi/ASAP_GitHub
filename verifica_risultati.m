function T = verifica_risultati(aeroporto, metodo, formato, cartella, nWorker)
% VERIFICA_RISULTATI  Controllo indipendente dell'ammissibilita' di TUTTE le
% soluzioni salvate per uno scalo e un metodo (un file per seme), con piu'
% file controllati insieme sui core della CPU.
%
%   T = verifica_risultati(aeroporto, metodo)
%   T = verifica_risultati(aeroporto, metodo, formato)
%   T = verifica_risultati(aeroporto, metodo, formato, cartella)
%   T = verifica_risultati(aeroporto, metodo, formato, cartella, nWorker)
%
%   aeroporto  'Trapani' | 'Catania' | 'Roma'
%   metodo     'NSGA2' | 'SMSEMOA' | 'MOEAD' | 'Chebyshev' | 'EpsVincoli'
%   formato    file da leggere per ogni seme: 'mat' (predefinito) oppure
%              'xlsx'. Se per un seme manca il formato scelto si usa l'altro,
%              cosi' ogni seme viene controllato una sola volta.
%   cartella   cartella dei risultati (predefinita: risultati; la
%              sottocartella "precedenti" non viene letta)
%   nWorker    numero di file controllati contemporaneamente ([] = scelta
%              automatica, con le stesse regole di esegui_semi_parallelo.m;
%              1 = un file alla volta)
%
%   Riunisce controlla_vincoli.m e verifica_ammissibilita.m:
%     - cerca i file Risultati_<Metodo>_<Scalo>_seme<k>_soluzioni.mat
%       oppure Risultati_<Metodo>_<Scalo>_seme<k>.xlsx (foglio 'Tutte le
%       assegnazioni'); per la scalarizzazione il file e' senza "_seme<k>";
%     - controlla ogni soluzione di ogni file, vincolo per vincolo, partendo
%       dai dati grezzi dello scalo (carica_istanza.m) con cicli espliciti,
%       senza le matrici di costruisci_modello.m;
%     - non si ferma alla prima soluzione non ammissibile: le conta tutte e
%       riporta il primo motivo trovato in ogni file;
%     - misura per ogni file il tempo di lettura e il tempo di verifica.
%
%   Vincoli controllati (numerazione della tesi):
%     1)  assegnamento: ogni coppia di voli ha uno stand esistente
%     2a) compatibilita' dimensionale     w_v <= W_s
%     2b) compatibilita' doganale         |sch_v - SCH_s| <= 1
%     3a) non sovrapposizione sullo stesso stand
%     3b) non sovrapposizione su piazzole sovrapposte (insieme P)
%     4)  rullaggio tra stand adiacenti
%
%   Le relazioni tra stand e gli estremi di sosta non dipendono dalla
%   soluzione: vengono calcolati una volta sola per lo scalo e non per ogni
%   soluzione come in verifica_ammissibilita.m.
%
%   PARALLELO. Ogni file (seme) e' controllato da un worker. I worker si
%   scelgono come in esegui_semi_parallelo.m (MSI Cyborg 15 A13VF, i7-13620H):
%     1) al piu' nCoreVeloci worker (sezione "Hardware");
%     2) non piu' di quanti ne permette la RAM libera;
%     3) a parita' di "giri", il numero minimo di worker
%        (30 file: 6 worker = 5 giri).
%   Senza Parallel Computing Toolbox i file sono controllati uno alla volta.
%   Durante il lavoro i file finiscono in ordine sparso; la tabella finale e
%   il registro sono in ordine di seme. I tempi di ogni file sono misurati
%   dal worker che lo ha controllato, quindi sono tempi "in parallelo".
%
%   Uscita: T, vettore di struct (una per file) con i campi seme, file,
%   formato, nSol, nAmmissibili, nNonAmmissibili, tLettura, tVerifica,
%   primoErrore. In MATLAB struct2table(T) la mostra come tabella.
%   Lo stesso riepilogo viene stampato e salvato in
%       <cartella>/Verifica_<Metodo>_<Scalo>_<data e ora>.txt
%
%   Esempi:  verifica_risultati('Roma', 'SMSEMOA')
%            verifica_risultati('Trapani', 'NSGA2', 'xlsx')
%            verifica_risultati('Catania', 'SMSEMOA', 'mat', 'risultati', 1)   % senza parallelo
%            delete(gcp('nocreate'))                    % chiude i worker a fine lavoro

    %% Argomenti -----------------------------------------------------------
    if nargin < 3 || isempty(formato), formato = 'mat'; end
    radice = fileparts(mfilename('fullpath'));
    if nargin < 4 || isempty(cartella), cartella = fullfile(radice, 'risultati'); end
    if nargin < 5, nWorker = []; end
    addpath(fullfile(radice, 'comune'));
    cartella = percorso_assoluto(cartella);    % i worker potrebbero avere un'altra cartella corrente

    nomeScalo  = [upper(aeroporto(1)) lower(aeroporto(2:end))];
    nomeMetodo = nome_metodo(metodo);
    formato    = lower(strrep(formato, '.', ''));
    if ~any(strcmp(formato, {'mat', 'xlsx'}))
        error('Formato non riconosciuto: %s (usare ''mat'' oppure ''xlsx'').', formato);
    end

    %% 1) dati grezzi dello scalo (una volta sola, poi passati ai worker) --
    fileDati = fullfile(radice, 'dati', [nomeScalo '_ASAP.xlsx']);
    t0 = tic;
    ist  = carica_istanza(fileDati);
    dati = prepara_dati(ist);
    tDati = toc(t0);

    %% 2) un file per seme --------------------------------------------------
    elenco = trova_file(cartella, nomeMetodo, nomeScalo, formato);
    nFile  = numel(elenco);

    %% 3) Hardware e scelta dei worker (come in esegui_semi_parallelo) -----
    nCoreVeloci = 6;     % i7-13620H: 6 core P. Su un altro PC: numero di core "veri"
    riservaGB   = 3;     % RAM lasciata a Windows e alla sessione principale
    switch lower(aeroporto)          % RAM stimata per worker (stima prudente)
        case 'roma',    gbPerWorker = 1.5;
        otherwise,      gbPerWorker = 1.0;
    end
    nFisici   = numero_core();
    ramLibera = ram_libera_gb();
    parallelo = esiste_parallel_toolbox();
    if ~parallelo
        nWorker = 1;
    elseif isempty(nWorker)
        nWorker = min([nFile, nCoreVeloci, nFisici]);
        if ~isnan(ramLibera)
            nWorker = min(nWorker, max(1, floor((ramLibera - riservaGB) / gbPerWorker)));
        end
        giri = ceil(nFile / nWorker);
        nWorker = ceil(nFile / giri);            % meno worker, stessi giri
    else
        nWorker = max(1, min(round(nWorker), nFile));
    end
    if parallelo && nWorker > 1
        pool = gcp('nocreate');
        if isempty(pool)
            fprintf('Avvio di %d worker (la prima volta richiede 30-60 secondi)...\n', nWorker);
            pool = parpool(nWorker);
        end
        nWorker = min(nWorker, pool.NumWorkers);
    end
    if nWorker > 1, mParfor = nWorker; else, mParfor = 0; end   % 0 = ciclo normale

    %% 4) verifica: un file per worker -------------------------------------
    fprintf('Verifica %s, %s: %d file, %d worker (core fisici %d, RAM libera %s)\n', ...
            nomeMetodo, nomeScalo, nFile, nWorker, nFisici, testo_gb(ramLibera));
    nSol = zeros(nFile, 1);  nOk = zeros(nFile, 1);
    tLet = zeros(nFile, 1);  tVer = zeros(nFile, 1);  primo = cell(nFile, 1);
    tInizio = tic;
    parfor (f = 1:nFile, mParfor)
        voce = elenco(f);
        [ns, no, pr, tl, tv] = verifica_file(voce, ist, dati);
        fprintf('  finito %s: %d soluzioni, %d non ammissibili, %.1f s\n', ...
                testo_seme(voce.seme), ns, ns - no, tl + tv);
        nSol(f) = ns;  nOk(f) = no;  primo{f} = pr;  tLet(f) = tl;  tVer(f) = tv;
    end
    tTotale = toc(tInizio);

    %% 5) tabella e registro, in ordine di seme ----------------------------
    T = repmat(struct('seme', NaN, 'file', '', 'formato', '', 'nSol', 0, 'nAmmissibili', 0, ...
                      'nNonAmmissibili', 0, 'tLettura', 0, 'tVerifica', 0, 'primoErrore', ''), nFile, 1);
    for f = 1:nFile
        T(f).seme = elenco(f).seme;  T(f).file = elenco(f).file;  T(f).formato = elenco(f).formato;
        T(f).nSol = nSol(f);  T(f).nAmmissibili = nOk(f);  T(f).nNonAmmissibili = nSol(f) - nOk(f);
        T(f).tLettura = tLet(f);  T(f).tVerifica = tVer(f);  T(f).primoErrore = primo{f};
    end

    fileReg = fullfile(cartella, sprintf('Verifica_%s_%s_%s.txt', nomeMetodo, nomeScalo, ...
                       datestr(now, 'yyyymmdd_HHMMSS')));
    fid = fopen(fileReg, 'w');
    if fid < 0, uscite = 1; else, uscite = [1 fid]; end
    scrivi(uscite, '\nVerifica delle soluzioni: %s, %s\n', nomeMetodo, nomeScalo);
    scrivi(uscite, 'Dati dello scalo: %s (%d coppie di voli, %d stand), letti in %.2f s\n', ...
           fileDati, dati.m, dati.n, tDati);
    scrivi(uscite, 'Cartella: %s;  file trovati: %d;  formato preferito: %s;  worker: %d\n\n', ...
           cartella, nFile, formato, nWorker);
    scrivi(uscite, '%6s %-6s %10s %12s %16s %12s %12s   %s\n', 'seme', 'tipo', 'soluzioni', ...
           'ammissibili', 'non ammissibili', 'lettura (s)', 'verifica (s)', 'primo errore');
    for f = 1:nFile
        scrivi(uscite, '%6s %-6s %10d %12d %16d %12.2f %12.2f   %s\n', testo_seme(T(f).seme), ...
               T(f).formato, T(f).nSol, T(f).nAmmissibili, T(f).nNonAmmissibili, ...
               T(f).tLettura, T(f).tVerifica, T(f).primoErrore);
    end

    nNoTot = sum(nSol - nOk);
    conProblemi = sum((nSol - nOk) > 0 | ~cellfun(@isempty, primo));
    scrivi(uscite, '\nTotale: %d file, %d soluzioni, %d non ammissibili, %d file con problemi.\n', ...
           nFile, sum(nSol), nNoTot, conProblemi);
    scrivi(uscite, ['Tempo reale: %.1f s con %d worker (somma dei tempi dei file: lettura %.1f s, ' ...
                    'verifica %.1f s)\n'], tTotale, nWorker, sum(tLet), sum(tVer));
    if nNoTot == 0 && conProblemi == 0
        scrivi(uscite, 'Tutte le soluzioni sono ammissibili.\n');
    end
    if fid >= 0
        fclose(fid);
        fprintf('Riepilogo salvato in %s\n', fileReg);
    end
end

% =========================================================================
function [nSol, nOk, primo, tLet, tVer] = verifica_file(voce, ist, dati)
% Lettura e verifica di un file: e' il lavoro svolto da un worker.
    t0 = tic;
    try
        X = leggi_assegnazioni(voce.file, voce.formato, ist);
        primo = '';
    catch err
        X = zeros(0, dati.m);  primo = err.message;
    end
    tLet = toc(t0);

    t0 = tic;
    nOk = 0;
    for h = 1:size(X, 1)
        [ok, msg] = verifica_soluzione(dati, X(h, :));
        if ok
            nOk = nOk + 1;
        elseif isempty(primo)
            primo = sprintf('sol. %d: %s', h, msg);
        end
    end
    tVer = toc(t0);
    nSol = size(X, 1);
end

function t = testo_seme(k)
    if isnan(k), t = '-'; else, t = sprintf('seme %d', k); end
end

function c = percorso_assoluto(c)
% Trasforma un percorso relativo (es. 'risultati') in assoluto.
    assoluto = (numel(c) >= 2 && c(2) == ':') || (~isempty(c) && any(c(1) == '\/'));
    if ~assoluto, c = fullfile(pwd, c); end
end

% =========================================================================
function nome = nome_metodo(metodo)
% Nome del metodo come compare nei file dei risultati.
    switch upper(strrep(strrep(metodo, '-', ''), '/', ''))
        case 'NSGA2',                         nome = 'NSGA2';
        case 'NSGAII',                        nome = 'NSGA2';
        case 'SMSEMOA',                       nome = 'SMSEMOA';
        case 'MOEAD',                         nome = 'MOEAD';
        case {'CHEBYSHEV', 'CHEBYCHEV'},      nome = 'Chebyshev';
        case {'EPSVINCOLI', 'EPSILON', 'EPS'}, nome = 'EpsVincoli';
        otherwise, error('Metodo non riconosciuto: %s', metodo);
    end
end

% =========================================================================
function elenco = trova_file(cartella, nomeMetodo, nomeScalo, formato)
% Un file per seme: quello nel formato preferito, altrimenti l'altro.
    if ~exist(cartella, 'dir'), error('Cartella non trovata: %s', cartella); end
    prefisso = ['Risultati_' nomeMetodo '_' nomeScalo];
    d = dir(fullfile(cartella, [prefisso '*']));
    semi = [];  conMat = {};  conXlsx = {};
    for i = 1:numel(d)
        if d(i).isdir, continue; end
        nome = d(i).name;
        if ~strncmp(nome, prefisso, numel(prefisso)), continue; end
        resto = nome(numel(prefisso)+1:end);          % es. '_seme9_soluzioni.mat'

        % 1) estensione: '_soluzioni.mat' oppure '.xlsx'
        if numel(resto) >= 14 && strcmp(resto(end-13:end), '_soluzioni.mat')
            tipo = 'mat';   resto = resto(1:end-14);
        elseif numel(resto) >= 5 && strcmp(resto(end-4:end), '.xlsx')
            tipo = 'xlsx';  resto = resto(1:end-5);
        else
            continue;                                 % altri file (registri, verifiche, ...)
        end

        % 2) seme: niente (scalarizzazione) oppure '_seme<k>'
        if isempty(resto)
            k = NaN;
        elseif numel(resto) > 5 && strcmp(resto(1:5), '_seme') && all(isstrprop(resto(6:end), 'digit'))
            k = str2double(resto(6:end));
        else
            continue;                                 % nome diverso, ad es. Risultati_NSGA2_Roma_v2.xlsx
        end

        j = find(semi == k | (isnan(semi) & isnan(k)), 1);
        if isempty(j), semi(end+1) = k; j = numel(semi); conMat{j} = ''; conXlsx{j} = ''; end %#ok<AGROW>
        if strcmp(tipo, 'xlsx'), conXlsx{j} = fullfile(cartella, nome);
        else,                    conMat{j}  = fullfile(cartella, nome); end
    end
    if isempty(semi)
        error('Nessun file Risultati_%s_%s[_seme<k>](_soluzioni.mat|.xlsx) in %s.', ...
              nomeMetodo, nomeScalo, cartella);
    end
    chiave = semi;  chiave(isnan(chiave)) = -1;
    [~, ordine] = sort(chiave);
    elenco = repmat(struct('seme', NaN, 'file', '', 'formato', ''), numel(semi), 1);
    for r = 1:numel(ordine)
        j = ordine(r);
        elenco(r).seme = semi(j);
        if strcmp(formato, 'mat'), primo = conMat{j}; secondo = conXlsx{j}; altro = 'xlsx';
        else,                      primo = conXlsx{j}; secondo = conMat{j}; altro = 'mat'; end
        if ~isempty(primo), elenco(r).file = primo;   elenco(r).formato = formato;
        else,               elenco(r).file = secondo; elenco(r).formato = altro; end
    end
end

% =========================================================================
function X = leggi_assegnazioni(file, formato, ist)
% Assegnazioni del file come indici degli stand di ist (una riga per
% soluzione, colonne nell'ordine delle coppie di voli di ist). Uno stand
% mancante o inesistente diventa 0 e viene segnalato dal vincolo 1.
    if strcmp(formato, 'mat')
        S = load(file, 'X', 'standId', 'voli');
        Xf  = double(S.X);
        idS = nan(size(Xf));
        dentro = Xf >= 1 & Xf <= numel(S.standId);
        idS(dentro) = S.standId(Xf(dentro));            % indici del file -> codici degli stand
        idVoli = S.voli.id;
    else
        A = leggi_tutte_assegnazioni(file);             % anche se divisa in piu' fogli
        idVoli = A(2:end, 1);
        B = A(2:end, 4:end);                            % m x nSol (codici degli stand)
        idS = nan(size(B));
        for q = 1:numel(B)
            if isnumeric(B{q}) && isscalar(B{q}), idS(q) = B{q}; end
        end
        idS = idS';                                     % nSol x m
    end

    % coppie di voli: stesso insieme di ist, eventualmente in altro ordine
    idVoli = cellfun(@testo, idVoli(:), 'UniformOutput', false);
    [presente, pos] = ismember(ist.voli.id(:), idVoli);
    if numel(idVoli) ~= numel(ist.voli.id) || ~all(presente)
        error('le coppie di voli del file (%d) non coincidono con quelle dello scalo (%d)', ...
              numel(idVoli), numel(ist.voli.id));
    end
    idS = idS(:, pos);

    % codici degli stand -> indici di ist.stand
    [~, X] = ismember(idS, ist.stand.id);               % 0 se mancante o inesistente
end

function s = testo(x)
    if ischar(x), s = x; elseif isnumeric(x), s = num2str(x); else, s = char(x); end
end

% =========================================================================
function D = prepara_dati(ist)
% Quantita' che non dipendono dalla soluzione, calcolate una volta sola
% dai dati grezzi (stesse formule di verifica_ammissibilita.m).
    v = ist.voli;  s = ist.stand;
    m = numel(v.w);  n = numel(s.id);  T = 1440;

    % estremi di sosta (Osservazione sulle soste incomplete)
    hatA = zeros(m, 1);  hatD = zeros(m, 1);
    for a = 1:m
        if v.haArr(a), hatA(a) = v.tA(a); else, hatA(a) = max(0, v.tD(a) - (v.mv(a) + 30)); end
        if v.haPar(a), hatD(a) = v.tD(a); else, hatD(a) = min(T, v.tA(a) + v.mv(a) + 30); end
    end

    % relazioni tra stand (una coppia puo' essere sia sovrapposta sia adiacente)
    relSov = false(n);  relAdj = false(n);
    for a = 1:n
        for b = 1:n
            if a == b, continue; end
            relSov(a, b) = any(s.sovrapposti{a} == s.id(b)) || any(s.sovrapposti{b} == s.id(a));
            relAdj(a, b) = any(s.adiacenti{a} == s.id(b))   || any(s.adiacenti{b} == s.id(a));
        end
    end

    D = struct('v', v, 's', s, 'm', m, 'n', n, 'hatA', hatA, 'hatD', hatD, ...
               'relSov', relSov, 'relAdj', relAdj);
end

% =========================================================================
function [ok, msg] = verifica_soluzione(D, p)
% Controllo di una soluzione p (p(v) = indice dello stand della coppia v).
    v = D.v;  s = D.s;  m = D.m;
    ok = true;  msg = '';

    % vincolo 1: ogni coppia di voli ha uno stand esistente
    k = find(p < 1 | p > D.n | p ~= round(p), 1);
    if ~isempty(k)
        ok = false; msg = sprintf('%s: stand mancante o inesistente', v.id{k}); return;
    end

    tin = zeros(m, 1);  tout = zeros(m, 1);
    for a = 1:m
        st = p(a);
        tin(a)  = D.hatA(a) - v.haArr(a) * (v.bA(a) + s.tauIn(st));
        tout(a) = D.hatD(a) + v.haPar(a) * (v.bD(a) + s.thetaOut(st));

        if v.w(a) > s.W(st)                                         % vincolo 2a
            ok = false; msg = sprintf('%s: apertura alare oltre il limite dello stand %d', v.id{a}, s.id(st)); return;
        end
        if abs(v.sch(a) - s.SCH(st)) > 1                            % vincolo 2b
            ok = false; msg = sprintf('%s: regime doganale incompatibile con lo stand %d', v.id{a}, s.id(st)); return;
        end
    end

    for a = 1:m-1
        for b = a+1:m
            sa = p(a);  sb = p(b);
            stesso      = (sa == sb);
            sovrapposti = D.relSov(sa, sb);
            adiacenti   = D.relAdj(sa, sb);
            if ~(stesso || sovrapposti || adiacenti), continue; end

            % vincoli 3a e 3b: I_a e I_b non devono intersecarsi
            if (stesso || sovrapposti) && tin(a) <= tout(b) && tin(b) <= tout(a)
                ok = false;
                msg = sprintf('%s e %s si sovrappongono sugli stand %d e %d', v.id{a}, v.id{b}, s.id(sa), s.id(sb));
                return;
            end
            % vincolo 4: le finestre di manovra non devono intersecarsi
            if adiacenti && finestre_si_intersecano(v, s, a, sa, b, sb)
                ok = false;
                msg = sprintf('%s e %s manovrano insieme sugli stand adiacenti %d e %d', v.id{a}, v.id{b}, s.id(sa), s.id(sb));
                return;
            end
        end
    end
end

function tf = finestre_si_intersecano(v, s, a, sa, b, sb)
% Vero se M_{a,sa} e M_{b,sb} hanno intersezione non vuota.
    Wa = finestre(v, s, a, sa);  Wb = finestre(v, s, b, sb);
    tf = false;
    for i = 1:size(Wa, 1)
        for j = 1:size(Wb, 1)
            if max(Wa(i, 1), Wb(j, 1)) <= min(Wa(i, 2), Wb(j, 2)), tf = true; return; end
        end
    end
end

function W = finestre(v, s, a, st)
% Finestre di manovra del volo a sullo stand st: una riga [inizio, fine]
% per M^in (se esiste l'arrivo) e una per M^out (se esiste la partenza).
    W = zeros(0, 2);
    if v.haArr(a), W(end+1, :) = [v.tA(a) - v.bA(a) - s.tauIn(st), v.tA(a)]; end
    if v.haPar(a), W(end+1, :) = [v.tD(a), v.tD(a) + v.bD(a) + s.thetaOut(st)]; end
end

% =========================================================================
function scrivi(uscite, varargin)
% Stampa a schermo e nel file di riepilogo.
    for u = uscite, fprintf(u, varargin{:}); end
end

% =========================================================================
% Hardware (stesse funzioni di esegui_semi_parallelo.m)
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

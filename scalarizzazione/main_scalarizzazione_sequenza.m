%% ========================================================================
%  MAIN_SCALARIZZAZIONE_SEQUENZA
%  Esegue in successione sullo stesso scalo:
%    1) scalarizzazione di Chebyshev aumentata ('chebyshev')
%    2) metodo degli epsilon-vincoli ('epsvincoli')
%
%  I problemi lineari interi sono risolti con CPLEX (milp_cplex.m,
%  opzioni_cplex.m). Per i semi da 1 a 30 in coda/parallelo:
%  esegui_scalarizzazione_semi.m nella cartella principale.
%
%  Per ogni metodo salva nella cartella risultati:
%    - Risultati_<Metodo>_<Scalo>_soluzioni.mat (formato evolutivi +
%      ottimoSol e gapRelSol per filtraggio diretto da MATLAB)
%    - Risultati_<Metodo>_<Scalo>.xlsx (fogli standard evolutivi +
%      'Stato soluzioni' + 'Parametri' con GapRelativo_perc, con le
%      assegnazioni ottime certificate evidenziate in verde)
%    - Risultati_<Metodo>_<Scalo>.mat (struct completa con gap e dettagli)
%    - <Metodo>_fig_archivio_<Scalo>.png e <Metodo>_fig_frontiera_<Scalo>.png
% =========================================================================
clear; clc; close all;
radice = fileparts(fileparts(mfilename('fullpath')));       % cartella principale (percorso assoluto)
addpath(fullfile(radice, 'comune'));
cartDati = fullfile(radice, 'dati');
cartRis  = fullfile(radice, 'risultati');
if ~exist(cartRis, 'dir'), mkdir(cartRis); end

%% 1) Scelta dello scalo e sequenza dei metodi -----------------------------
aeroporto      = 'Catania';                 % 'Trapani' | 'Catania' | 'Roma'
sequenzaMetodi = {'chebyshev', 'epsvincoli'};

%% 2) Parametri ------------------------------------------------------------
par = struct();
par.seme     = 1;       % seme del generatore casuale (riproducibilita')
par.tempoBB  = 90;      % secondi totali di CPLEX per ogni problema
par.tempoLNS = 0;       % secondi di ricerca a vicinato esterna (0 = disattivata)
par.partenza = 'nessuna';  % 'nessuna': CPLEX parte senza soluzione iniziale
                           % 'archivio': MIP start = migliore soluzione gia' trovata

% --- CPLEX (milp_cplex.m) ---
% thread = 0: CPLEX usa tutti i core. Il percorso di cplex.exe e' in opzioni_cplex.m.
% polishAfter: secondi dopo i quali attivare il Solution Polishing (0 = disattivato).
par.cplex = opzioni_cplex('thread', 0, 'polishAfter', 120);

% --- Chebyshev aumentato ---
par.pesi  = 'griglia';  % 'griglia': tutti i pesi multipli di 1/H (genera_pesi.m)
                        % 'casuali': nPesi vettori estratti a caso sul simplesso,
                        %            piu' i vertici e_r (un solo obiettivo)
par.nPesi = 84;         % numero di pesi casuali (solo con 'casuali')
par.rho   = 0.01;       % coefficiente del termine aumentato
par.tau   = 0.01;       % riferimento z = zid - tau (antiId - zid); 0 = vettore ideale

% --- epsilon-vincoli ---
par.hPrincipale = 1;      % obiettivo/i da minimizzare (anche un vettore, es. [1 7])
par.livelli     = [0.20 0.40 0.60 0.80 1]; % livelli delle soglie (obiettivi normalizzati)
% par.rhoEps      = 1e-4;                 % versione aumentata (ottimi forti + chiusura piu' rapida)
par.rhoEps      = 0;                    % 0 = metodo classico della tesi
% Parametri che dipendono dallo scalo:
%   H        divisioni della griglia dei pesi (il numero di pesi cresce in
%            fretta: con 7 obiettivi H = 2 -> 28 pesi, H = 3 -> 84, H = 4 -> 210);
%   nSoglie  numero massimo di vettori di soglie per ogni h.
switch lower(aeroporto)
    case 'trapani',  par.H = 3;  par.nSoglie = 56;
    case 'catania',  par.H = 3;  par.nSoglie = 84;
    case 'roma',     par.H = 3;  par.nSoglie = 84;
    otherwise, error('Scalo non riconosciuto: %s', aeroporto);
end

%% 3) Lettura dati e costruzione MILP di base (una volta sola) -------------
nomeScalo = [upper(aeroporto(1)) lower(aeroporto(2:end))];
fileExcel = fullfile(cartDati, [nomeScalo '_ASAP.xlsx']);
fprintf('Istanza usata: %s\n', fileExcel);
ist = carica_istanza(fileExcel);
mdl = costruisci_modello(ist);          % legge anche ideale e anti-ideale
rif = mdl.rif;
P   = costruisci_milp(mdl);             % regione X in forma lineare intera
S   = base_scalare(P, rif);             % obiettivi normalizzati + blocco LP base
noncostanti = S.noncostanti;
fprintf('Scalo: %s  |  m = %d coppie di voli, n = %d stand, variabili x: %d\n\n', ...
        nomeScalo, mdl.m, mdl.n, P.N);

risultati = struct();

%% 4) Esecuzione in successione: Chebyshev -> EpsVincoli -------------------
for im = 1:numel(sequenzaMetodi)
    metodo = sequenzaMetodi{im};
    rng(par.seme);

    switch lower(metodo)
        case 'chebyshev'
            nomeMetodo = 'Chebyshev';
            if strcmpi(par.pesi, 'griglia')
                Wnoncostanti = genera_pesi(nnz(noncostanti), par.H);
            else
                Wnoncostanti = -log(rand(par.nPesi, nnz(noncostanti)));
                Wnoncostanti = [eye(nnz(noncostanti)); Wnoncostanti ./ sum(Wnoncostanti, 2)];
            end
            Par = zeros(size(Wnoncostanti, 1), 7);
            Par(:, noncostanti) = Wnoncostanti;
            met.costruisci = @(q) scalarizza_chebyshev(S, q, par.rho, par.tau);
            met.nomiPar = {'w1','w2','w3','w4','w5','w6','w7'};

        case 'epsvincoli'
            nomeMetodo = 'EpsVincoli';
            Par = zeros(0, 8);
            for h = par.hPrincipale(:)'
                if ~noncostanti(h), continue; end
                E = genera_soglie(noncostanti, h, par.livelli, par.nSoglie);
                Par = [Par; repmat(h, size(E, 1), 1), E];          %#ok<AGROW>
            end
            met.costruisci = @(q) scalarizza_epsvincoli(S, q(1), q(2:8), par.rhoEps);
            met.nomiPar = {'h','eps1','eps2','eps3','eps4','eps5','eps6','eps7'};

        otherwise
            error('Metodo non riconosciuto: %s', metodo);
    end

    fprintf('========================================================================\n');
    fprintf('METODO %d/%d: %s  |  obiettivi non costanti: %d  |  problemi: %d\n', ...
            im, numel(sequenzaMetodi), nomeMetodo, nnz(noncostanti), size(Par, 1));
    fprintf('========================================================================\n');

    tTot = tic;
    ris = costruisci_frontiera(ist, mdl, S, rif, Par, met, par);
    ris.tempoTotale = toc(tTot);

    st = ris.dettaglio.Stato;
    nonCert = (st == "B&B + LNS") | (st == "non certificato");
    gapNonCert = ris.dettaglio.GapRelativo_perc(nonCert);
    gapNonCert = gapNonCert(isfinite(gapNonCert));
    fprintf('\nOttimi certificati: %d | non certificati: %d | inammissibili: %d | senza soluzione: %d\n', ...
            nnz(st == "ottimo"), nnz(nonCert), nnz(st == "inammissibile"), ...
            nnz(st == "nessuna soluzione"));
    if ~isempty(gapNonCert)
        fprintf('Gap relativo %% (non certificati): media %.2f%% | mediana %.2f%% | max %.2f%%\n', ...
                mean(gapNonCert), median(gapNonCert), max(gapNonCert));
    end
    fprintf('Assegnazioni distinte: %d | non dominate: %d (ottime certificate: %d) | tempo: %.0f s\n\n', ...
            ris.nTrovate, size(ris.F, 1), nnz(ris.ottimoSol), ris.tempoTotale);

    if isempty(ris.F)
        warning('%s su %s: nessuna soluzione trovata. Salto il salvataggio e passo al metodo successivo.', ...
                nomeMetodo, nomeScalo);
        continue;
    end

    % ---- Salvataggio stile metodi evolutivi + Stato soluzioni + Parametri -
    base = fullfile(cartRis, ['Risultati_' nomeMetodo '_' nomeScalo]);
    fileOut = [base '.xlsx'];
    info = struct('algoritmo', nomeMetodo, 'scalo', nomeScalo, 'seme', par.seme, ...
                  'N', size(Par, 1), 'generazioni', [], 'valutazioni', [], ...
                  'tempo', round(ris.tempoTotale, 1));

    mostra_risultati(ist, mdl, ris, fileOut, false, rif, [nomeMetodo '_'], info);

    % Aggiunge maschera ottimi e gap relativo % anche in _soluzioni.mat
    ottimoSol = ris.ottimoSol;
    gapRelSol = ris.gapRelSol;
    save([base '_soluzioni.mat'], 'ottimoSol', 'gapRelSol', '-append');

    % Foglio 'Stato soluzioni' (una riga per soluzione della frontiera)
    Ts = ris.statoSoluzioni;
    Ts.OttimoScalare          = cellstr(Ts.OttimoScalare);
    Ts.ProblemiOttimi         = cellstr(Ts.ProblemiOttimi);
    Ts.ProblemiNonCertificati = cellstr(Ts.ProblemiNonCertificati);
    writetable(Ts, fileOut, 'Sheet', 'Stato soluzioni');

    % Foglio 'Parametri' (una riga per problema scalare, con GapRelativo_perc)
    T = ris.dettaglio;
    T.Stato              = cellstr(T.Stato);
    T.SoluzioneFrontiera = cellstr(T.SoluzioneFrontiera);
    num = varfun(@isnumeric, T, 'OutputFormat', 'uniform');
    V = T{:, num};  V(isinf(V)) = NaN;  T{:, num} = V;
    writetable(T, fileOut, 'Sheet', 'Parametri');

    % Evidenziazione visiva su Excel (verde = ottimo certificato, giallo = non certificato)
    evidenzia_ottimi_excel(fileOut, ris, mdl.m);

    % Salvataggio struct completa in .mat
    ris.par = par;  ris.metodo = nomeMetodo;
    save([base '.mat'], '-struct', 'ris');
    risultati.(nomeMetodo) = ris;

    % ---- Figure ----------------------------------------------------------
    fig1 = figure('Name', ['Andamento di ' nomeMetodo]);
    plot(1:size(Par, 1), ris.storia.archivio, 'LineWidth', 1.5); grid on;
    xlabel('problemi scalari risolti'); ylabel('soluzioni non dominate');
    title(['Soluzioni non dominate (' nomeMetodo ')']);
    salva_figura(fig1, fullfile(cartRis, [nomeMetodo '_fig_archivio_' nomeScalo '.png']));

    [~, hComp] = min(sum(ris.Fn, 2));
    fig2 = figure('Name', ['Approssimazione della frontiera di Pareto (' nomeMetodo ')']);
    plot(1:7, ris.Fn', 'Color', [0.6 0.6 0.6]); hold on;
    plot(1:7, ris.Fn(hComp, :), 'r', 'LineWidth', 2);
    set(gca, 'XTick', 1:7, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
    ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)'); grid on;
    title(['Soluzioni non dominate, ' nomeMetodo ' (in rosso il compromesso)']);
    salva_figura(fig2, fullfile(cartRis, [nomeMetodo '_fig_frontiera_' nomeScalo '.png']));
end

%% ========================================================================
function evidenzia_ottimi_excel(fileExcel, ris, m)
% EVIDENZIA_OTTIMI_EXCEL  Evidenzia in verde le assegnazioni e le righe
%                         corrispondenti a ottimi certificati del problema
%                         scalare (Windows con Excel installato).
    if ~ispc, return; end
    try
        excel = actxserver('Excel.Application');
    catch
        warning('Excel COM non disponibile: evidenziazione a colori saltata (vedi foglio "Stato soluzioni").');
        return;
    end
    cExcel = onCleanup(@() safe_quit(excel));
    excel.Visible = false;
    excel.DisplayAlerts = false;

    wb = excel.Workbooks.Open(fileExcel);
    cWb = onCleanup(@() safe_close(wb));

    verdeSfondo  = 198 + 256 * 239 + 65536 * 206;   % verde chiaro (#C6EFCE)
    verdeTesto   = 0   + 256 * 97  + 65536 * 0;     % verde scuro  (#006100)
    gialloSfondo = 255 + 256 * 235 + 65536 * 156;   % giallo chiaro (#FFEB9C)

    ott  = ris.ottimoSol(:);
    nSol = numel(ott);

    % 1) Fogli 'Frontiera' e 'Frontiera normalizzata': righe ottime in verde
    for nomeF = {'Frontiera', 'Frontiera normalizzata'}
        ws = wb.Sheets.Item(nomeF{1});
        for h = find(ott)'
            rngCell = ws.Range(ws.Cells(h + 1, 1), ws.Cells(h + 1, 8));
            rngCell.Interior.Color = verdeSfondo;
            rngCell.Font.Color = verdeTesto;
            rngCell.Font.Bold = true;
        end
    end

    % 2) Foglio 'Assegnazioni' (soluzioni rappresentative di mostra_risultati)
    [~, hMin]  = min(ris.F, [], 1);
    [~, hComp] = min(sum(ris.Fn, 2));
    scelte = [hMin, hComp];
    ws = wb.Sheets.Item('Assegnazioni');
    for j = 1:numel(scelte)
        if ott(scelte(j))
            col = 3 + j;
            rngCell = ws.Range(ws.Cells(1, col), ws.Cells(m + 1, col));
            rngCell.Interior.Color = verdeSfondo;
            ws.Cells(1, col).Font.Color = verdeTesto;
            ws.Cells(1, col).Font.Bold = true;
        end
    end

    % 3) Fogli 'Tutte le assegnazioni' (, '(2)', ...): colonne ottime in verde
    maxSolFoglio = 16000;
    nFogli = max(1, ceil(nSol / maxSolFoglio));
    for q = 1:nFogli
        if q == 1
            nomeF = 'Tutte le assegnazioni';
        else
            nomeF = sprintf('Tutte le assegnazioni (%d)', q);
        end
        ws = wb.Sheets.Item(nomeF);
        iStart = (q - 1) * maxSolFoglio + 1;
        iEnd   = min(q * maxSolFoglio, nSol);
        for rel = find(ott(iStart:iEnd))'
            col = 3 + rel;
            rngCell = ws.Range(ws.Cells(1, col), ws.Cells(m + 1, col));
            rngCell.Interior.Color = verdeSfondo;
            ws.Cells(1, col).Font.Color = verdeTesto;
            ws.Cells(1, col).Font.Bold = true;
        end
    end

    % 4) Foglio 'Stato soluzioni': righe SI in verde
    ws = wb.Sheets.Item('Stato soluzioni');
    nColS = size(ris.statoSoluzioni, 2);
    for h = find(ott)'
        rngCell = ws.Range(ws.Cells(h + 1, 1), ws.Cells(h + 1, nColS));
        rngCell.Interior.Color = verdeSfondo;
        rngCell.Font.Color = verdeTesto;
        rngCell.Font.Bold = true;
    end

    % 5) Foglio 'Parametri': verde per "ottimo", giallo per non certificato
    ws = wb.Sheets.Item('Parametri');
    nColP = size(ris.dettaglio, 2);
    st = ris.dettaglio.Stato;
    for i = 1:numel(st)
        rngCell = ws.Range(ws.Cells(i + 1, 1), ws.Cells(i + 1, nColP));
        if st(i) == "ottimo"
            rngCell.Interior.Color = verdeSfondo;
            rngCell.Font.Color = verdeTesto;
        elseif st(i) == "B&B + LNS" || st(i) == "non certificato"
            rngCell.Interior.Color = gialloSfondo;
        end
    end

    wb.Save();
    clear cWb cExcel;
end

function safe_close(wb)
    try, wb.Close(false); catch, end
end

function safe_quit(excel)
    try, excel.Quit(); excel.delete(); catch, end
end

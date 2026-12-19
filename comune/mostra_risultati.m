function mostra_risultati(ist, mdl, ris, fileUscita, conGrafici, rif, prefisso, info)
% MOSTRA_RISULTATI  Tabelle, grafici ed esportazione delle soluzioni trovate.
%
%   mostra_risultati(ist, mdl, ris, fileUscita, conGrafici, rif)
%   mostra_risultati(ist, mdl, ris, fileUscita, conGrafici, rif, prefisso, info)
%
%   rif   (facoltativo) vettore ideale rif.zid e vettore anti-ideale rif.antiId
%         dello scalo (carica_riferimenti.m). Se presente, ogni obiettivo
%         viene normalizzato in [0,1] con essi (0 = ideale, 1 = anti-ideale);
%         altrimenti con il migliore e il peggiore valore trovati.
%   prefisso  (facoltativo) prefisso dei nomi delle figure salvate:
%         ''  per NSGA-II, 'MOEAD_', 'SMSEMOA_', 'Chebyshev_', 'EpsVincoli_'
%   info  (facoltativo) struct con le informazioni dell'esecuzione, scritte
%         nel foglio 'Info' del file Excel: algoritmo, scalo, seme, N,
%         generazioni, valutazioni, tempo (s). Data e ora, versione di
%         MATLAB e numero di soluzioni vengono aggiunti qui.
%
%   - stampa il valore migliore e peggiore di ogni obiettivo trovato;
%   - individua le soluzioni rappresentative: la migliore per ciascun
%     obiettivo e una soluzione di compromesso (la piu' vicina al vettore
%     ideale dopo la normalizzazione, in norma l1);
%   - salva su Excel tutti i vettori obiettivo (foglio 'Frontiera'), gli
%     stessi normalizzati (foglio 'Frontiera normalizzata'), le
%     assegnazioni volo -> stand delle soluzioni rappresentative
%     (foglio 'Assegnazioni'), le informazioni dell'esecuzione ('Info') e
%     le assegnazioni di TUTTE le soluzioni ('Tutte le assegnazioni': una
%     colonna per soluzione, nello stesso ordine del foglio 'Frontiera';
%     oltre 16000 soluzioni le colonne proseguono nei fogli 'Tutte le
%     assegnazioni (2)', '(3)', ..., perche' Excel ammette al massimo 16384
%     colonne: leggi_tutte_assegnazioni.m li rilegge come un unico foglio);
%   - se ris contiene popX e popF (algoritmi evolutivi), salva anche le
%     soluzioni della POPOLAZIONE FINALE, cioe' quelle che l'algoritmo
%     restituisce SENZA l'archivio esterno: le ammissibili non dominate
%     della popolazione all'ultima generazione. Fogli 'Assegnazioni pop.
%     finale' (una colonna per soluzione, Pop 1, Pop 2, ...) e 'Valutazioni
%     pop. finale' (i sette obiettivi), entrambi con una nota iniziale;
%   - salva le stesse informazioni in <fileUscita senza .xlsx>_soluzioni.mat
%     (scritto PRIMA dell'Excel, cosi' le soluzioni restano anche se la
%     scrittura dell'Excel fallisse)
%     (obiettivi, obiettivi normalizzati, assegnazioni, voli, stand), che
%     scegli_compromesso.m usa per la scelta del decisore;
%   - se conGrafici e' vero, disegna il numero di soluzioni non dominate
%     nell'archivio lungo le generazioni e la frontiera (coordinate
%     parallele) e salva le due figure, nella cartella di fileUscita, come
%     <prefisso>fig_archivio_<Scalo>.png e <prefisso>fig_frontiera_<Scalo>.png
%     (300 dpi, sfondo bianco: salva_figura.m); se ris contiene popF,
%     disegna e salva anche la frontiera normalizzata della sola popolazione
%     finale, senza archivio: <prefisso>fig_popolazione_<Scalo>.png.
%   Il file .mat contiene solo le soluzioni dell'archivio.
%
%   Nelle tabelle f6 e' riportata con il suo segno naturale (da massimizzare).

    if nargin < 6, rif = []; end
    if nargin < 7 || isempty(prefisso), prefisso = ''; end
    if nargin < 8 || isempty(info), info = struct(); end
    if ~isfield(info, 'algoritmo'), info.algoritmo = 'NSGA-II'; end
    if ~isfield(info, 'scalo'),     info.scalo = ''; end

    F = ris.F;  X = ris.X;  nSol = size(F, 1);
    if nSol == 0, fprintf('Nessuna soluzione da mostrare.\n'); return; end
    nomi = mdl.nomiObiettivi;

    % --- punto ideale e punto anti-ideale dell'approssimazione ------------------
    ideale = min(F, [], 1);  antiId = max(F, [], 1);
    Fnat = F;  Fnat(:, 6) = -F(:, 6);                   % f6 con segno naturale
    fprintf('Soluzioni non dominate trovate: %d\n\n', nSol);
    fprintf('%-18s %12s %12s\n', 'Obiettivo', 'migliore', 'peggiore');
    for k = 1:mdl.k
        if k == 6, a = -ideale(k); b = -antiId(k); else, a = ideale(k); b = antiId(k); end
        fprintf('%-18s %12.1f %12.1f\n', nomi{k}, a, b);
    end

    % --- normalizzazione min-max e soluzione di compromesso -----------------------
    if ~isempty(rif)
        Fnorm = normalizza(F, rif.zid, rif.antiId);     % 0 = ideale, 1 = anti-ideale
        fuori = nnz(Fnorm < -1e-9 | Fnorm > 1 + 1e-9);
        fprintf('\nNormalizzazione con il vettore ideale e il vettore anti-ideale dello scalo.\n');
        if fuori > 0
            fprintf(['Attenzione: %d valori normalizzati cadono fuori da [0,1] ' ...
                     '(ideale o anti-ideale da migliorare).\n'], fuori);
        end
    else
        Fnorm = normalizza(F, ideale, antiId);          % 0 = migliore, 1 = peggiore trovato
    end
    [~, hComp] = min(sum(Fnorm, 2));

    % --- popolazione finale senza archivio (solo algoritmi evolutivi) ----------
    % ris.popX, ris.popF: soluzioni ammissibili non dominate della popolazione
    % all'ultima generazione, cioe' il risultato dell'algoritmo SENZA
    % l'archivio esterno. Stessa normalizzazione dell'archivio, ordinate per
    % f1 crescente come il foglio 'Frontiera'.
    conPop = isfield(ris, 'popF') && isfield(ris, 'popX') && ~isempty(ris.popF);
    if conPop
        [~, ordPop] = sort(ris.popF(:, 1));
        Fp = ris.popF(ordPop, :);  Xp = ris.popX(ordPop, :);  nPop = size(Fp, 1);
        Fpnat = Fp;  Fpnat(:, 6) = -Fp(:, 6);              % f6 con segno naturale
        if ~isempty(rif)
            Fpnorm = normalizza(Fp, rif.zid, rif.antiId);
        else
            Fpnorm = normalizza(Fp, ideale, antiId);       % stessi estremi dell'archivio
        end
        fprintf('\nSoluzioni della popolazione finale (senza archivio): %d\n', nPop);
    else
        nPop = 0;
    end

    % --- soluzioni rappresentative --------------------------------------------------
    % la migliore per ciascun obiettivo e quella di compromesso
    [~, hMin] = min(F, [], 1);
    scelte    = [hMin, hComp];
    etichette = [arrayfun(@(k) sprintf('min f%d', k), 1:mdl.k, 'UniformOutput', false), {'compromesso'}];
    etichette{6} = 'max f6';
    fprintf('\n%-12s', 'Soluzione');  fprintf('%10s', 'f1','f2','f3','f4','f5','f6','f7');  fprintf('\n');
    for j = 1:numel(scelte)
        fprintf('%-12s', etichette{j});  fprintf('%10.1f', Fnat(scelte(j), :));  fprintf('\n');
    end

    % --- esportazione su Excel ------------------------------------------------------
    % Foglio 'Frontiera': una riga per soluzione con i sette obiettivi
    T1 = [{'Soluzione'}, nomi; num2cell([(1:nSol)', Fnat])];
    % Foglio 'Frontiera normalizzata': gli stessi obiettivi riportati in [0,1]
    T3 = [{'Soluzione'}, nomi; num2cell([(1:nSol)', Fnorm])];
    % Foglio 'Assegnazioni': una riga per coppia di voli e una colonna per
    % ciascuna soluzione rappresentativa (stand assegnato)
    v = ist.voli;
    arr = v.voloArr;  par = v.voloPar;
    arr(~v.haArr) = {''};  par(~v.haPar) = {''};
    T2 = [[{'ID', 'Volo arrivo', 'Volo partenza'}, etichette]; ...
          [v.id, arr, par, num2cell(ist.stand.id(X(scelte, :)'))]];
    % Foglio 'Info': informazioni dell'esecuzione (solo dati, due colonne)
    T4 = info_esecuzione(info, nSol, nPop);
    % Fogli 'Tutte le assegnazioni': come 'Assegnazioni', ma con una colonna
    % per ogni soluzione (Sol 1, Sol 2, ... come nel foglio 'Frontiera').
    % Excel ammette al massimo 16384 colonne: oltre maxSolFoglio soluzioni le
    % colonne continuano nei fogli 'Tutte le assegnazioni (2)', '(3)', ...,
    % ognuno con le stesse tre colonne iniziali (ID, Volo arrivo, Volo
    % partenza) e la numerazione Sol che prosegue. I fogli vengono costruiti
    % uno alla volta al momento della scrittura (una sola tabella con decine
    % di migliaia di colonne occuperebbe gigabyte di memoria).
    % leggi_tutte_assegnazioni.m li rimette insieme.
    maxSolFoglio = 16000;
    nFogliTutte = max(1, ceil(nSol / maxSolFoglio));
    % Fogli della popolazione finale (senza archivio): una nota iniziale, una
    % riga vuota e poi la tabella. 'Valutazioni pop. finale': una riga per
    % soluzione (Pop 1, Pop 2, ...) con i sette obiettivi; 'Assegnazioni pop.
    % finale': una colonna per soluzione, nello stesso ordine.
    if conPop
        nota = {['Popolazione finale dell''algoritmo (ris.popX, ris.popF): soluzioni ' ...
                 'ammissibili non dominate della popolazione all''ultima generazione, ' ...
                 'SENZA l''archivio esterno. Le soluzioni dell''archivio sono nei fogli ' ...
                 '''Frontiera'' e ''Tutte le assegnazioni''.']};
        nomiPop = arrayfun(@(h) sprintf('Pop %d', h), 1:nPop, 'UniformOutput', false);
        T6 = [nota, cell(1, mdl.k); cell(1, mdl.k + 1); ...
              [{'Soluzione'}, nomi]; [nomiPop', num2cell(Fpnat)]];
        T7 = [nota, cell(1, nPop + 2); cell(1, nPop + 3); ...
              [{'ID', 'Volo arrivo', 'Volo partenza'}, nomiPop]; ...
              [v.id, arr, par, num2cell(ist.stand.id(Xp'))]];
    end
    % --- tutte le soluzioni in formato .mat (PRIMA dell'Excel) --------------------
    % Si salva per primo il .mat, cosi' le soluzioni non vanno perse anche se
    % la scrittura dell'Excel dovesse fallire.
    % S.X(h, v) = indice dello stand assegnato alla coppia v nella soluzione h;
    % lo stand vero e' S.standId(S.X(h, v)). Le righe seguono il foglio 'Frontiera'.
    [cartella, base] = fileparts(fileUscita);
    S = struct();
    S.F       = F;                      % obiettivi da minimizzare (con -f6)
    S.Fnat    = Fnat;                   % obiettivi con il segno naturale
    S.Fnorm   = Fnorm;                  % obiettivi normalizzati (0 = ideale)
    S.X       = uint16(X);              % assegnazioni (indici degli stand)
    S.standId = ist.stand.id;
    S.voli    = struct('id', {v.id}, 'voloArr', {arr}, 'voloPar', {par});
    S.nomiObiettivi = nomi;
    S.rif     = rif;                    % ideale e anti-ideale usati ([] = valori trovati)
    S.info    = info;
    S.fileExcel = fileUscita;
    fileMat = fullfile(cartella, [base '_soluzioni.mat']);
    save(fileMat, '-struct', 'S', '-v7');
    fprintf('Tutte le soluzioni salvate in %s\n', fileMat);

    % --- esportazione su Excel ---------------------------------------------------
    if exist('writecell', 'file') || exist('writecell', 'builtin')
        if exist(fileUscita, 'file'), delete(fileUscita); end
        writecell(T1, fileUscita, 'Sheet', 'Frontiera');
        writecell(T3, fileUscita, 'Sheet', 'Frontiera normalizzata');
        writecell(T2, fileUscita, 'Sheet', 'Assegnazioni');
        writecell(T4, fileUscita, 'Sheet', 'Info');
        for q = 1:nFogliTutte                 % 'Tutte le assegnazioni', '(2)', '(3)', ...
            solQ = (q - 1) * maxSolFoglio + 1 : min(q * maxSolFoglio, nSol);   % soluzioni del foglio q
            T5 = [[{'ID', 'Volo arrivo', 'Volo partenza'}, ...
                   arrayfun(@(k) sprintf('Sol %d', k), solQ, 'UniformOutput', false)]; ...
                  [v.id, arr, par, num2cell(ist.stand.id(X(solQ, :)'))]];
            if q == 1, nomeFoglio = 'Tutte le assegnazioni';
            else,      nomeFoglio = sprintf('Tutte le assegnazioni (%d)', q); end
            writecell(T5, fileUscita, 'Sheet', nomeFoglio);
            clear T5
        end
        if conPop
            writecell(T6, fileUscita, 'Sheet', 'Valutazioni pop. finale');
            writecell(T7, fileUscita, 'Sheet', 'Assegnazioni pop. finale');
        end
        if nFogliTutte > 1
            fprintf('\nLe assegnazioni delle %d soluzioni occupano %d fogli ''Tutte le assegnazioni''.\n', ...
                    nSol, nFogliTutte);
        end
        fprintf('Risultati salvati in %s\n', fileUscita);
    end

    if ~conGrafici, return; end

    cartella = fileparts(fileUscita);
    suffisso = info.scalo;
    if isempty(suffisso), [~, suffisso] = fileparts(fileUscita); end

    % --- grafico 1: numero di soluzioni non dominate nell'archivio ---------------
    st = ris.storia;  gen = (1:numel(st.archivio))';
    fig1 = figure('Name', ['Andamento di ' info.algoritmo]);
    plot(gen, st.archivio, 'LineWidth', 1.5); grid on;
    xlabel('generazione'); ylabel('soluzioni nell''archivio');
    title(['Soluzioni non dominate nell''archivio (' info.algoritmo ')']);
    salva_figura(fig1, fullfile(cartella, [prefisso 'fig_archivio_' suffisso '.png']));

    % --- grafico 2: frontiera in coordinate parallele --------------------------------
    % ogni linea e' una soluzione; ogni asse verticale un obiettivo riportato
    % in [0,1] (0 = vettore ideale, 1 = vettore anti-ideale; senza riferimenti:
    % migliore e peggiore valore trovato)
    fig2 = figure('Name', ['Approssimazione della frontiera di Pareto (' info.algoritmo ')']);
    plot(1:mdl.k, Fnorm', 'Color', [0.6 0.6 0.6]); hold on;
    plot(1:mdl.k, Fnorm(hComp, :), 'r', 'LineWidth', 2);
    set(gca, 'XTick', 1:mdl.k, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
    ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)'); grid on;
    title(['Soluzioni non dominate, ' info.algoritmo ' (in rosso il compromesso)']);
    salva_figura(fig2, fullfile(cartella, [prefisso 'fig_frontiera_' suffisso '.png']));

    % --- grafico 3: popolazione finale senza archivio, coordinate parallele -------
    % stessi assi e stessa normalizzazione del grafico 2, ma solo le soluzioni
    % ammissibili non dominate della popolazione all'ultima generazione
    if conPop
        fig3 = figure('Name', ['Popolazione finale senza archivio (' info.algoritmo ')']);
        plot(1:mdl.k, Fpnorm', 'Color', [0 0.45 0.74]); grid on;
        set(gca, 'XTick', 1:mdl.k, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
        ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)');
        title({['Popolazione finale senza archivio, ' info.algoritmo], ...
               sprintf('%d soluzioni ammissibili non dominate all''ultima generazione', nPop)});
        salva_figura(fig3, fullfile(cartella, [prefisso 'fig_popolazione_' suffisso '.png']));
    end
end

% =========================================================================
function T = info_esecuzione(info, nSol, nPop)
% Tabella a due colonne (campo, valore) per il foglio 'Info'. I campi
% mancanti in info vengono lasciati vuoti. nPop = soluzioni della
% popolazione finale senza archivio (0 = non disponibili: la riga e' omessa).
    campi = {'algoritmo',   'Algoritmo';
             'scalo',       'Scalo';
             'seme',        'Seme';
             'N',           'N (popolazione / sottoproblemi / problemi scalari)';
             'generazioni', 'Numero di generazioni';
             'valutazioni', 'Numero di valutazioni';
             'tempo',       'Tempo di calcolo (s)'};
    T = cell(size(campi, 1) + 4 + (nPop > 0), 2);
    T(1, :) = {'Campo', 'Valore'};
    for j = 1:size(campi, 1)
        T{j + 1, 1} = campi{j, 2};
        if isfield(info, campi{j, 1}) && ~isempty(info.(campi{j, 1}))
            T{j + 1, 2} = info.(campi{j, 1});
        else
            T{j + 1, 2} = '';
        end
    end
    j = size(campi, 1) + 1;
    T(j + 1, :) = {'Data e ora', datestr(now, 'yyyy-mm-dd HH:MM:SS')}; %#ok<TNOW1,DATST>
    T(j + 2, :) = {'Versione di MATLAB', version};
    T(j + 3, :) = {'Soluzioni nell''archivio', nSol};
    if nPop > 0
        T(j + 4, :) = {'Soluzioni della popolazione finale (senza archivio)', nPop};
    end
end

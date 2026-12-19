function fr = frontiere_scalarizzazioni(fileRis, opz)
% FRONTIERE_SCALARIZZAZIONI  Le tre frontiere A_ott, A_tol e A_all di una
%                            scalarizzazione, costruite da TUTTI i sottoproblemi.
%
%   fr = frontiere_scalarizzazioni(fileRis)
%   fr = frontiere_scalarizzazioni(fileRis, opz)
%
%   fileRis  file dei risultati di una scalarizzazione, come lo restituisce
%            file_risultati.m:  .../Risultati_<Metodo>_<Scalo>[_seme<k>].xlsx
%            (va bene anche se esistono solo i .mat). Si leggono, quando ci
%            sono:
%              <base>.mat            struct completa ris: dettaglio (una riga
%                                    per sottoproblema), Pq, tempoTotale;
%              <base>_soluzioni.mat  frontiera salvata (F, X), riferimenti
%                                    usati (rif), voli e stand;
%              <base>.xlsx           foglio 'Parametri' (se manca il .mat).
%   opz      struct facoltativa (campi mancanti = valori predefiniti):
%              tolRel     soglia sul gap relativo, in %             (5)
%              tolAbs     soglia sul gap assoluto                   (0.02)
%              tol        tolleranza dei confronti tra vettori      (1e-9)
%              rif        ideale e anti-ideale (rif.zid, rif.antiId, forma
%                         da minimizzare); se manca si usano quelli salvati
%                         nel _soluzioni.mat (gli stessi della frontiera
%                         salvata), altrimenti quelli del foglio dello
%                         scalo in dati/Vettori_ideale_antiideale_ASAP.xlsx
%              fileExcel  se non vuoto: file Excel in cui scrivere riepilogo,
%                         sottoproblemi e le tre frontiere con le assegnazioni
%
%   SOTTOPROBLEMI USATI. Solo quelli con una soluzione ammissibile
%   verificata: Stato diverso da "inammissibile", "nessuna soluzione" e
%   "non ammissibile", e f1..f7 finiti.
%
%   GAP ASSOLUTO del sottoproblema i:
%     0                                         se Stato(i) == "ottimo";
%     max(0, ValoreScalare(i) - LimiteInferiore(i))  se entrambi finiti;
%     NaN                                       se manca il limite.
%   Viene ricalcolato qui, quindi vale anche per i file prodotti prima che
%   costruisci_frontiera.m salvasse la colonna GapAssoluto.
%
%   I TRE INSIEMI (insieme_non_dominato applicato separatamente a ciascuno):
%     A_ott  sottoproblemi con Stato == "ottimo" (ottimi certificati da CPLEX,
%            cioe' entro le tolleranze gapRel/gapAbs di opzioni_cplex.m);
%     A_tol  sottoproblemi con  Stato == "ottimo"
%                            |  GapRelativo_perc <= tolRel
%                            |  gap assoluto <= tolAbs
%            (la clausola sul gap assoluto tiene le soluzioni quasi ideali,
%            con valore scalare vicino a 0, dove il gap relativo esplode);
%     A_all  tutti i sottoproblemi con soluzione ammissibile.
%   Gli insiemi NON si ottengono filtrando A_all: una soluzione dominata in
%   A_all puo' essere non dominata in A_ott, se chi la domina non e' un
%   ottimo certificato. Prima del filtro f6 viene riportata alla forma da
%   minimizzare (-f6).
%   Vettori obiettivo uguali (entro tol) nello stesso insieme: resta come
%   rappresentativo il sottoproblema "ottimo", poi quello con gap relativo
%   minore, poi quello con gap assoluto minore, poi quello con l'indice piu'
%   basso; la colonna Problemi elenca tutti i sottoproblemi del gruppo che
%   hanno trovato quel vettore.
%
%   ASSEGNAZIONI. Dai file prodotti con la versione attuale di
%   costruisci_frontiera.m (che salva Pq) si ha l'assegnazione di ogni
%   punto. Dai file precedenti (senza Pq) solo quella dei punti che sono
%   anche nella frontiera salvata (A_all); per gli altri la riga di X e'
%   di zeri e conAssegnazione e' false (nell'Excel: 'n.d.'). Gli indicatori
%   non ne risentono: usano solo i vettori obiettivo, presenti per tutti i
%   sottoproblemi.
%
%   USCITA fr (struct):
%     file, metodo, scalo, seme      file letto e dati ricavati dal nome
%     haPq                           true se il file contiene Pq
%     rif, opz                       riferimenti e opzioni usati
%     sottoproblemi  tabella, una riga per sottoproblema: parametri, Stato,
%                    ValoreScalare, LimiteInferiore, GapRelativo_perc,
%                    GapAssoluto, ..., f1..f7 (f6 con il segno naturale),
%                    Valido, Gruppo_ott, Gruppo_tol, Frontiera_ott,
%                    Frontiera_tol, Frontiera_all ("Sol k" se il vettore del
%                    sottoproblema e' il punto k della frontiera, "Dominata"
%                    se e' nel gruppo ma dominato, "-" se fuori dal gruppo)
%     conteggi       struct: problemi, ottimo, nonCertificato (compresi
%                    "B&B + LNS"), inammissibile, nessunaSoluzione,
%                    nonAmmissibile, senzaSoluzione (somma dei tre
%                    precedenti), validi, gruppoOtt, gruppoTol, tempo (s)
%     ott, tol, all  i tre insiemi, struct con campi:
%                      etichetta       'A_ott', 'A_5%', 'A_all'
%                      nSottoproblemi  sottoproblemi del gruppo (prima del filtro)
%                      F     (n x 7)   obiettivi da minimizzare (con -f6)
%                      Fnat  (n x 7)   obiettivi con il segno naturale
%                      Fn    (n x 7)   obiettivi normalizzati (0 = ideale, 1 = anti-ideale)
%                      X     (n x m)   assegnazioni (indici degli stand)
%                      conAssegnazione (n x 1) logico
%                      problema (n x 1)  sottoproblema rappresentativo
%                      problemi (n x 1)  string: sottoproblemi del gruppo con lo
%                                        stesso vettore obiettivo
%                      stato, gapRel, gapAbs (n x 1) del rappresentativo
%   Un insieme vuoto (es. A_ott di Chebyshev su Catania) ha F = zeros(0, 7):
%   main_indicatori_tutti.m gli assegna |A| = 0 e indicatori NaN.
%
%   Esempio:
%     fr = frontiere_scalarizzazioni('risultati/Risultati_EpsVincoli_Catania_seme1.xlsx', ...
%              struct('fileExcel', 'risultati/frontiere/Frontiere_EpsVincoli_Catania_seme1.xlsx'));

    %% opzioni ---------------------------------------------------------------
    if nargin < 2 || isempty(opz), opz = struct(); end
    if ~isfield(opz, 'tolRel')    || isempty(opz.tolRel),    opz.tolRel = 5;      end
    if ~isfield(opz, 'tolAbs')    || isempty(opz.tolAbs),    opz.tolAbs = 0.02;   end
    if ~isfield(opz, 'tol')       || isempty(opz.tol),       opz.tol = 1e-9;      end
    if ~isfield(opz, 'rif'),                                 opz.rif = [];        end
    if ~isfield(opz, 'fileExcel') || isempty(opz.fileExcel), opz.fileExcel = '';  end

    %% file e nome ---------------------------------------------------------------
    fileRis = char(fileRis);
    [cart, base] = fileparts(fileRis);
    base = regexprep(base, '_soluzioni$', '');
    fileX   = fullfile(cart, [base '.xlsx']);
    fileTot = fullfile(cart, [base '.mat']);
    fileSol = fullfile(cart, [base '_soluzioni.mat']);
    tok = regexp(base, '^Risultati_(.+)_([A-Za-z]+)_seme(\d+)$', 'tokens', 'once');
    if ~isempty(tok)
        metodo = tok{1};  scalo = tok{2};  seme = str2double(tok{3});
    else
        tok = regexp(base, '^Risultati_(.+)_([A-Za-z]+)$', 'tokens', 'once');
        if ~isempty(tok), metodo = tok{1};  scalo = tok{2}; else, metodo = base;  scalo = ''; end
        seme = NaN;
    end

    %% dati dei sottoproblemi: prima il .mat completo, poi il foglio 'Parametri'
    T = [];  Pq = [];  tempo = NaN;  Fs = [];  Xs = [];
    if exist(fileTot, 'file') == 2
        v = whos('-file', fileTot);  nomiTot = {v.name};
        if ismember('dettaglio', nomiTot)
            daLeggere = intersect({'dettaglio', 'Pq', 'tempoTotale', 'F', 'X'}, nomiTot);
            S = load(fileTot, daLeggere{:});
            T = S.dettaglio;
            if isfield(S, 'Pq'),          Pq = double(S.Pq);       end
            if isfield(S, 'tempoTotale'), tempo = S.tempoTotale;   end
            if isfield(S, 'F') && isfield(S, 'X'), Fs = S.F;  Xs = double(S.X); end
        end
    end
    if isempty(T)
        if exist(fileX, 'file') ~= 2
            error('frontiere_scalarizzazioni: non trovo %s ne'' %s (servono i dati dei sottoproblemi).', ...
                  fileTot, fileX);
        end
        T = readtable(fileX, 'Sheet', 'Parametri', 'TextType', 'string', ...
                      'VariableNamingRule', 'preserve');
        tempo = tempo_da_info(fileX);
    end

    %% frontiera salvata, riferimenti, voli e stand (_soluzioni.mat) ---------------
    rif = opz.rif;  standId = [];  voli = [];
    if exist(fileSol, 'file') == 2
        S = load(fileSol);
        if isfield(S, 'F') && isfield(S, 'X'), Fs = S.F;  Xs = double(S.X); end
        if isempty(rif) && isfield(S, 'rif') && ~isempty(S.rif), rif = S.rif; end
        if isfield(S, 'standId'), standId = S.standId; end
        if isfield(S, 'voli'),    voli = S.voli;       end
    end
    if isempty(rif)
        radice = fileparts(fileparts(mfilename('fullpath')));
        rif = carica_riferimenti(fullfile(radice, 'dati', 'Vettori_ideale_antiideale_ASAP.xlsx'), scalo);
        if isempty(rif)
            error('frontiere_scalarizzazioni: riferimenti di "%s" non trovati (serve il foglio dello scalo).', scalo);
        end
    end

    %% colonne dei sottoproblemi --------------------------------------------------
    nomiF = {'f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'f7'};
    nP = height(T);
    st = strtrim(string(T.Stato));
    st(ismissing(st)) = "";
    Fnat = double(T{:, nomiF});                     % f6 con il segno naturale
    val  = colonna(T, 'ValoreScalare');
    lim  = colonna(T, 'LimiteInferiore');
    gRel = colonna(T, 'GapRelativo_perc');

    isOtt = st == "ottimo";
    escluso = ismember(st, ["inammissibile", "nessuna soluzione", "non ammissibile"]);
    valido = ~escluso & st ~= "" & all(isfinite(Fnat), 2);

    gAbs = nan(nP, 1);                              % gap assoluto (definizione sopra)
    gAbs(isOtt) = 0;
    conLimite = ~isOtt & isfinite(val) & isfinite(lim);
    gAbs(conLimite) = max(0, val(conLimite) - lim(conLimite));
    gAbs(escluso) = NaN;

    inOtt = valido & isOtt;
    inTol = valido & (isOtt | (isfinite(gRel) & gRel <= opz.tolRel) ...
                            | (isfinite(gAbs) & gAbs <= opz.tolAbs));
    inAll = valido;

    F = Fnat;  F(:, 6) = -F(:, 6);                  % forma da minimizzare
    Fn = normalizza(F, rif.zid, rif.antiId);

    haPq = ~isempty(Pq) && size(Pq, 1) == nP;
    if haPq, m = size(Pq, 2); elseif ~isempty(Xs), m = size(Xs, 2); else, m = 0; end
    if ~haPq, Pq = []; end

    %% i tre insiemi -----------------------------------------------------------------
    D = struct('F', F, 'Fnat', Fnat, 'Fn', Fn, 'st', st, 'gRel', gRel, 'gAbs', gAbs, ...
               'isOtt', isOtt, 'Pq', Pq, 'haPq', haPq, 'Fs', Fs, 'Xs', Xs, 'm', m, 'tol', opz.tol);
    fr.file = fileRis;  fr.metodo = metodo;  fr.scalo = scalo;  fr.seme = seme;
    fr.haPq = haPq;  fr.rif = rif;  fr.opz = opz;
    fr.ott = costruisci_insieme(find(inOtt), D, 'A_ott');
    fr.tol = costruisci_insieme(find(inTol), D, sprintf('A_%g%%', opz.tolRel));
    fr.all = costruisci_insieme(find(inAll), D, 'A_all');

    %% conteggi e tabella dei sottoproblemi ----------------------------------------------
    nonCert = st == "non certificato" | st == "B&B + LNS";
    fr.conteggi = struct('problemi', nP, 'ottimo', nnz(isOtt), 'nonCertificato', nnz(nonCert), ...
                         'inammissibile', nnz(st == "inammissibile"), ...
                         'nessunaSoluzione', nnz(st == "nessuna soluzione"), ...
                         'nonAmmissibile', nnz(st == "non ammissibile"), ...
                         'senzaSoluzione', nnz(escluso), 'validi', nnz(valido), ...
                         'gruppoOtt', nnz(inOtt), 'gruppoTol', nnz(inTol), 'tempo', tempo);

    T2 = T;
    T2.Stato = st;
    if ismember('GapAssoluto', T2.Properties.VariableNames)
        T2.GapAssoluto = gAbs;
    else
        T2 = addvars(T2, gAbs, 'After', 'GapRelativo_perc', 'NewVariableNames', 'GapAssoluto');
    end
    T2.Valido        = valido;
    T2.Gruppo_ott    = inOtt;
    T2.Gruppo_tol    = inTol;
    T2.Frontiera_ott = etichette_frontiera(fr.ott, inOtt, F, opz.tol);
    T2.Frontiera_tol = etichette_frontiera(fr.tol, inTol, F, opz.tol);
    T2.Frontiera_all = etichette_frontiera(fr.all, inAll, F, opz.tol);
    fr.sottoproblemi = T2;

    %% Excel (facoltativo) ----------------------------------------------------------------
    if ~isempty(opz.fileExcel)
        scrivi_excel(fr, opz.fileExcel, standId, voli, Pq, valido);
    end
end

% =========================================================================
function A = costruisci_insieme(sel, D, etichetta)
% insieme non dominato dei sottoproblemi sel (indici), con rappresentativi e assegnazioni
    sel = sel(:);
    A.etichetta = etichetta;
    A.nSottoproblemi = numel(sel);
    % ordine di preferenza: ottimo, gap relativo, gap assoluto, indice
    gr = D.gRel(sel);  gr(~isfinite(gr)) = Inf;
    ga = D.gAbs(sel);  ga(~isfinite(ga)) = Inf;
    [~, o] = sortrows([double(~D.isOtt(sel)), gr, ga, sel]);
    sel = sel(o);
    % vettori obiettivo uguali (entro tol): resta il primo nell'ordine di preferenza
    n = numel(sel);  tieni = true(n, 1);
    for a = 1:n
        if ~tieni(a), continue; end
        uguali = all(abs(D.F(sel, :) - D.F(sel(a), :)) <= D.tol, 2);
        uguali(1:a) = false;
        tieni(uguali) = false;
    end
    rappr = sel(tieni);
    % filtro di non dominanza (sui soli rappresentativi, tutti distinti)
    [~, nd] = insieme_non_dominato(D.F(rappr, :), D.tol);
    rappr = rappr(nd);
    % righe ordinate come le frontiere salvate da costruisci_frontiera.m
    [~, o] = sortrows(D.F(rappr, :));
    rappr = rappr(o);

    k = numel(rappr);
    A.problema = rappr;
    A.F    = D.F(rappr, :);
    A.Fnat = D.Fnat(rappr, :);
    A.Fn   = D.Fn(rappr, :);
    A.stato  = D.st(rappr);
    A.gapRel = D.gRel(rappr);
    A.gapAbs = D.gAbs(rappr);
    A.problemi = strings(k, 1);
    A.X = zeros(k, D.m);
    A.conAssegnazione = false(k, 1);
    for t = 1:k
        uguali = sel(all(abs(D.F(sel, :) - A.F(t, :)) <= D.tol, 2));
        A.problemi(t) = strjoin(string(sort(uguali))', ", ");
        if D.haPq && any(D.Pq(rappr(t), :))
            A.X(t, :) = D.Pq(rappr(t), :);
            A.conAssegnazione(t) = true;
        elseif ~isempty(D.Fs) && D.m > 0
            h = find(all(abs(D.Fs - A.F(t, :)) <= D.tol, 2), 1);   % punto della frontiera salvata
            if ~isempty(h)
                A.X(t, :) = D.Xs(h, :);
                A.conAssegnazione(t) = true;
            end
        end
    end
end

function lab = etichette_frontiera(A, inGruppo, F, tol)
% "Sol k" se il vettore del sottoproblema e' il punto k dell'insieme A,
% "Dominata" se il sottoproblema e' nel gruppo ma il suo vettore e' dominato,
% "-" se il sottoproblema non e' nel gruppo
    lab = repmat("-", numel(inGruppo), 1);
    lab(inGruppo) = "Dominata";
    for t = 1:size(A.F, 1)
        uguali = inGruppo & all(abs(F - A.F(t, :)) <= tol, 2);
        lab(uguali) = sprintf("Sol %d", t);
    end
end

function x = colonna(T, nome)
% colonna numerica della tabella (NaN se manca)
    if ismember(nome, T.Properties.VariableNames)
        x = double(T.(nome));
    else
        x = nan(height(T), 1);
    end
    x = x(:);
end

function tempo = tempo_da_info(fileX)
% tempo di calcolo dal foglio 'Info' (NaN se non c'e')
    tempo = NaN;
    try
        I = readcell(fileX, 'Sheet', 'Info');
        for h = 1:size(I, 1)
            if ischar(I{h, 1}) && strcmp(I{h, 1}, 'Tempo di calcolo (s)') && isnumeric(I{h, 2})
                tempo = I{h, 2};
            end
        end
    catch
    end
end

function scrivi_excel(fr, fileExcel, standId, voli, Pq, valido)
% riepilogo, sottoproblemi e le tre frontiere (con assegnazioni) in un file Excel
    cartella = fileparts(fileExcel);
    if ~isempty(cartella) && ~exist(cartella, 'dir'), mkdir(cartella); end
    if exist(fileExcel, 'file') == 2, delete(fileExcel); end
    c = fr.conteggi;  o = fr.opz;
    insiemi = {fr.ott, fr.tol, fr.all};
    senzaAss = cellfun(@(A) nnz(~A.conAssegnazione), insiemi);
    if fr.haPq
        notaPq = 'si (file con Pq: assegnazione di ogni sottoproblema)';
    else
        notaPq = 'no (file precedente: assegnazioni solo per i punti della frontiera salvata)';
    end
    if isnan(fr.seme), testoSeme = '-'; else, testoSeme = fr.seme; end
    R = {'Campo', 'Valore';
         'File dei risultati', fr.file;
         'Metodo', fr.metodo;
         'Scalo', fr.scalo;
         'Seme', testoSeme;
         'Sottoproblemi', c.problemi;
         '  ottimo (certificato da CPLEX)', c.ottimo;
         '  non certificato (compresi "B&B + LNS")', c.nonCertificato;
         '  inammissibile', c.inammissibile;
         '  nessuna soluzione', c.nessunaSoluzione;
         '  non ammissibile (scartata dalla verifica)', c.nonAmmissibile;
         'Sottoproblemi senza soluzione (tre righe precedenti)', c.senzaSoluzione;
         'Sottoproblemi con soluzione ammissibile', c.validi;
         sprintf('Sottoproblemi nel gruppo di %s', fr.ott.etichetta), c.gruppoOtt;
         sprintf('Sottoproblemi nel gruppo di %s', fr.tol.etichetta), c.gruppoTol;
         sprintf('|%s| (punti non dominati)', fr.ott.etichetta), size(fr.ott.F, 1);
         sprintf('|%s| (punti non dominati)', fr.tol.etichetta), size(fr.tol.F, 1);
         sprintf('|%s| (punti non dominati)', fr.all.etichetta), size(fr.all.F, 1);
         'Tolleranza sul gap relativo (%)', o.tolRel;
         'Tolleranza sul gap assoluto', o.tolAbs;
         'Assegnazioni di tutti i sottoproblemi', notaPq;
         'Punti senza assegnazione (ott / tol / all)', sprintf('%d / %d / %d', senzaAss);
         'Tempo di calcolo (s)', c.tempo};
    writecell(R, fileExcel, 'Sheet', 'Riepilogo');

    % sottoproblemi (Inf, cioe' "nessuna soglia", -> cella vuota)
    T = fr.sottoproblemi;
    num = varfun(@isnumeric, T, 'OutputFormat', 'uniform');
    for nomeV = T.Properties.VariableNames(num)
        x = T.(nomeV{1});  x(isinf(x)) = NaN;  T.(nomeV{1}) = x;
    end
    writetable(T, fileExcel, 'Sheet', 'Sottoproblemi');

    % etichette dei voli
    m = 0;
    for q = 1:3, m = max(m, size(insiemi{q}.X, 2)); end
    if ~isempty(Pq), m = max(m, size(Pq, 2)); end
    [idV, arr, par] = etichette_voli(voli, m);

    nomi = {'f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'f7'};
    for q = 1:3
        A = insiemi{q};  k = size(A.F, 1);  et = A.etichetta;
        if k == 0
            writecell({sprintf('%s: nessuna soluzione (%d sottoproblemi nel gruppo)', et, A.nSottoproblemi)}, ...
                      fileExcel, 'Sheet', ['Frontiera ' et]);
            continue;
        end
        C1 = [[{'Soluzione'}, nomi, {'Problema', 'Problemi', 'Stato', 'GapRelativo_perc', 'GapAssoluto'}]; ...
              [num2cell((1:k)'), num2cell(A.Fnat), num2cell(A.problema), cellstr(A.problemi), ...
               cellstr(A.stato), num2cell(A.gapRel), num2cell(A.gapAbs)]];
        writecell(C1, fileExcel, 'Sheet', ['Frontiera ' et]);
        C2 = [[{'Soluzione'}, nomi]; [num2cell((1:k)'), num2cell(A.Fn)]];
        writecell(C2, fileExcel, 'Sheet', ['Normalizzata ' et]);
        if m > 0
            corpo = cell(m, k);
            for t = 1:k
                if A.conAssegnazione(t), corpo(:, t) = id_stand(standId, A.X(t, :));
                else,                    corpo(:, t) = {'n.d.'}; end
            end
            C3 = [[{'ID', 'Volo arrivo', 'Volo partenza'}, ...
                   arrayfun(@(t) sprintf('Sol %d', t), 1:k, 'UniformOutput', false)]; ...
                  [idV, arr, par, corpo]];
            writecell(C3, fileExcel, 'Sheet', ['Assegnazioni ' et]);
        end
    end

    % tutte le assegnazioni trovate dai sottoproblemi (solo file con Pq)
    if ~isempty(Pq)
        ii = find(valido & any(Pq ~= 0, 2));
        corpo = cell(m, numel(ii));
        for t = 1:numel(ii), corpo(:, t) = id_stand(standId, Pq(ii(t), :)); end
        C4 = [[{'ID', 'Volo arrivo', 'Volo partenza'}, ...
               arrayfun(@(i) sprintf('P %d', i), ii', 'UniformOutput', false)]; ...
              [idV, arr, par, corpo]];
        writecell(C4, fileExcel, 'Sheet', 'Assegnazioni sottoproblemi');
    end
end

function [idV, arr, par] = etichette_voli(voli, m)
% identificativi e voli di arrivo e partenza (indici se mancano i dati)
    if isstruct(voli) && isfield(voli, 'id') && numel(voli.id) == m
        idV = a_cella(voli.id);  arr = a_cella(voli.voloArr);  par = a_cella(voli.voloPar);
    else
        idV = num2cell((1:m)');  arr = repmat({''}, m, 1);  par = repmat({''}, m, 1);
    end
end

function c = id_stand(standId, x)
% colonna di celle con l'identificativo dello stand di ogni volo
    x = double(x(:));
    if isempty(standId), c = num2cell(x); return; end
    c = a_cella(standId(x));
end

function c = a_cella(v)
% vettore (numerico, string o cell) -> cell array colonna
    if iscell(v), c = v(:);
    elseif isstring(v), c = cellstr(v(:));
    else, c = num2cell(v(:)); end
end

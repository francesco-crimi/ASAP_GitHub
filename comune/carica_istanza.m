function ist = carica_istanza(fileExcel)
% CARICA_ISTANZA  Legge dal file Excel i dati di uno scalo.
%
%   ist = carica_istanza(fileExcel)
%
%   Fogli letti:
%     'Rotazioni'        una riga per ogni coppia di voli v
%     'Stand_Dettaglio'  una riga per ogni stand s
%     'Preferenze'       tabella pi(tipo di vettore, modalita' di imbarco)
%                        e tipo (FS / LC) di ogni compagnia
%
%   Le colonne sono cercate per NOME (non per posizione), perche' i tre
%   file hanno colonne in posizioni diverse.
%
%   Campi restituiti (m = n. coppie di voli, n = n. stand):
%     ist.voli   : id, haArr, haPar (logici: delta^A_v, delta^D_v),
%                  tA, tD (min da 00:00; NaN se il volo manca),
%                  w (apertura alare), sch, mv (minimo tecnico),
%                  bA, bD (tempi cuscinetto), compagnia, tipoVettore
%     ist.stand  : id, gruppo (etichetta), W, SCH, d, imbarco, tauIn,
%                  thetaOut, tst, twt, cfix, c30, ch, cl,
%                  adiacenti{s}, sovrapposti{s} (liste di ID di stand)
%     ist.prefTipi, ist.prefModi, ist.prefPi : tabella pi(a, b)
%
%   NOTA: le colonne calcolate da formule (w_v, m_v, costi, ...) vengono
%   lette come VALORI: il file deve essere stato salvato da Excel almeno
%   una volta dopo l'ultima modifica.

    R = readcell(fileExcel, 'Sheet', 'Rotazioni');
    S = readcell(fileExcel, 'Sheet', 'Stand_Dettaglio');
    P = readcell(fileExcel, 'Sheet', 'Preferenze');

    % ---------------------------------------------------------------------
    % 1) Coppie di voli (foglio 'Rotazioni')
    % ---------------------------------------------------------------------
    rh = trova_cella(R, 'Volo arrivo');          % riga delle intestazioni
    H  = R(rh, :);
    cID = colonna(H, 'ID');
    % righe dei dati: quelle il cui ID inizia con 'R' (R01, R002, ...)
    righe = [];
    for r = rh+1:size(R, 1)
        x = R{r, cID};
        if ischar(x) && ~isempty(x) && x(1) == 'R', righe(end+1) = r; end %#ok<AGROW>
    end
    m = numel(righe);

    v = struct();
    v.id        = R(righe, cID);
    v.haArr     = ~cellfun(@vuoto, R(righe, colonna(H, 'Volo arrivo')));
    v.haPar     = ~cellfun(@vuoto, R(righe, colonna(H, 'Volo partenza')));
    v.voloArr   = R(righe, colonna(H, 'Volo arrivo'));
    v.voloPar   = R(righe, colonna(H, 'Volo partenza'));
    v.tA        = cellfun(@in_minuti, R(righe, colonna(H, 't_A,v')));
    v.tD        = cellfun(@in_minuti, R(righe, colonna(H, 't_D,v')));
    v.w         = numeri(R(righe, colonna(H, 'Apertura alare w_v')));
    v.sch       = numeri(R(righe, colonna(H, 'Regime doganale')));
    v.mv        = numeri(R(righe, colonna(H, 'Minimo tecnico')));
    v.bA        = numeri(R(righe, colonna(H, 't_BA,v (min)')));
    v.bD        = numeri(R(righe, colonna(H, 't_BD,v (min)')));
    v.compagnia = R(righe, colonna(H, 'Compagnia'));

    if any(isnan([v.w; v.sch; v.mv; v.bA; v.bD]))
        error(['Nel foglio Rotazioni di %s mancano dei valori calcolati: ' ...
               'aprire il file in Excel e salvarlo.'], fileExcel);
    end
    if any(v.haArr & isnan(v.tA)) || any(v.haPar & isnan(v.tD))
        error('Orari t_A,v o t_D,v non leggibili in %s.', fileExcel);
    end

    % ---------------------------------------------------------------------
    % 2) Stand (foglio 'Stand_Dettaglio')
    % ---------------------------------------------------------------------
    rh = trova_cella(S, 'Stand ID');
    H  = S(rh, :);
    cS = colonna(H, 'Stand ID');
    righe = [];
    for r = rh+1:size(S, 1)
        x = S{r, cS};
        if isnumeric(x) && isscalar(x) && ~isnan(x), righe(end+1) = r; end %#ok<AGROW>
    end

    s = struct();
    s.id       = numeri(S(righe, cS));
    s.gruppo   = S(righe, colonna(H, 'Gruppo operativo'));
    s.W        = numeri(S(righe, colonna(H, 'Apertura alare max')));
    s.SCH      = numeri(S(righe, colonna(H, 'Dogana')));
    s.d        = numeri(S(righe, colonna(H, 'Distanza terminal')));
    s.imbarco  = strtrim(S(righe, colonna(H, 'Imbarco')));
    s.tauIn    = numeri(S(righe, colonna_contiene(H, '_in,s (min)')));
    s.thetaOut = numeri(S(righe, colonna_contiene(H, '_out,s (min)')));
    s.tst      = numeri(S(righe, colonna(H, 't_st,s')));
    s.twt      = numeri(S(righe, colonna(H, 't_wt,s')));
    s.cfix     = numeri(S(righe, colonna(H, 'c_fix,s')));
    s.c30      = numeri(S(righe, colonna(H, 'c_30m,s')));
    s.ch       = numeri(S(righe, colonna(H, 'c_h,s')));
    s.cl       = numeri(S(righe, colonna(H, 'c_l,s')));

    if any(isnan([s.W; s.SCH; s.tauIn; s.thetaOut; s.tst; s.twt; s.cfix; s.c30; s.ch; s.cl]))
        error(['Nel foglio Stand_Dettaglio di %s mancano dei valori calcolati: ' ...
               'aprire il file in Excel e salvarlo.'], fileExcel);
    end

    % Stand adiacenti A_adj(s): testo del tipo "302, 304"
    s.adiacenti = cellfun(@(t) lista_stand(t, s.id), ...
                          S(righe, colonna(H, 'Stand adiacenti')), 'UniformOutput', false);
    % Piazzole sovrapposte P(s): la colonna esiste solo per Roma
    cP = colonna(H, 'Piazzole sovrapposte', true);
    if cP > 0
        s.sovrapposti = cellfun(@(t) lista_stand(t, s.id), S(righe, cP), 'UniformOutput', false);
    else
        s.sovrapposti = repmat({[]}, numel(righe), 1);
    end

    % ---------------------------------------------------------------------
    % 3) Preferenze: tabella pi(a, b) e tipo di ogni compagnia
    % ---------------------------------------------------------------------
    [rt, ct] = trova_cella(P, 'Tipo di vettore');
    modi = {}; c = ct + 1;                       % intestazioni: AB, W, B
    while c <= size(P, 2) && ischar(P{rt, c}) && ~vuoto(P{rt, c})
        modi{end+1} = strtrim(P{rt, c}); c = c + 1; %#ok<AGROW>
    end
    tipi = {}; Pi = []; r = rt + 1;              % righe: FS, LC
    while r <= size(P, 1) && ischar(P{r, ct}) && ~vuoto(P{r, ct})
        tipi{end+1} = strtrim(P{r, ct}); %#ok<AGROW>
        Pi(end+1, :) = numeri(P(r, ct+1:ct+numel(modi)))'; %#ok<AGROW>
        r = r + 1;
    end
    ist.prefTipi = tipi;  ist.prefModi = modi;  ist.prefPi = Pi;

    % elenco "compagnia -> tipo" (due righe sotto l'intestazione 'Compagnia')
    [rc, cc] = trova_cella(P, 'Compagnia');
    nomi = {}; tipoDi = {}; r = rc + 2;
    while r <= size(P, 1) && ischar(P{r, cc}) && ~vuoto(P{r, cc})
        nomi{end+1} = strtrim(P{r, cc}); tipoDi{end+1} = strtrim(P{r, cc+1}); %#ok<AGROW>
        r = r + 1;
    end
    v.tipoVettore = cell(m, 1);
    for j = 1:m
        k = find(strcmp(nomi, strtrim(v.compagnia{j})), 1);
        if isempty(k)
            error('La compagnia "%s" non compare nel foglio Preferenze.', v.compagnia{j});
        end
        v.tipoVettore{j} = tipoDi{k};
    end

    ist.nome  = fileExcel;
    ist.voli  = v;
    ist.stand = s;
end

% =========================================================================
%  Funzioni di supporto per la lettura
% =========================================================================
function tf = vuoto(x)
% Vero se la cella e' vuota (readcell usa oggetti "missing" per le celle vuote).
    tf = isempty(x) || isa(x, 'missing') || ...
         (isnumeric(x) && isscalar(x) && isnan(x)) || ...
         (ischar(x) && all(isspace(x)));
end

function [r, c] = trova_cella(C, testo)
% Posizione della prima cella il cui contenuto e' esattamente "testo".
    for r = 1:size(C, 1)
        for c = 1:size(C, 2)
            if ischar(C{r, c}) && strcmp(strtrim(C{r, c}), testo), return; end
        end
    end
    error('Intestazione "%s" non trovata nel foglio.', testo);
end

function c = colonna(H, prefisso, facoltativa)
% Indice della prima colonna la cui intestazione inizia con "prefisso".
    c = 0;
    for j = 1:numel(H)
        if ischar(H{j}) && strncmp(strtrim(H{j}), prefisso, numel(prefisso))
            c = j; return;
        end
    end
    if nargin < 3 || ~facoltativa
        error('Colonna "%s" non trovata.', prefisso);
    end
end

function c = colonna_contiene(H, pezzo)
% Indice della prima colonna la cui intestazione contiene "pezzo".
    for c = 1:numel(H)
        if ischar(H{c}) && ~isempty(strfind(H{c}, pezzo)), return; end %#ok<STREMP>
    end
    error('Colonna contenente "%s" non trovata.', pezzo);
end

function x = numeri(C)
% Converte una colonna di celle in vettore numerico (NaN se non numerico).
    x = nan(numel(C), 1);
    for j = 1:numel(C)
        if isnumeric(C{j}) && isscalar(C{j}), x(j) = double(C{j}); end
    end
end

function t = in_minuti(x)
% Converte un orario in minuti a partire dalle 00:00.
% Excel memorizza gli orari come frazione di giorno; a seconda della
% versione di MATLAB, readcell li restituisce come numero, datetime,
% duration oppure testo "hh:mm".
    if vuoto(x)
        t = NaN;
    elseif isa(x, 'datetime')
        t = hour(x)*60 + minute(x);
    elseif isa(x, 'duration')
        t = round(minutes(x));
    elseif isnumeric(x)
        t = round(x * 1440);
    elseif ischar(x)
        p = sscanf(x, '%d:%d');
        t = p(1)*60 + p(2);
    else
        t = NaN;
    end
end

function L = lista_stand(testo, idEsistenti)
% Trasforma un testo come "302, 304" oppure "841-846" nell'elenco degli
% ID di stand corrispondenti (un intervallo indica tutti gli stand
% esistenti compresi tra i due estremi).
    L = [];
    if isnumeric(testo) && isscalar(testo) && ~isnan(testo), L = testo; return; end
    if ~ischar(testo), return; end
    pezzi = strsplit(testo, ',');
    for j = 1:numel(pezzi)
        num = str2double(regexp(pezzi{j}, '\d+', 'match'));
        if numel(num) == 1
            L(end+1) = num; %#ok<AGROW>
        elseif numel(num) == 2
            L = [L, idEsistenti(idEsistenti >= num(1) & idEsistenti <= num(2))']; %#ok<AGROW>
        end
    end
    L = intersect(L, idEsistenti');      % solo stand realmente presenti
end

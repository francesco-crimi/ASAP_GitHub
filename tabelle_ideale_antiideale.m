%% ========================================================================
%  TABELLE_IDEALE_ANTIIDEALE
%  Tabelle LaTeX dei vettori ideale e anti-ideale, una per foglio del file
%  dati/Vettori_ideale_antiideale_ASAP.xlsx (Trapani, Catania, Roma).
%
%  Di ogni foglio si riportano (in ogni riga i due valori con le stesse
%  cifre decimali, le minime necessarie, al piu' maxDecimali): obiettivo, vettore ideale e suo esito,
%  vettore anti-ideale e suo esito e, se mostraTempi = true, i tempi di
%  calcolo. I valori limite scritti negli esiti ("approssimato (limite ...)")
%  vengono ignorati: l'esito diventa solo "ottimo" o "approssimato".
%  f6 compare con il suo segno naturale (da massimizzare), come nel file.
%
%  PRODUCE  risultati/Tabelle_ideale_antiideale.tex  (servono booktabs e
%           graphicx), con le etichette tab:rif_<scalo>. Il file Excel non
%           viene modificato.
% =========================================================================
clear; clc;
radice = fileparts(mfilename('fullpath'));                  % cartella principale
fileExcel = fullfile(radice, 'dati', 'Vettori_ideale_antiideale_ASAP.xlsx');
fileTex   = fullfile(radice, 'risultati', 'Tabelle_ideale_antiideale.tex');

%% 1) Scelte -------------------------------------------------------------------------
fogli      = {};            % {} = tutti i fogli del file, nell'ordine del file
mostraTempi = false;         % true = colonne con i tempi di calcolo (s)
maxDecimali = 3;            % cifre decimali massime dei valori dei vettori

%% 2) Lettura e scrittura --------------------------------------------------------------
if ~exist(fileExcel, 'file'), error('File non trovato: %s', fileExcel); end
if isempty(fogli), fogli = sheetnames(fileExcel); end
fogli = cellstr(fogli);
cartOut = fileparts(fileTex);
if ~exist(cartOut, 'dir'), mkdir(cartOut); end
fid = fopen(fileTex, 'w');
if fid < 0, error('Impossibile scrivere %s', fileTex); end
fprintf(fid, '%% Tabelle prodotte da tabelle_ideale_antiideale.m da %s\n\n', ...
        strrep(fileExcel, '\', '/'));

for f = 1:numel(fogli)
    scalo = fogli{f};
    C = readcell(fileExcel, 'Sheet', scalo);
    % colonne cercate per nome nella prima riga
    intest = C(1, :);
    cOb  = colonna(intest, 'Obiettivo');
    cId  = colonna(intest, 'Vettore ideale');
    cEId = colonna(intest, 'Esito ideale');
    cAi  = colonna(intest, 'Vettore anti-ideale');
    cEAi = colonna(intest, 'Esito anti-ideale');
    cTId = colonna(intest, 'Tempo ideale (s)');
    cTAi = colonna(intest, 'Tempo anti-ideale (s)');
    tempi = mostraTempi && cTId > 0 && cTAi > 0;

    % righe degli obiettivi ('f1 ...', ..., 'f7 ...')
    righe = {};  costanti = {};
    for r = 2:size(C, 1)
        et = C{r, cOb};
        if ~(ischar(et) || isstring(et)), continue; end
        tok = regexp(char(et), '^\s*f(\d)\s*-?\s*(.*)$', 'tokens', 'once');
        if isempty(tok), continue; end
        nome = regexprep(tok{2}, '\s*\(da massimizzare\)', '');
        zid = C{r, cId};  zai = C{r, cAi};
        dec = max(decimali(zid, maxDecimali), decimali(zai, maxDecimali));   % stesse cifre nella riga
        riga = sprintf('$f_{%s}$ %s & %s & %s & %s & %s', tok{1}, nome, ...
                       numero(zid, dec, true), esito(C{r, cEId}), ...
                       numero(zai, dec, true), esito(C{r, cEAi}));
        if tempi
            riga = sprintf('%s & %s & %s', riga, numero(C{r, cTId}, 1, true), numero(C{r, cTAi}, 1, true));
        end
        righe{end + 1} = [riga ' \\']; %#ok<SAGROW>
        if isnumeric(zid) && isnumeric(zai) && zid == zai
            costanti{end + 1} = sprintf('$f_{%s}$', tok{1}); %#ok<SAGROW>
        end
    end
    if isempty(righe), warning('Foglio %s: nessun obiettivo trovato.', scalo); continue; end

    % didascalia
    didascalia = sprintf(['Vettore ideale e vettore anti-ideale di %s ($f_6$, che si massimizza, ' ...
                          'compare con il suo segno: l''ideale \\`e il massimo)'], scalo);
    if tempi, didascalia = [didascalia ', con i tempi di calcolo in secondi']; end
    didascalia = [didascalia '.'];
    if ~isempty(costanti)
        if numel(costanti) == 1
            didascalia = sprintf('%s %s \\`e costante sulla regione ammissibile.', didascalia, costanti{1});
        else
            didascalia = sprintf('%s %s sono costanti sulla regione ammissibile.', didascalia, ...
                                 strjoin(costanti, ', '));
        end
    end

    % tabella
    fprintf(fid, '\\begin{table}[htbp]\n\\centering\n\\small\\setlength{\\tabcolsep}{4pt}\n');
    fprintf(fid, '\\caption{%s}\\label{tab:rif_%s}\n', didascalia, lower(scalo));
    fprintf(fid, '\\renewcommand{\\arraystretch}{1.2}\n');
    fprintf(fid, '\\resizebox{\\ifdim\\width>\\textwidth\\textwidth\\else\\width\\fi}{!}{%%\n');
    if tempi
        fprintf(fid, '\\begin{tabular}{lrlrlrr}\n\\toprule\n');
        fprintf(fid, ['Obiettivo & $z^{id}_r$ & esito & $z^{aid}_r$ & esito & ' ...
                      'tempo $z^{id}_r$ & tempo $z^{aid}_r$ \\\\\n']);
    else
        fprintf(fid, '\\begin{tabular}{lrlrl}\n\\toprule\n');
        fprintf(fid, 'Obiettivo & $z^{id}_r$ & esito & $z^{aid}_r$ & esito \\\\\n');
    end
    fprintf(fid, '\\midrule\n');
    fprintf(fid, '%s\n', righe{:});
    fprintf(fid, '\\bottomrule\n\\end{tabular}%%\n}\n\\end{table}\n\n');
    fprintf('Foglio %s: %d obiettivi\n', scalo, numel(righe));
end
fclose(fid);
fprintf('Tabelle scritte in %s\n', fileTex);

%% =========================================================================================
%  Funzioni locali
%  =========================================================================================
function c = colonna(intest, nome)
% Indice della colonna con l'intestazione nome (0 se manca).
    c = 0;
    for j = 1:numel(intest)
        v = intest{j};
        if (ischar(v) || isstring(v)) && strcmpi(strtrim(char(v)), nome), c = j; return; end
    end
end

function s = esito(v)
% "approssimato (limite 10936,1)" -> "approssimato": il valore limite viene ignorato.
    if ~(ischar(v) || isstring(v)), s = '--'; return; end
    s = strtrim(regexprep(char(v), '\(.*$', ''));
    if isempty(s), s = '--'; end
end

function s = numero(x, maxDec, fisso)
% Numero con la virgola decimale e lo spazio sottile per le migliaia.
% Senza "fisso": le cifre decimali strettamente necessarie, al piu' maxDec.
% Con fisso = true: sempre maxDec cifre decimali.
    if nargin < 3, fisso = false; end
    if ~isnumeric(x) || isempty(x) || ~isfinite(x), s = '--'; return; end
    if fisso, dec = maxDec; else, dec = decimali(x, maxDec); end
    x = round(x, dec);
    if x == 0, x = 0; end                       % evita -0
    t = sprintf('%.*f', dec, abs(x));
    parti = strsplit(t, '.');
    intera = parti{1};
    k = numel(intera) - 3;
    while k > 0
        intera = [intera(1:k) '\,' intera(k+1:end)];
        k = k - 3;
    end
    s = intera;
    if numel(parti) > 1, s = [s ',' parti{2}]; end
    if x < 0, s = ['$-$' s]; end
end

function dec = decimali(x, maxDec)
% Numero di cifre decimali strettamente necessarie per scrivere x (al piu' maxDec).
    dec = 0;
    if ~isnumeric(x) || isempty(x) || ~isfinite(x), return; end
    while dec < maxDec && abs(round(x, dec) - x) > 1e-9 * max(1, abs(x)), dec = dec + 1; end
end

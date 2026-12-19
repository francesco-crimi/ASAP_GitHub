
%% ========================================================================
%  ESEGUI_RIFERIMENTI_E_SEMI
%  1) Vettore ideale e anti-ideale dello scalo con calcola_riferimenti.m
%     (per ogni f_r, min e max: branch and bound di CPLEX + ricerca a grande
%     vicinato con CPLEX), scritti nel foglio dello scalo di
%     dati/Vettori_ideale_antiideale_ASAP.xlsx.
%  2) Esecuzione dei semi in parallelo (esegui_semi_parallelo.m) con gli
%     algoritmi scelti, nell'ordine scelto, sullo stesso scalo.
%\
%  All'avvio il programma chiede tutte le scelte (scalo, algoritmi e
%  ordine, semi, ...), le controlla e poi lavora da solo fino alla fine.
%  Va messo nella cartella principale (accanto a esegui_semi_parallelo.m),
%  insieme a calcola_riferimenti.m.
%
%  RISULTATI VECCHI. esegui_semi_parallelo salta i semi i cui file sono gia'
%  in risultati/. Se i riferimenti vengono ricalcolati, quei file sono
%  normalizzati con i riferimenti vecchi: il programma propone di spostarli
%  (non cancellarli) in risultati/precedenti/<data e ora>/.
% =========================================================================
clc;
radice = fileparts(mfilename('fullpath'));
addpath(radice, fullfile(radice, 'comune'));
fileRif = fullfile(radice, 'dati', 'Vettori_ideale_antiideale_ASAP.xlsx');
cartRis = fullfile(radice, 'risultati');
nomiAlg = {'NSGA2', 'MOEAD', 'SMSEMOA'};

%% Scelte --------------------------------------------------------------------------
fprintf('=== Riferimenti con CPLEX + semi in parallelo ===\n\n');
% scalo
while true
    s = strtrim(input('Scalo (Trapani / Catania / Roma): ', 's'));
    if any(strcmpi(s, {'Trapani', 'Catania', 'Roma'})), break; end
    fprintf('  scalo non riconosciuto.\n');
end
scalo = [upper(s(1)) lower(s(2:end))];
% algoritmi e ordine
while true
    s = upper(strtrim(input('Algoritmi in ordine di esecuzione, separati da spazi (NSGA2 MOEAD SMSEMOA): ', 's')));
    algoritmi = strsplit(strrep(strrep(s, ',', ' '), '-', ''));
    algoritmi = algoritmi(~cellfun(@isempty, algoritmi));
    if ~isempty(algoritmi) && all(ismember(algoritmi, nomiAlg)) && numel(unique(algoritmi)) == numel(algoritmi)
        break;
    end
    fprintf('  scrivere da 1 a 3 nomi fra NSGA2, MOEAD, SMSEMOA, senza ripetizioni.\n');
end
% semi
while true
    s = strtrim(input('Semi (es. 1:30): ', 's'));
    try, semi = eval(s); catch, semi = []; end
    if isnumeric(semi) && ~isempty(semi) && all(semi(:) >= 1) && all(semi(:) == round(semi(:))) ...
            && numel(unique(semi)) == numel(semi)
        semi = semi(:)';  break;
    end
    fprintf('  inserire interi positivi distinti, es. 1:30 oppure [1 2 5].\n');
end
% riferimenti
rispRif = lower(strtrim(input('Ricalcolare ideale e anti-ideale con CPLEX? (s/n) [s]: ', 's')));
calcolaRif = isempty(rispRif) || rispRif(1) == 's';
opzRif = struct('tempoBB', 200, 'tempoLNS', 300);          % secondi per ciascuno dei 12 problemi f1..f6
if calcolaRif
    s = strtrim(input('Secondi di B&B e di ricerca locale per f1..f6 [200 300]: ', 's'));
    if ~isempty(s)
        v = str2num(s); %#ok<ST2NM>
        if numel(v) == 2 && all(v >= 0), opzRif.tempoBB = v(1);  opzRif.tempoLNS = v(2);
        else, fprintf('  valori non validi: si usano 200 e 300.\n'); end
    end
    opzRif.tempoBBf7  = opzRif.tempoBB  + 100;             % +100 s di B&B per min e max di f7
    opzRif.tempoLNSf7 = opzRif.tempoLNS + 300;             % +300 s di ricerca locale per min e max di f7
end
% risultati gia' presenti per questo scalo e questi algoritmi
vecchi = {};
for a = 1:numel(algoritmi)
    el = dir(fullfile(cartRis, sprintf('Risultati_%s_%s_seme*', algoritmi{a}, scalo)));
    for i = 1:numel(el), vecchi{end + 1} = fullfile(el(i).folder, el(i).name); end   %#ok<SAGROW>
end
sposta = false;
if ~isempty(vecchi)
    fprintf('\nIn risultati/ ci sono gia'' %d file di %s per questi algoritmi:\n', numel(vecchi), scalo);
    fprintf('i semi corrispondenti verrebbero SALTATI da esegui_semi_parallelo.\n');
    r = lower(strtrim(input('Spostarli in risultati/precedenti/ per rifarli da capo? (s/n) [s]: ', 's')));
    sposta = isempty(r) || r(1) == 's';
end

% riepilogo
fprintf('\n--- Riepilogo ---\nScalo: %s\nAlgoritmi (in ordine): %s\nSemi: %s (%d)\n', ...
        scalo, strjoin(algoritmi, ' -> '), mat2str(semi), numel(semi));
if calcolaRif
    oreRif = (12 * (opzRif.tempoBB + opzRif.tempoLNS) + 2 * (opzRif.tempoBBf7 + opzRif.tempoLNSf7)) / 3600;
    fprintf('Riferimenti: ricalcolati (B&B %d s + LNS %d s per f1..f6; B&B %d s + LNS %d s per f7, circa %.1f ore)\n', ...
            opzRif.tempoBB, opzRif.tempoLNS, opzRif.tempoBBf7, opzRif.tempoLNSf7, oreRif);
else
    fprintf('Riferimenti: quelli gia'' presenti nel file\n');
end
fprintf('File vecchi: %s\n', ternario(isempty(vecchi), 'nessuno', ternario(sposta, 'spostati', 'lasciati (semi saltati)')));
r = lower(strtrim(input('Avviare? (s/n) [s]: ', 's')));
if ~(isempty(r) || r(1) == 's'), fprintf('Annullato.\n'); return; end

%% Esecuzione ----------------------------------------------------------------------
tTot = tic;
fprintf('\nINIZIO %s\n', datestr(now));
if sposta
    cartPrec = fullfile(cartRis, 'precedenti', datestr(now, 'yyyymmdd_HHMMSS'));
    mkdir(cartPrec);
    for i = 1:numel(vecchi), movefile(vecchi{i}, cartPrec); end
    fprintf('%d file spostati in %s\n', numel(vecchi), cartPrec);
end

% 1) riferimenti
if calcolaRif
    risRif = calcola_riferimenti(scalo, opzRif);
end

% controllo: il foglio dello scalo deve essere completo prima dei semi
try
    rif = carica_riferimenti(fileRif, scalo);   % si ferma con un errore se mancano valori
catch e
    rif = [];  fprintf('\n%s\n', e.message);
end
if isempty(rif) || any(rif.antiId < rif.zid)
    fprintf('\nFoglio %s del file dei riferimenti INCOMPLETO o non valido: semi NON avviati.\n', scalo);
    fprintf('FINE %s\n', datestr(now));
    return;
end
fprintf('\nRiferimenti di %s (forma da minimizzare, f6 con il segno cambiato):\n', scalo);
fprintf('  ideale      %s\n  anti-ideale %s\n', mat2str(rif.zid, 6), mat2str(rif.antiId, 6));

% 2) semi in parallelo (stesso scalo per tutti gli algoritmi)
pctconfig('hostname', '127.0.0.1');        % il pool parte anche senza rete (Wi-Fi spento)
esegui_semi_parallelo(scalo, semi, [], algoritmi);
fprintf('\nFINE %s (%.1f ore)\n', datestr(now), toc(tTot) / 3600);

%% ---------------------------------------------------------------------------------
function s = ternario(c, a, b)
    if c, s = a; else, s = b; end
end
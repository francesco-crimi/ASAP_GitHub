%% ========================================================================
%  CONTROLLA_CODICE
%  Controlli statici sulla cartella principale (non esegue gli algoritmi):
%    1) Code Analyzer di MATLAB (checkcode) su tutti i file .m, con il
%       conteggio dei messaggi di ciascun file;
%    2) nessun file .m deve comparire in due cartelle diverse (altrimenti
%       MATLAB userebbe quello che trova per primo nel percorso).
%  Si esegue dalla cartella principale (o da qualunque cartella: i percorsi
%  sono calcolati a partire da questo file).
% =========================================================================
clear; clc;
radice = fileparts(mfilename('fullpath'));
L = dir(fullfile(radice, '**', '*.m'));

%% 1) Code Analyzer -----------------------------------------------------------
fprintf('%-45s %s\n', 'File', 'messaggi del Code Analyzer');
totale = 0;
for j = 1:numel(L)
    file = fullfile(L(j).folder, L(j).name);
    msg = checkcode(file);
    relativo = strrep(file, [radice filesep], '');
    fprintf('%-45s %d\n', relativo, numel(msg));
    for h = 1:numel(msg)
        fprintf('      riga %4d: %s\n', msg(h).line, msg(h).message);
    end
    totale = totale + numel(msg);
end
fprintf('\nMessaggi in totale: %d\n', totale);

%% 2) Nomi ripetuti in cartelle diverse --------------------------------------------
[nomi, ~, quale] = unique({L.name});
ripetuti = nomi(accumarray(quale(:), 1) > 1);
if isempty(ripetuti)
    fprintf('Nessun file .m ripetuto in due cartelle.\n');
else
    fprintf('File ripetuti in piu'' cartelle: %s\n', strjoin(ripetuti, ', '));
end

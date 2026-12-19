function [file, semi] = file_risultati(cartella, metodo, scalo)
% FILE_RISULTATI  File dei risultati di un metodo su uno scalo.
%
%   [file, semi] = file_risultati(cartella, metodo, scalo)
%
%   Cerca in "cartella" i file Risultati_<metodo>_<scalo>_seme<k>.xlsx
%   (e gli eventuali _soluzioni.mat privi del corrispondente .xlsx) e li
%   restituisce ordinati per seme; se non ce ne sono, cerca il file unico
%   Risultati_<metodo>_<scalo>.xlsx (o _soluzioni.mat) con seme NaN.
%
%   file   cell array dei percorsi .xlsx (leggi_frontiera.m legge comunque
%          il _soluzioni.mat quando presente e aggiornato)
%   semi   vettore dei semi

mappa = containers.Map('KeyType', 'double', 'ValueType', 'char');
L = dir(fullfile(cartella, sprintf('Risultati_%s_%s_seme*.xlsx', metodo, scalo)));
for h = 1:numel(L)
    if strncmp(L(h).name, '~$', 2), continue; end
    tok = regexp(L(h).name, '_seme(\d+)\.xlsx$', 'tokens', 'once');
    if isempty(tok), continue; end
    s = str2double(tok{1});
    mappa(s) = fullfile(cartella, L(h).name);
end
Lm = dir(fullfile(cartella, sprintf('Risultati_%s_%s_seme*_soluzioni.mat', metodo, scalo)));
for h = 1:numel(Lm)
    tok = regexp(Lm(h).name, '_seme(\d+)_soluzioni\.mat$', 'tokens', 'once');
    if isempty(tok), continue; end
    s = str2double(tok{1});
    if ~isKey(mappa, s)
        % percorso .xlsx corrispondente: leggi_frontiera carica il _soluzioni.mat
        mappa(s) = fullfile(cartella, sprintf('Risultati_%s_%s_seme%d.xlsx', metodo, scalo, s));
    end
end

if mappa.Count > 0
    semi = sort(cell2mat(mappa.keys));
    file = arrayfun(@(s) mappa(s), semi, 'UniformOutput', false);
    return;
end

file = {};  semi = [];
unico    = fullfile(cartella, sprintf('Risultati_%s_%s.xlsx', metodo, scalo));
unicoMat = fullfile(cartella, sprintf('Risultati_%s_%s_soluzioni.mat', metodo, scalo));
if exist(unico, 'file') == 2 || exist(unicoMat, 'file') == 2
    file = {unico};  semi = NaN;
end
end
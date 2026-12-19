function rif = carica_riferimenti(fileExcel, scalo)

% CARICA_RIFERIMENTI  Vettore ideale e vettore anti-ideale di uno scalo.
%
%   rif = carica_riferimenti(fileExcel, scalo)
%
%   Legge dal file Excel (es. 'Vettori_ideale_antiideale_ASAP.xlsx'), foglio con
%   il nome dello scalo, le colonne 'Vettore ideale' e 'Vettore anti-ideale'.
%   Le righe sono riconosciute dal nome dell'obiettivo ('f1 ...', ..., 'f7 ...').
%
%   Nel file f6 (preferenze) compare con il suo segno naturale: nel vettore
%   ideale c'e' il suo massimo, nel vettore anti-ideale il suo minimo. Nel codice
%   invece tutti gli obiettivi si minimizzano e si usa -f6, quindi:
%       rif.zid(6) = -(ideale di f6),   rif.antiId(6) = -(anti-ideale di f6).
%
%   rif.zid, rif.antiId   vettori 1 x 7 nella forma "da minimizzare"
%                         (f1, ..., f5, -f6, f7)
%   rif = [] se il file o il foglio non esistono.

    rif = [];
    if ~exist(fileExcel, 'file'), return; end
    try
        C = readcell(fileExcel, 'Sheet', scalo);
    catch
        return;                                     % foglio assente
    end

    % colonne cercate per nome nella riga delle intestazioni
    [rh, cId] = trova(C, 'Vettore ideale');
    [~,  cAi] = trova(C, 'Vettore anti-ideale');
    zid = nan(1, 7);  antiId = nan(1, 7);
    for r = rh+1:size(C, 1)
        etichetta = C{r, 1};
        if ~(ischar(etichetta) || isstring(etichetta)), continue; end
        tok = regexp(char(etichetta), '^\s*f(\d)', 'tokens', 'once');
        if isempty(tok), continue; end
        k = str2double(tok{1});
        if k >= 1 && k <= 7 && isnumeric(C{r, cId}) && isnumeric(C{r, cAi})
            zid(k) = C{r, cId};  antiId(k) = C{r, cAi};
        end
    end
    if any(isnan([zid antiId]))
        error('%s, foglio %s: valori di ideale/anti-ideale mancanti.', fileExcel, scalo);
    end
    zid(6) = -zid(6);  antiId(6) = -antiId(6);      % forma "da minimizzare"
    if any(zid > antiId)
        error('%s, foglio %s: ideale peggiore dell''anti-ideale per qualche obiettivo.', fileExcel, scalo);
    end
    rif.zid = zid;  rif.antiId = antiId;
end

function [r, c] = trova(C, testo)
% Posizione della prima cella il cui contenuto e' esattamente "testo".
    for r = 1:size(C, 1)
        for c = 1:size(C, 2)
            x = C{r, c};
            if (ischar(x) || isstring(x)) && strcmp(strtrim(char(x)), testo), return; end
        end
    end
    error('Intestazione "%s" non trovata.', testo);
end

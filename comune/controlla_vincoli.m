function controlla_vincoli(ist, ris)
% CONTROLLA_VINCOLI  Controllo indipendente dei vincoli su tutte le soluzioni trovate.
%
%   controlla_vincoli(ist, ris)
%
%   ist    istanza (carica_istanza.m)
%   ris.X  soluzioni, una per riga
%
%   Ogni soluzione viene ricontrollata vincolo per vincolo con cicli
%   espliciti (verifica_ammissibilita.m, senza le matrici usate dagli
%   algoritmi). 
%   Alla prima soluzione non ammissibile si ferma con un errore.

    nSol = size(ris.X, 1);
    
    for h = 1:nSol
        [ok, msg] = verifica_ammissibilita(ist, ris.X(h, :));
        if ~ok
            error('Soluzione %d non ammissibile: %s', h, msg); 
        end
    end
    fprintf('Controllo dei vincoli superato da tutte le %d soluzioni trovate.\n\n', nSol);
end

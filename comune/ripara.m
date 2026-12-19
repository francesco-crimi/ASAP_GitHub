function [p, viol] = ripara(mdl, p, maxPassi)

% RIPARA  Elimina le violazioni dei vincoli con una ricerca "min-conflicts".
%
%   [p, viol] = ripara(mdl, p, maxPassi)
%
%   Dopo ricombinazione e mutazione un discendente puo' violare i vincoli
%   di non sovrapposizione o di rullaggio. La riparazione ripete questi passi:
%     1) sceglie a caso un volo coinvolto in almeno un conflitto;
%     2) per ogni stand compatibile conta i conflitti che il volo avrebbe;
%     3) sposta il volo sullo stand con meno conflitti (a parita', a caso).
%   Si arresta quando non ci sono piu' conflitti oppure dopo maxPassi passi.
%
%   viol = numero di coppie di voli ancora in conflitto (0 = ammissibile).

    C = conflitti_e_interferenze(mdl, p);       % matrice m x m dei conflitti
    for passo = 1:maxPassi
        inConflitto = find(any(C, 2));
        if isempty(inConflitto), break; end

        v = inConflitto(randi(numel(inConflitto)));
        [K, cand] = conflitti_candidati(mdl, p, v);
        nConf = sum(K, 2);
        buoni = find(nConf == min(nConf));
        j     = buoni(randi(numel(buoni)));

        p(v)    = cand(j);                      % spostamento del volo v
        C(v, :) = K(j, :);                      % aggiornamento dei conflitti di v
        C(:, v) = K(j, :)';              %nuova riga e colonna v di C
    end
    viol = nnz(C) / 2;
end

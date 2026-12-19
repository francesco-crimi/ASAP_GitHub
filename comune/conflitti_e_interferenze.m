function [C, f7] = conflitti_e_interferenze(mdl, p)

% CONFLITTI_E_INTERFERENZE  Analizza tutte le coppie di voli di una soluzione.
%
%   [C, f7] = conflitti_e_interferenze(mdl, p)
%
%   p   vettore 1 x m: p(v) = stand assegnato alla coppia di voli v
%   C   matrice logica m x m: C(v,u) = vero se v e u violano un vincolo
%       - non sovrapposizione sullo stesso stand,
%       - non sovrapposizione su piazzole sovrapposte (insieme P),
%       - rullaggio tra stand adiacenti
%
%   f7  valore della funzione obiettivo f7 (minuti di manovra contemporanea
%       tra voli assegnati a stand distinti dello stesso gruppo operativo)
%
%   Tutto e' calcolato in forma matriciale: l'elemento (v,u) di ogni
%   matrice m x m riguarda la coppia di voli (v,u).

    m   = mdl.m;
    p   = p(:);
    idx = (1:m)' + (p - 1) * m;         % indice lineare di (v, p(v)) nelle matrici m x n

    % --- Vincolo di non sovrapposizione -----------------------------------
    % I_{v,p(v)} e I_{u,p(u)} (intervalli chiusi) si intersecano se e solo se
    %     t^in_v <= t^out_u   e   t^in_u <= t^out_v
    tin  = mdl.TIN(idx);   
    tout = mdl.TOUT(idx);
    sovrTempo = (tin <= tout') & (tin' <= tout);
    % ... e conta solo se i due stand coincidono o sono piazzole sovrapposte
    C = mdl.SO(p, p) & sovrTempo;

    % --- Finestre di manovra ----------------------------------------------
    % Per ogni volo: colonna 1 = M^in, colonna 2 = M^out
    inizio = [mdl.MinS(idx), mdl.MoutS];
    fine   = [mdl.MinE,      mdl.MoutE(idx)];

    % omega serve solo per f7: se la funzione e' chiamata con una sola
    % uscita (da ripara.m, che usa solo C) non viene calcolata
    conF7 = (nargout > 1);
    manContemporanea = false(m);    
    % matrice m di falsi (non si interseca nessuno)
    if conF7
        omega = zeros(m); 
    end     % misura dell'intersezione (minuti)
    for a = 1:2
        for b = 1:2
            % lunghezza di M^a_v intersecato M^b_u (negativa se disgiunti)
            L = min(fine(:, a), fine(:, b)') - max(inizio(:, a), inizio(:, b)');
            manContemporanea = manContemporanea | (L >= 0);
            if conF7
                omega = omega + max(0, L); 
            end
        end
    end

    % --- Vincolo di rullaggio tra stand adiacenti ---------------------------
    C = C | (mdl.ADJ(p, p) & manContemporanea);
    C(1:m+1:end) = false;               % un volo non e' in conflitto con se stesso

    % --- Obiettivo f7 -------------------------------------------------------
    % somma di omega sulle coppie v < u assegnate a stand distinti dello
    % stesso gruppo operativo
    if conF7
        f7 = sum(sum(triu(mdl.GRP(p, p) .* omega, 1)));
        % mdl.GRP matrice gruppo operativo
        % triu(..., 1): tiene solo le caselle sopra la diagonale e azzera
        % le altre ; l' 1 vuol dire "esclusa la diagonale".
    end
end

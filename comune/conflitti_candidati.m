function [K, cand, dF7] = conflitti_candidati(mdl, p, v, attivi)

% CONFLITTI_CANDIDATI  Conflitti del volo v su ciascuno stand compatibile.
%
%   [K, cand, dF7] = conflitti_candidati(mdl, p, v, attivi)
%
%   Risponde alla domanda: "se spostassi il volo v sullo stand cand(j),
%   con quali altri voli entrerebbe in conflitto?".
%
%   p       assegnazione corrente (1 x m)
%
%   v       volo da esaminare
%
%   attivi  (facoltativo) vettore logico 1 x m: voli da considerare
%           (serve nella costruzione iniziale, quando non tutti i voli
%           sono gia' stati assegnati)
%
%   cand    stand compatibili con v (vincoli dimensionale e doganale)
%
%   K       matrice logica (n. candidati) x m:
%
%           K(j,u) = vero se v sullo stand cand(j) e' in conflitto con u
%   dF7     (facoltativo) vettore colonna: contributo a f7 del volo v su
%           ciascun candidato (minuti di interferenza con gli altri voli
%           dello stesso gruppo operativo)
%
%   I controlli sono limitati ai "vicini temporali" di v (mdl.vicini{v}):
%   gli altri voli non possono sovrapporsi a v su nessuno stand.

    m    = mdl.m;
    cand = mdl.cand{v};                 % 1 x c
    c    = numel(cand);
    u    = mdl.vicini{v};               % voli da confrontare con v (1 x q)
    if nargin > 3
        u = u(attivi(u)); 
    end
    pu   = p(u);                        % stand dei vicini
    idx  = u + (pu - 1) * m;            % indici di (u, p(u)) nelle matrici m x n
    idx  = idx(:)';                     % vettore riga

    % --- Non sovrapposizione (stesso stand o piazzole sovrapposte) --------
    tinC  = mdl.TIN(v, cand)';    % c x 1
    toutC = mdl.TOUT(v, cand)';   % c x 1
    tinO  = reshape(mdl.TIN(idx), 1, []);                       % 1 x q
    toutO = reshape(mdl.TOUT(idx), 1, []);                      % 1 x q

    % Il reshape conta solo in un caso limite: uno scalo con un solo stand (n = 1). 
    % Allora mdl.TIN sarebbe una tabella m × 1, cioè una colonna, e per la 
    % seconda regola mdl.TIN(idx) uscirebbe in colonna anche con idx in riga. 
    % Il confronto successivo tra candidati e vicini darebb
    % e un risultato 
    % sbagliato o un errore. Il reshape evita questo caso.
    Ku = mdl.SO(cand, pu) & (tinC <= toutO) & (tinO <= toutC);

    % --- Rullaggio tra stand adiacenti ------------------------------------
    % Tabella c × 2 con gli inizi delle manovre di v su ogni candidato: 
    % colonna 1 = ingresso, colonna 2 = uscita. (c x 2) 
    % e anche dei vicini (q x 2):

    % colonna 1 = M^in, colonna 2 = M^out
 % B = repmat(A,r1,r2) specifica un elenco di scalari r1,r2]
 %   che descrive come sono disposte le copie di A in ciascuna dimensione

    inizioC = [mdl.MinS(v, cand)',        repmat(mdl.MoutS(v), c, 1)];
    fineC   = [repmat(mdl.MinE(v), c, 1),     mdl.MoutE(v, cand)'];

    inizioO = [reshape(mdl.MinS(idx), [], 1), reshape(mdl.MoutS(u), [], 1)];
    fineO   = [reshape(mdl.MinE(u), [], 1),   reshape(mdl.MoutE(idx), [], 1)];

    man   = false(c, numel(u));       % le finestre di manovra si intersecano
    omega = zeros(c, numel(u));       % misura dell'intersezione (minuti)
    for a = 1:2
        for b = 1:2
            L = min(fineC(:, a), fineO(:, b)') - max(inizioC(:, a), inizioO(:, b)');
            man = man | (L >= 0);
            if nargout > 2, omega = omega + max(0, L); end
        end
    end
    Ku = Ku | (mdl.ADJ(cand, pu) & man);

    K = false(c, m);                    % risultato riportato su tutti i voli
    K(:, u) = Ku;

    % --- Contributo a f7 (solo se richiesto) --------------------------------
    % somma di omega sui vicini assegnati a uno stand diverso dello stesso gruppo
    if nargout > 2
        dF7 = sum(omega .* mdl.GRP(cand, pu), 2);
    end
end

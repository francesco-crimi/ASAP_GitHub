function [B, tieni, nonDominato] = insieme_non_dominato(A, tol)
% INSIEME_NON_DOMINATO  Punti distinti e mutuamente non dominati di un insieme.
%
%   [B, tieni, nonDominato] = insieme_non_dominato(A)
%   [B, tieni, nonDominato] = insieme_non_dominato(A, tol)
%
%   A      matrice n x k: una riga per punto, k obiettivi da MINIMIZZARE
%   tol    tolleranza numerica dei confronti (predefinita 1e-9)
%
%   B            le sole righe di A non dominate, senza ripetizioni
%   tieni        vettore logico n x 1: vero per le righe conservate in B
%   nonDominato  vettore logico n x 1: vero per le righe non dominate da
%                alcuna riga di A (le copie di uno stesso punto sono tutte
%                vere, mentre in "tieni" lo e' soltanto la prima)
%
%   Un punto a domina b (dominanza forte di Pareto della tesi) se
%   a_i <= b_i per ogni i e a_j < b_j per almeno un j. Il risultato B e' un
%   insieme di approssimazione nel senso della tesi: i suoi elementi sono
%   a due a due non dominati.
%
%   PERCHE' LA TOLLERANZA. I valori degli obiettivi sono somme di numeri
%   decimali e portano errori di arrotondamento dell'ordine di 1e-13: senza
%   tolleranza due valori uguali come 33.3 e 33.299999999999955 verrebbero
%   considerati diversi, e un punto dominato potrebbe sembrare non dominato.
%   Due valori che differiscono meno di tol sono quindi trattati come uguali.

    if nargin < 2 || isempty(tol), tol = 1e-9; end
    n = size(A, 1);
    nonDominato = true(n, 1);
    copia = false(n, 1);
    for i = 1:n
        if ~nonDominato(i) % un punto dominato non serve da confronto
            continue; 
        end       

        % righe dominate da A(i,:): mai migliori, e peggiori in almeno un obiettivo
        dominate = all(A >= A(i, :) - tol, 2) & any(A > A(i, :) + tol, 2);
        nonDominato(dominate) = false;
        if ~copia(i)
            % righe uguali ad A(i,:) che vengono dopo di essa
            uguali = all(abs(A - A(i, :)) <= tol, 2);
            uguali(1:i) = false;
            copia(uguali) = true;
        end
    end
    tieni = nonDominato & ~copia;
    B = A(tieni, :);
end

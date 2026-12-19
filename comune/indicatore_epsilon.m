function e = indicatore_epsilon(A, B)
% INDICATORE_EPSILON  Indicatore epsilon-binario (additivo) I_eps(A, B).
%
%   e = indicatore_epsilon(A, B)
%
%   A, B   matrici con lo stesso numero k di colonne: una riga per punto,
%          obiettivi da MINIMIZZARE (conviene usarli normalizzati)
%   e      I_eps(A, B) = minimo delta tale che ogni punto di B sia dominato
%          con tolleranza delta da almeno un punto di A (definizione della
%          tesi):
%              a <=_delta b   se   a_i <= b_i + delta   per ogni i.
%          Si calcola con la formula
%              I_eps(A, B) = max_{b in B}  min_{a in A}  max_i (a_i - b_i).
%
%   LETTURA
%     I_eps(A, B) <= 0 e I_eps(B, A) > 0   =>   A e' migliore di B;
%     entrambi > 0: i due insiemi non sono confrontabili; il valore piu'
%     piccolo indica l'insieme che "copre" meglio l'altro.
%     L'indicatore non e' simmetrico: vanno calcolati sia I_eps(A, B) sia
%     I_eps(B, A).

    if size(A, 2) ~= size(B, 2)
        error('A e B devono avere lo stesso numero di obiettivi.');
    end
    if isempty(A) || isempty(B), e = NaN; return; end
    e = -Inf;
    for j = 1:size(B, 1)
        % per il punto b: il punto di A che lo domina con la tolleranza minore
        tol = min(max(A - B(j, :), [], 2));
        e = max(e, tol);
    end
end

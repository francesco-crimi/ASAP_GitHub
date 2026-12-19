function [sp, d] = spaziatura(A)
% SPAZIATURA  Indicatore SP (spacing) di un insieme di approssimazione.
%
%   [sp, d] = spaziatura(A)
%
%   A    matrice n x k: una riga per punto (conviene usare gli obiettivi
%        normalizzati, altrimenti prevalgono quelli con valori piu' grandi)
%   d    vettore n x 1: distanza di ogni punto dal punto piu' vicino,
%            d_i = min_{j ~= i} sum_h | a_ih - a_jh |        (norma l1)
%   sp   scarto quadratico medio delle distanze d_i:
%            sp = sqrt( 1/n * sum_i (d_i - media(d))^2 )
%
%   LETTURA: sp = 0 significa che ogni punto ha il vicino piu' prossimo
%   alla stessa distanza: valori piccoli indicano punti distribuiti in modo
%   uniforme. Misura solo l'uniformita', non la vicinanza alla frontiera di
%   Pareto ne' l'estensione dell'insieme.
%   Nota: e' la formula del lavoro di Khalili-Fard et al. (divisione per n);
%   nella definizione originale di Schott si divide per n - 1.
%   Con meno di due punti sp = 0 e le distanze valgono Inf.
%
%   CALCOLO DEL VICINO PIU' PROSSIMO. Con lo Statistics and Machine
%   Learning Toolbox si usa knnsearch (albero k-d, distanza 'cityblock' =
%   norma l1): per ogni punto si cercano i 2 punti piu' vicini, il primo e'
%   il punto stesso (distanza 0) e il secondo il vicino cercato. Il
%   risultato e' esatto e coincide con il confronto con tutti i punti, ma
%   con decine di migliaia di punti e' molto piu' veloce. Se due punti
%   coincidono, il vicino di ciascuno e' l'altro e la distanza vale 0,
%   come nel confronto con tutti i punti. Senza il toolbox si usa il
%   confronto con tutti i punti (ciclo sotto).

    n = size(A, 1);
    d = inf(n, 1);
    if n < 2, sp = 0; return; end
    if ~isempty(which('knnsearch')) && license('test', 'Statistics_Toolbox')
        [~, D] = knnsearch(A, A, 'K', 2, 'Distance', 'cityblock');
        d = D(:, 2);                            % D(:, 1) = 0: il punto stesso
    else
        for i = 1:n
            dist = sum(abs(A - A(i, :)), 2);    % distanze l1 da A(i,:) a tutti i punti
            dist(i) = Inf;                      % esclusa la distanza da se stesso
            d(i) = min(dist);
        end
    end
    sp = sqrt(mean((d - mean(d)) .^ 2));
end

function [x, aux, fn] = completa_soluzione(S, p)
% COMPLETA_SOLUZIONE  Variabili del MILP e obiettivi normalizzati di un'assegnazione.
%
%   [x, aux, fn] = completa_soluzione(S, p)
%
%   S     parte comune dei problemi scalarizzati (base_scalare.m)
%   p     assegnazione: p(v) = indice dello stand della coppia di voli v
%
%   x     vettore binario N x 1 (una componente per coppia (v,s) compatibile)
%   aux   [n; phi] (2K x 1): n_s = B(s,:) x finestre attive nel segmento s e
%         phi_s = n_s (n_s - 1) / 2, il loro valore esatto
%   fn    1 x 7: obiettivi normalizzati (0 = vettore ideale, 1 = vettore anti-ideale)
%
%   Nota: qui non si calcolano gli obiettivi in unita' naturali (quelli
%   salvati nei risultati vengono sempre da valuta.m, che li arrotonda a 6
%   decimali); fn serve solo come punto di partenza del risolutore, quindi
%   non viene arrotondato.

    P = S.P;
    % posizione, tra le N variabili, della coppia (v, p(v)) di ogni volo
    [~, pos] = ismember((1:P.m)' + (p(:) - 1) * P.m, P.V + (P.S - 1) * P.m);
    x = zeros(P.N, 1);  x(pos) = 1;
    n = P.B * x;                                % finestre attive in ogni segmento
    phi = n .* (n - 1) / 2;
    aux = [n; phi];
    fn = x' * S.Nx + phi' * S.Nphi - S.n0;
end

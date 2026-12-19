function [rango, fronti] = ordinamento_non_dominato(F, viol)
% ORDINAMENTO_NON_DOMINATO  Suddivide la popolazione nei livelli R_1, R_2, ...
%
%   [rango, fronti] = ordinamento_non_dominato(F, viol)
%
%   F      matrice N x k dei vettori obiettivo (da minimizzare)
%   viol   vettore N x 1 delle violazioni dei vincoli
%   rango  rango(i) = indice del livello a cui appartiene l'individuo i
%   fronti fronti{j} = indici degli individui del livello R_j
%
%   Livelli (formula della tesi):
%       R_1 = ND(P),   R_{j+1} = ND( P \ (R_1 U ... U R_j) )
%
%   GESTIONE DEI VINCOLI (dominanza vincolata di Deb). L'individuo a
%   domina l'individuo b se:
%     - sono entrambi ammissibili e F(a) domina F(b) nel senso di Pareto;
%     - oppure a ha meno violazioni di b.
%   In questo modo ogni soluzione ammissibile precede tutte quelle non
%   ammissibili, e tra queste ultime viene prima chi viola di meno.

    N    = size(F, 1);
    viol = viol(:);

    % Dominanza di Pareto: D(a,b) = vero se F(a) <= F(b) in ogni componente
    % e F(a) < F(b) in almeno una
    minUg = true(N);  minStr = false(N);
    for k = 1:size(F, 2)
        minUg  = minUg  & (F(:, k) <= F(:, k)');
        minStr = minStr | (F(:, k) <  F(:, k)');
    end
    amm = (viol == 0);
    D = ((amm & amm') & minUg & minStr) | (viol < viol');

    % Estrazione dei livelli: a ogni passo si prendono gli individui non
    % dominati da nessuno di quelli rimasti. nDom(b) = numero di individui
    % rimasti che dominano b: invece di ricalcolarlo a ogni livello, gli si
    % sottraggono solo i contributi del livello appena estratto.
    rango   = zeros(N, 1);
    fronti  = {};
    rimasti = true(N, 1);
    nDom    = sum(D, 1)';
    j = 0;
    while any(rimasti)
        j = j + 1;
        nonDominati = rimasti & (nDom == 0);
        rango(nonDominati) = j;
        fronti{j} = find(nonDominati); %#ok<AGROW>
        rimasti(nonDominati) = false;
        nDom = nDom - sum(D(nonDominati, :), 1)';
    end
end

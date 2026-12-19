function [hv, err, metodo] = ipervolume(A, r, metodo, nCampioni, giaNonDominati)
% IPERVOLUME  Indicatore dell'ipervolume di un insieme di approssimazione.
%
%   [hv, err, metodo] = ipervolume(A, r)
%   [hv, err, metodo] = ipervolume(A, r, metodo, nCampioni)
%   [hv, err, metodo] = ipervolume(A, r, metodo, nCampioni, giaNonDominati)
%
%   A               matrice n x k: una riga per punto, k obiettivi da MINIMIZZARE
%   r               punto di riferimento 1 x k (uno scalare vale per tutti gli
%                   obiettivi); contano solo i punti con a_i < r_i per ogni i
%   metodo          'esatto'      calcolo esatto (algoritmo WFG)
%                   'montecarlo'  stima per campionamento casuale
%                   'auto'        (predefinito) esatto se k <= 4 oppure se i punti
%                                 non dominati sono al piu' 300, altrimenti stima
%   nCampioni       numero di punti casuali per la stima (predefinito 1000000)
%   giaNonDominati  (facoltativo, predefinito false) true se A e' gia' un insieme
%                   di punti distinti e a due a due non dominati (es. archivi
%                   esterni): salta il filtro interno O(n^2). Lasciare false
%                   per chiamate generiche e per contributi_ipervolume.m (SMS-EMOA).
%
%   hv       HI(A; r) = misura di Lebesgue della regione dominata da A e
%            limitata da r (definizione della tesi)
%   err      errore standard della stima (0 per il calcolo esatto)
%   metodo   metodo effettivamente usato
%
%   CALCOLO ESATTO (WFG: While, Bradstreet, Barone, 2012)
%   L'ipervolume e' la somma dei contributi "esclusivi" dei punti presi
%   uno dopo l'altro: il contributo di p_i e' il volume della scatola
%   [p_i, r] meno la parte gia' coperta dai punti successivi p_j, j > i.
%   Quella parte e' l'ipervolume dei punti "limitati" max(p_i, p_j)
%   (massimo componente per componente), calcolato richiamando la stessa
%   funzione. Con due obiettivi si usa la somma diretta dei rettangoli.
%   Nel caso peggiore il tempo cresce molto rapidamente con k e con n, ma
%   dipende dalla forma della frontiera. 
%   Con 'auto' gli insiemi grandi vengono stimati; per
%   avere il valore esatto basta chiedere metodo = 'esatto'.
%
%   STIMA MONTE CARLO
%   Si estraggono nCampioni punti uniformi nella scatola [min(A), r] e si
%   conta la frazione q di quelli dominati da almeno un punto di A:
%       hv = q * volume(scatola),   err = volume * sqrt(q (1 - q) / nCampioni).
%   Usa il generatore casuale corrente: fissare rng(seme) prima della
%   chiamata per ottenere un risultato riproducibile.

    if nargin < 3 || isempty(metodo), metodo = 'auto'; end
    if nargin < 4 || isempty(nCampioni), nCampioni = 1000000; end
    if nargin < 5 || isempty(giaNonDominati), giaNonDominati = false; end
    k = size(A, 2);
    if isscalar(r), r = repmat(r, 1, k); end
    r = r(:)';
    err = 0;

    A = A(all(A < r, 2), :);            % solo i punti strettamente migliori di r
    if ~giaNonDominati
        A = non_dominati(A);            % i punti dominati non contribuiscono
    end
    n = size(A, 1);
    if n == 0, hv = 0; if strcmp(metodo, 'auto'), metodo = 'esatto'; end, return; end

    if strcmp(metodo, 'auto')
        if k <= 4 || n <= 300, metodo = 'esatto'; else, metodo = 'montecarlo'; end
    end

    switch metodo
        case 'esatto'
            % ordinare i punti (peggiori sull'ultimo obiettivo per primi)
            % rende piu' piccoli gli insiemi limitati e accorcia i tempi
            A = sortrows(A, -k);
            hv = wfg(A, r);
        case 'montecarlo'
            lo = min(A, [], 1);    % angolo inferiore della scatola di campionamento
            volume = prod(r - lo);
            dominati = 0;  blocco = 50000;  fatti = 0;
            while fatti < nCampioni
                nb = min(blocco, nCampioni - fatti);
                Y = lo + rand(nb, k) .* (r - lo);
                liberi = (1:nb)';               % campioni non ancora dominati
                for i = 1:n
                    if isempty(liberi), break; end
                    dom = all(Y(liberi, :) >= A(i, :), 2);
                    liberi = liberi(~dom);
                end
                dominati = dominati + (nb - numel(liberi));
                fatti = fatti + nb;
            end
            q = dominati / nCampioni;
            hv = q * volume;
            err = volume * sqrt(q * (1 - q) / nCampioni);
        otherwise
            error('Metodo non riconosciuto: %s', metodo);
    end
end

% =========================================================================
function hv = wfg(P, r)
% Ipervolume esatto dei punti P (mutuamente non dominati) rispetto a r.
    [n, k] = size(P);
    if n == 0, hv = 0; return; end
    if n == 1, hv = prod(r - P); return; end
    if k == 1, hv = r - min(P); return; end
    if k == 2
        % due obiettivi: punti ordinati per f1 crescente (f2 decrescente),
        % somma dei rettangoli
        P = sortrows(P, 1);
        alt = [r(2); P(1:end-1, 2)] - P(:, 2);
        hv = sum((r(1) - P(:, 1)) .* alt);
        return;
    end
    hv = 0;
    for i = 1:n
        % contributo esclusivo di P(i,:) rispetto ai punti successivi
        incl = prod(r - P(i, :));
        if i < n
            L = max(P(i+1:end, :), P(i, :));    % punti limitati
            L = non_dominati(L);
            incl = incl - wfg(L, r);
        end
        hv = hv + incl;
    end
end

function P = non_dominati(P)
% Elimina i punti ripetuti e quelli dominati (obiettivi da minimizzare).
    P = unique(P, 'rows');
    n = size(P, 1);
    if n < 2, return; end
    tieni = true(n, 1);
    for i = 1:n
        if ~tieni(i), continue; end
        % punti (ancora presenti) dominati da P(i,:)
        dom = all(P >= P(i, :), 2) & any(P > P(i, :), 2) & tieni;
        tieni(dom) = false;
    end
    P = P(tieni, :);
end
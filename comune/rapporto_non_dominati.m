function [nos, quota, nNonDom, R] = rapporto_non_dominati(insiemi, tol)
% RAPPORTO_NON_DOMINATI  Indicatore NOS (rapporto di soluzioni non dominate).
%
%   [nos, quota, nNonDom, R] = rapporto_non_dominati(insiemi)
%   [nos, quota, nNonDom, R] = rapporto_non_dominati(insiemi, tol)
%
%   insiemi   cell array {A_1, ..., A_q}: ogni A_j e' una matrice con una
%             riga per punto (stessi k obiettivi, da MINIMIZZARE), cioe'
%             l'insieme di soluzioni restituito da un algoritmo. Si puo'
%             passare anche una sola matrice.
%   tol       tolleranza numerica dei confronti (predefinita 1e-9, vedi
%             insieme_non_dominato.m)
%
%   Si costruisce l'insieme di riferimento R = punti non dominati
%   dell'unione di tutti gli insiemi. Per ogni A_j:
%     nNonDom(j)   numero di punti di A_j che restano non dominati
%                  nell'unione (cioe' che appartengono a R)
%     nos(j)       NOS = nNonDom(j) / |A_j|: frazione delle soluzioni
%                  dell'algoritmo j che nessun algoritmo riesce a dominare
%     quota(j)     nNonDom(j) / |R|: parte dell'insieme di riferimento
%                  dovuta all'algoritmo j (la somma delle quote puo'
%                  superare 1: lo stesso punto puo' essere trovato da piu'
%                  algoritmi)
%   R              insieme di riferimento
%
%   LETTURA: nos(j) = 1 significa che nessuna soluzione di A_j e' dominata
%   da soluzioni degli altri insiemi; valori maggiori sono migliori.
%   Con un solo insieme, NOS e' la frazione dei suoi punti che non sono
%   dominati da altri punti dello stesso insieme (utile per la popolazione
%   finale di un algoritmo evolutivo).
%   I punti ripetuti all'interno di uno stesso insieme contano una volta;
%   un punto trovato da piu' algoritmi conta per ciascuno di essi.

    if nargin < 2 || isempty(tol), tol = 1e-9; end
    if ~iscell(insiemi), insiemi = {insiemi}; end
    q = numel(insiemi);
    card = zeros(q, 1);                             % |A_j|
    for j = 1:q
        insiemi{j} = distinti(insiemi{j}, tol);     % punti distinti di A_j
        card(j) = size(insiemi{j}, 1);
    end
    U = vertcat(insiemi{:});                        % unione degli insiemi
    [R, ~, nonDom] = insieme_non_dominato(U, tol);  % riferimento e punti non dominati di U
    fine = cumsum(card);  inizio = fine - card + 1; % righe di U occupate da ogni A_j
    nos = nan(q, 1);  quota = nan(q, 1);  nNonDom = zeros(q, 1);
    for j = 1:q
        if card(j) == 0, continue; end
        nNonDom(j) = nnz(nonDom(inizio(j):fine(j)));    % punti di A_j non dominati in U
        nos(j) = nNonDom(j) / card(j);
        quota(j) = nNonDom(j) / size(R, 1);
    end
end

% -------------------------------------------------------------------------
function A = distinti(A, tol)
% elimina le righe ripetute (uguali a meno di tol), tenendo la prima
    n = size(A, 1);
    tieni = true(n, 1);
    for i = 1:n
        if ~tieni(i), continue; end
        uguali = all(abs(A - A(i, :)) <= tol, 2);
        uguali(1:i) = false;
        tieni(uguali) = false;
    end
    A = A(tieni, :);
end

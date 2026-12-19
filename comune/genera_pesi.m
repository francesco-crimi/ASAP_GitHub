function W = genera_pesi(k, H, H2)
% GENERA_PESI  Vettori di pesi distribuiti in modo regolare sul simplesso.
%
%   W = genera_pesi(k, H)        griglia a uno strato 
%   W = genera_pesi(k, H, H2)    griglia a due strati 
%
%   UNO STRATO. Restituisce tutti i vettori w = (w_1, ..., w_k) con
%   w_i >= 0, somma 1 e componenti multiple di 1/H. Il numero di vettori e'
%   C(H + k - 1, k - 1): ad esempio
%       k = 7:  H = 2 -> 28,   H = 3 -> 84,   H = 4 -> 210
%       k = 6:  H = 3 -> 56,   H = 4 -> 126,  H = 5 -> 252
%   Sono compresi i vertici (un solo peso pari a 1) e i vettori con alcune
%   componenti nulle. Se H < k, ogni vettore ha almeno una componente nulla:
%   la griglia sta tutta sul bordo del simplesso.
%
%   DUE STRATI (H2 > 0). Allo strato esterno, la griglia con H divisioni, si
%   aggiunge uno strato interno: la griglia con H2 divisioni contratta verso
%   il centro del simplesso,
%       W2 = W2base / 2 + 1 / (2k),
%   i cui vettori hanno tutte le componenti >= 1/(2k). Le righe ripetute
%   vengono tolte (confronto dopo arrotondamento a 1e-12). Ad esempio
%       k = 6, H = 4, H2 = 2:  126 + 21 = 147 vettori
%       k = 7, H = 4, H2 = 2:  210 + 28 = 238 vettori
%   Con H2 mancante, vuoto o <= 0 si ottiene la griglia a uno strato (e'
%   la chiamata a due argomenti usata dalle scalarizzazioni).
%   Ogni riga di W e' un vettore di pesi.

    W = griglia(k, H);
    if nargin < 3 || isempty(H2) || H2 <= 0, return; end
    W2 = griglia(k, H2) / 2 + 1 / (2 * k);       % strato interno, contratto
    W = [W; W2];
    [~, primi] = unique(round(W, 12), 'rows', 'stable');
    W = W(sort(primi), :);
end

function W = griglia(k, H)
% "stelle e barre": si scelgono le posizioni di k-1 barre tra H+k-1 posti
    barre = nchoosek(1:(H + k - 1), k - 1);
    estesi = [zeros(size(barre, 1), 1), barre, (H + k) * ones(size(barre, 1), 1)];
    W = (diff(estesi, 1, 2) - 1) / H;
end

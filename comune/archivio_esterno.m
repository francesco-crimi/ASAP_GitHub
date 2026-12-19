function arch = archivio_esterno(arch, X, F, maxArch)
% ARCHIVIO_ESTERNO  Aggiorna l'archivio delle soluzioni ammissibili non dominate.
%
%   arch = archivio_esterno(arch, X, F, maxArch)
%
%   Archivio esterno comune a NSGA-II, MOEA/D e SMS-EMOA:
%     - una nuova soluzione entra se nessuna soluzione dell'archivio la
%       domina e se il suo vettore obiettivo non e' gia' presente;
%     - le soluzioni dell'archivio dominate da una nuova vengono eliminate;
%     - (facoltativo) oltre maxArch elementi si eliminano quelli con
%       distanza di affollamento minore (distanza_affollamento.m,
%       normalizzazione di Deb nel livello).
%   La dominanza e' valutata sui sette obiettivi (f1, ..., f5, -f6, f7).
%   arch.X, arch.F   soluzioni (una per riga) e vettori obiettivo
%   X, F             soluzioni AMMISSIBILI da proporre
%   maxArch          dimensione massima dell'archivio; se manca o vale
%                    Inf l'archivio non ha limiti
    if nargin < 4 || isempty(maxArch), maxArch = Inf; end
    if isempty(X), return; end
    [~, primi] = unique(F, 'rows', 'stable');
    X = X(primi, :);  F = F(primi, :);
    rango = ordinamento_non_dominato(F, zeros(size(F, 1), 1));
    X = X(rango == 1, :);  F = F(rango == 1, :);
    na = size(arch.F, 1);  nn = size(F, 1);
    aMinUg = true(na, nn);  aMinStr = false(na, nn);
    nMinUg = true(na, nn);  nMinStr = false(na, nn);
    for k = 1:size(F, 2)
        aMinUg = aMinUg & (arch.F(:, k) <= F(:, k)');   aMinStr = aMinStr | (arch.F(:, k) < F(:, k)');
        nMinUg = nMinUg & (F(:, k)' <= arch.F(:, k));   nMinStr = nMinStr | (F(:, k)' < arch.F(:, k));
    end
    uguali       = aMinUg & nMinUg;
    nuovaScarta  = any((aMinUg & aMinStr) | uguali, 1)';
    archDominato = any(nMinUg(:, ~nuovaScarta) & nMinStr(:, ~nuovaScarta), 2);
    arch.X = [arch.X(~archDominato, :); X(~nuovaScarta, :)];
    arch.F = [arch.F(~archDominato, :); F(~nuovaScarta, :)];
    if size(arch.X, 1) > maxArch
        c = distanza_affollamento(arch.F);
        [~, ord] = sort(c, 'descend');
        arch.X = arch.X(ord(1:maxArch), :);  arch.F = arch.F(ord(1:maxArch), :);
    end
end

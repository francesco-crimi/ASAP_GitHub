function [md, ampiezze] = massima_estensione(A, fMin, fMax)
% MASSIMA_ESTENSIONE  Indicatore MD (maximum spread) di un insieme di approssimazione.
%
%   [md, ampiezze] = massima_estensione(A)
%   [md, ampiezze] = massima_estensione(A, fMin, fMax)
%
%   A      matrice n x k: una riga per punto, una colonna per obiettivo
%   fMin, fMax   vettori 1 x k: valore minimo e massimo di ogni obiettivo
%          (nella tesi il vettore ideale e il vettore anti-ideale). Se mancano
%          si usano 0 e 1: e' il caso degli obiettivi gia' normalizzati.
%
%   md     MD = sqrt( 1/k * sum_i [ (max_a a_i - min_a a_i) / (fMax_i - fMin_i) ]^2 )
%   ampiezze   vettore 1 x k dei rapporti tra parentesi quadre: la frazione
%          dell'intervallo [fMin_i, fMax_i] coperta da A lungo l'obiettivo i
%
%   LETTURA: md e' la media quadratica delle ampiezze. Vale 0 se A ha un
%   solo punto e 1 se A raggiunge, per ogni obiettivo, sia fMin_i sia
%   fMax_i; valori maggiori indicano un insieme piu' esteso. Misura solo
%   l'estensione: non dice se i punti sono vicini alla frontiera di Pareto
%   ne' se sono distribuiti in modo uniforme.
%   Gli obiettivi con fMax_i = fMin_i (costanti) vanno esclusi prima della
%   chiamata; qui vengono comunque ignorati.

    k = size(A, 2);
    if nargin < 2 || isempty(fMin), fMin = zeros(1, k); end
    if nargin < 3 || isempty(fMax), fMax = ones(1, k);  end
    if isempty(A), md = NaN; ampiezze = nan(1, k); return; end
    den = fMax(:)' - fMin(:)';                  % ampiezza di riferimento di ogni obiettivo
    utili = den > 0;                            % obiettivi non costanti
    ampiezze = nan(1, k);
    ampiezze(utili) = (max(A(:, utili), [], 1) - min(A(:, utili), [], 1)) ./ den(utili);
    md = sqrt(mean(ampiezze(utili) .^ 2));
end

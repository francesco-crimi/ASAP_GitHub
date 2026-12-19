function h = disegna_box(ax, x, y, w, colore)
% DISEGNA_BOX  Un box plot con i valori sovrapposti (stile Khalili-Fard et al.).
%
%   h = disegna_box(ax, x, y, w, colore)
%
%   ax      assi su cui disegnare (con hold on)
%   x       ascissa del centro del box
%   y       valori (uno per seme); i NaN e gli Inf vengono ignorati
%   w       larghezza del box
%   colore  colore RGB del box e dei punti
%   h       handle della scatola (per la legenda); [] se y e' vuoto
%
%   Il box va dal primo al terzo quartile, la linea spessa e' la mediana,
%   i baffi arrivano al valore piu' estremo entro 1,5 volte la distanza
%   interquartile (convenzione di Tukey, la stessa di boxchart). Sopra il
%   box sono disegnati TUTTI i valori, spostati in orizzontale di poco
%   (in modo deterministico) perche' non si sovrappongano: con 30 semi la
%   distribuzione si vede meglio che con il solo box.
%   Non usa toolbox: i quartili sono calcolati con la stessa regola di
%   prctile (interpolazione lineare sui punti (i - 0,5)/n).

y = y(:);  y = y(isfinite(y));
h = [];
if isempty(y), return; end
scuro = 0.6 * colore;

q = percentile(y, [25 50 75]);
di = q(3) - q(1);
basso = min(y(y >= q(1) - 1.5 * di));
alto  = max(y(y <= q(3) + 1.5 * di));
if isempty(basso), basso = q(1); end
if isempty(alto),  alto  = q(3); end

% baffi con le stanghette finali
plot(ax, [x x], [basso q(1)], '-', 'Color', scuro, 'LineWidth', 1);
plot(ax, [x x], [q(3) alto],  '-', 'Color', scuro, 'LineWidth', 1);
plot(ax, x + [-w w] / 4, [basso basso], '-', 'Color', scuro, 'LineWidth', 1);
plot(ax, x + [-w w] / 4, [alto alto],   '-', 'Color', scuro, 'LineWidth', 1);
% scatola e mediana
h = patch(ax, x + [-w w w -w] / 2, [q(1) q(1) q(3) q(3)], colore, ...
    'FaceAlpha', 0.45, 'EdgeColor', scuro, 'LineWidth', 1);
plot(ax, x + [-w w] / 2, [q(2) q(2)], '-', 'Color', scuro, 'LineWidth', 2);
% tutti i valori, leggermente sparpagliati in orizzontale
n = numel(y);
sposta = (mod((1:n)' * 0.6180339887, 1) - 0.5) * 0.75 * w;
scatter(ax, x + sposta, y, 14, colore, 'filled', 'MarkerEdgeColor', scuro, ...
    'MarkerFaceAlpha', 0.7, 'LineWidth', 0.5);
end

% -------------------------------------------------------------------------
function q = percentile(y, p)
% percentili p (in %) dei valori y, come prctile
y = sort(y(:));  n = numel(y);
if n == 1, q = repmat(y, size(p)); return; end
pos = 100 * ((1:n)' - 0.5) / n;
q = interp1(pos, y, min(max(p, pos(1)), pos(end)));
end
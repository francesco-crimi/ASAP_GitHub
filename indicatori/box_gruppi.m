function fig = box_gruppi(V, gruppi, serie, colori, etichettaY, fileFigura)
% BOX_GRUPPI  Box plot raggruppati per scalo e colorati per metodo.
%
%   fig = box_gruppi(V, gruppi, serie, colori, etichettaY, fileFigura)
%
%   V           cell array G x J: V{g, j} = valori (uno per seme) del
%               metodo j sullo scalo g ([] se mancano)
%   gruppi      nomi dei G gruppi sull'asse orizzontale (gli scali)
%   serie       nomi dei J metodi (legenda)
%   colori      matrice J x 3 dei colori dei metodi
%   etichettaY  nome dell'indicatore (asse verticale)
%   fileFigura  file immagine in cui salvare la figura ('' = non salvare)
%
%   Resa grafica ispirata alla Fig. 12 di Khalili-Fard et al. (2024): per
%   ogni gruppo (lo scalo, al posto del "Problem #") un box per metodo,
%   colorato, con i valori di tutte le esecuzioni sovrapposti; griglia
%   orizzontale tratteggiata, legenda in basso, nessun titolo (la
%   descrizione va nella didascalia della tesi).

[G, J] = size(V);
fig = figure('Units', 'centimeters', 'Position', [2 2 16 9.5]);
ax = axes(fig);  hold(ax, 'on');
passo = 0.8 / J;                          % spazio di un box nel gruppo
w = 0.7 * passo;                          % larghezza del box
h = gobjects(1, J);  presente = false(1, J);
for g = 1:G
    for j = 1:J
        x = g + (j - (J + 1) / 2) * passo;
        hb = disegna_box(ax, x, V{g, j}, w, colori(j, :));
        if ~isempty(hb) && ~presente(j), h(j) = hb;  presente(j) = true; end
    end
end
set(ax, 'XTick', 1:G, 'XTickLabel', gruppi, 'XLim', [0.5, G + 0.5], ...
    'Box', 'on', 'FontSize', 10, 'TickLength', [0 0]);
ax.YGrid = 'on';  ax.GridLineStyle = '--';  ax.GridAlpha = 0.25;
ylabel(ax, etichettaY);
% margine verticale del 5% per non tagliare punti e baffi
celle = cellfun(@(v) v(:), V(:), 'UniformOutput', false);
tutti = vertcat(celle{:});
tutti = tutti(isfinite(tutti));
if ~isempty(tutti)
    lo = min(tutti);  hi = max(tutti);  ampiezza = hi - lo;
    if ampiezza == 0, ampiezza = max(abs(hi), 1); end      % tutti i valori uguali
    ylim(ax, [lo - 0.05 * ampiezza, hi + 0.05 * ampiezza]);
end
if any(presente)
    legend(ax, h(presente), serie(presente), 'Location', 'southoutside', ...
        'Orientation', 'horizontal', 'Box', 'off', 'TextColor', 'k');
end
hold(ax, 'off');
if nargin >= 6 && ~isempty(fileFigura), salva_figura(fig, fileFigura); end
end
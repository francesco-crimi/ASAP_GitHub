function fig = matrice_epsilon(E, metodi, gruppi, colori, fileFigura)
% MATRICE_EPSILON  Matrice di box plot dell'indicatore epsilon-binario.
%
%   fig = matrice_epsilon(E, metodi, gruppi, colori, fileFigura)
%
%   E           cell array q x q: E{i, j} e' a sua volta un cell array
%               1 x G con, per ogni scalo g, i valori I_eps(A_s, B_s) sui
%               semi s, dove A = metodo i (riga) e B = metodo j (colonna)
%   metodi      nomi dei q metodi (scritti sulla diagonale)
%   gruppi      nomi dei G scali (asse orizzontale di ogni riquadro)
%   colori      matrice q x 3: colore del metodo di ogni riga
%   fileFigura  file immagine in cui salvare la figura ('' = non salvare)
%
%   STRUTTURA (Zitzler e Thiele 1999, Fig. 2). Una griglia q x q di
%   riquadri. Sulla diagonale il nome del metodo. Il riquadro in riga i e
%   colonna j riguarda la coppia ordinata (A, B) = (metodo i, metodo j) e
%   contiene un box per scalo con la distribuzione, sui semi, di
%   I_eps(A_s, B_s): di quanto bisogna traslare l'insieme di A ottenuto con
%   il seme s perche' copra l'insieme di B ottenuto con lo stesso seme.
%   Il confronto inverso I_eps(B_s, A_s) e' nel riquadro simmetrico (j, i).
%   Tutti i riquadri hanno la stessa scala verticale; la linea tratteggiata
%   e' lo zero: un valore <= 0 significa che A_s copre interamente B_s
%   (ogni punto di B_s e' debolmente dominato da un punto di A_s).
%   Valori bassi nella riga i e alti nella colonna i indicano che il
%   metodo i copre gli altri meglio di quanto sia coperto.
%   Resa grafica dei box come in box_gruppi.m (colore del metodo della riga).

q = numel(metodi);  G = numel(gruppi);
if q <= 3, lato = 5.5 * q;  fontAssi = 8.5;
else,      lato = 5.0 * q;  fontAssi = 7.5; end
fig = figure('Units', 'centimeters', 'Position', [2 2 lato lato]);

% scala verticale comune a tutti i riquadri (compreso lo zero)
tutti = [];
for i = 1:q
    for j = 1:q
        if i == j || isempty(E{i, j}), continue; end
        for g = 1:min(G, numel(E{i, j}))
            v = E{i, j}{g};
            if ~isempty(v), tutti = [tutti; v(:)]; end %#ok<AGROW>
        end
    end
end
tutti = tutti(isfinite(tutti));
if isempty(tutti), tutti = 0; end
lo = min([tutti; 0]);  hi = max([tutti; 0]);
m = 0.06 * max(hi - lo, 1e-6);  lim = [lo - m, hi + m];

sx = 0.095;  dx = 0.025;  sotto = 0.06;          % margini
gx = 0.090;  gy = 0.065;                         % spazio tra i riquadri
lx = (1 - sx - dx - (q - 1) * gx) / q;           % larghezza di un riquadro
ly = (1 - dx - sotto - (q - 1) * gy) / q;        % altezza di un riquadro
for i = 1:q
    for j = 1:q
        pos = [sx + (j - 1) * (lx + gx), 1 - dx - i * ly - (i - 1) * gy, lx, ly];
        ax = axes(fig, 'Position', pos, 'Box', 'on');  hold(ax, 'on');
        if i == j
            set(ax, 'XTick', [], 'YTick', [], 'XLim', [0 1], 'YLim', [0 1]);
            text(ax, 0.5, 0.5, metodi{i}, 'HorizontalAlignment', 'center', ...
                'FontWeight', 'bold', 'FontSize', 11, 'Color', 'k');
            continue;
        end
        plot(ax, [0.5, G + 0.5], [0 0], '--', 'Color', [0.35 0.35 0.35], 'LineWidth', 0.8);
        if ~isempty(E{i, j})
            for g = 1:min(G, numel(E{i, j}))
                disegna_box(ax, g, E{i, j}{g}, 0.5, colori(i, :));
            end
        end
        set(ax, 'XLim', [0.5, G + 0.5], 'YLim', lim, 'XTick', 1:G, ...
            'XTickLabel', gruppi, 'FontSize', fontAssi, 'TickLength', [0 0]);
        ax.YGrid = 'on';  ax.GridLineStyle = ':';  ax.GridAlpha = 0.3;
        hold(ax, 'off');
    end
end
if nargin >= 5 && ~isempty(fileFigura), salva_figura(fig, fileFigura); end
end
function salva_figura(fig, fileFigura)
% SALVA_FIGURA  Salva una figura su sfondo bianco (PNG 300 dpi o PDF/EPS vettoriale).
%
%   salva_figura(fig, fileFigura)
%
%   fig         handle della figura
%   fileFigura  nome del file di uscita (.png, .pdf o .eps, con percorso)
%
%   I colori vengono impostati in modo esplicito (sfondo bianco, assi,
%   testi, legende e griglia neri), cosi' l'immagine salvata e' la stessa
%   qualunque sia il tema di MATLAB (anche con il tema scuro).

[cartella, ~, est] = fileparts(fileFigura);
if ~isempty(cartella) && ~exist(cartella, 'dir'), mkdir(cartella); end

set(fig, 'Color', 'w');
assi = findobj(fig, 'Type', 'axes');
for a = assi(:)'
    set(a, 'Color', 'w', 'XColor', 'k', 'YColor', 'k', 'GridColor', [0.15 0.15 0.15]);
    set(get(a, 'Title'),  'Color', 'k');
    set(get(a, 'XLabel'), 'Color', 'k');
    set(get(a, 'YLabel'), 'Color', 'k');
end
leg = findobj(fig, 'Type', 'legend');
for l = leg(:)'
    set(l, 'TextColor', 'k');
end

vettoriale = any(strcmpi(est, {'.pdf', '.eps'}));
if exist('exportgraphics', 'file') || exist('exportgraphics', 'builtin')
    if vettoriale
        exportgraphics(fig, fileFigura, 'ContentType', 'vector', 'BackgroundColor', 'white');
    else
        exportgraphics(fig, fileFigura, 'Resolution', 300, 'BackgroundColor', 'white');
    end
else                                    % versioni di MATLAB precedenti alla R2020a
    if strcmpi(est, '.pdf'),     print(fig, fileFigura, '-dpdf', '-bestfit');
    elseif strcmpi(est, '.eps'), print(fig, fileFigura, '-depsc');
    else,                        print(fig, fileFigura, '-dpng', '-r300'); end
end
fprintf('Figura salvata in %s\n', fileFigura);
end
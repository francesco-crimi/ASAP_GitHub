%% ========================================================================
%  GRAFICI_EPSILON_COPPIE
%  Solo la figura riassuntiva dell'indicatore epsilon-binario, dai
%  risultati di main_indicatori_tutti.m (file Indicatori_tutti_<data_ora>.mat),
%  per i metodi scelti in "metodiScelti" (predefiniti: epsilon-vincoli e i
%  tre metodi evolutivi, senza Chebyshev).
%
%  Per ogni scalo e ogni insieme delle scalarizzazioni (A_ott, poi A_5%):
%  un riquadro per ogni coppia di metodi (A, B), con un punto per seme:
%  I_eps(A_s, B_s) in ascissa e I_eps(B_s, A_s) in ordinata. Sopra la
%  diagonale A_s copre B_s meglio di quanto B_s copra A_s; i pareggi
%  (|I_eps(A_s, B_s) - I_eps(B_s, A_s)| <= tolPari) sono in grigio. In ogni
%  riquadro sono scritti i semi in cui e' meglio A, quelli in cui e' meglio B
%  e i pareggi.
%  I valori sono quelli calcolati da main_indicatori_tutti.m, quindi
%  coincidono con quelli di Epsilon_coppie_<Scalo>_<L>.png prodotto da
%  grafici_tabelle_tutti.m (che contiene anche le coppie con Chebyshev).
%
%  PRODUCE, in risultati/Grafici_epsilon_coppie_<data_ora>/:
%    Epsilon_coppie_senza_Chebyshev_<Scalo>_<L>.png    (300 dpi)
%  con <L> = ott (A_ott) e tol (A_5%). I file vengono scritti in una
%  cartella temporanea (tempdir) e spostati in risultati/ solo alla fine:
%  un'esecuzione interrotta da un errore non lascia cartelle incomplete.
%
%  COME SI USA: eseguire dopo main_indicatori_tutti.m. Con fileMat = '' si
%  usa il file Indicatori_tutti_*.mat piu' recente della cartella dei
%  risultati. Serve salva_figura.m (cartella comune).
% =========================================================================
clear; clc;
cartIndicatori = fileparts(mfilename('fullpath'));
radice = fileparts(cartIndicatori);
addpath(fullfile(radice, 'comune'), cartIndicatori);

%% 1) Scelte -------------------------------------------------------------------------
cartella = fullfile(radice, 'risultati');
fileMat  = '';                    % '' = il file Indicatori_tutti_*.mat piu' recente
metodiScelti = {'EpsVincoli', 'NSGA2', 'MOEAD', 'SMSEMOA'};   % metodi, in quest'ordine
livelliUsati = {'ott', 'tol'};    % 'ott' = A_ott, 'tol' = A_5%, 'all' = A_all
nomeFile = 'Epsilon_coppie_senza_Chebyshev';
virgola  = true;                  % true = virgola decimale sulle etichette degli assi
tolPari  = 1e-9;                  % |I_eps(A,B) - I_eps(B,A)| <= tolPari: pareggio
% colori e nomi (gli stessi di grafici_tabelle_tutti.m e grafici_tabelle_evolutivi.m)
coloriMetodo = struct('NSGA2', [0.000 0.447 0.741], 'MOEAD', [0.850 0.325 0.098], ...
                      'SMSEMOA', [0.929 0.694 0.125], 'Chebyshev', [0.494 0.184 0.556], ...
                      'EpsVincoli', [0.466 0.674 0.188], 'SommaPesata', [0.301 0.745 0.933]);
nomiFigura = struct('NSGA2', 'NSGA-II', 'MOEAD', 'MOEA/D', 'SMSEMOA', 'SMS-EMOA', ...
                    'Chebyshev', 'Chebyshev', 'EpsVincoli', '\epsilon-vincoli', ...
                    'SommaPesata', 'Somma pesata');

%% 2) Lettura ------------------------------------------------------------------------
if isempty(fileMat)
    L = dir(fullfile(cartella, 'Indicatori_tutti_*.mat'));
    if isempty(L), error('Nessun file Indicatori_tutti_*.mat in %s.', cartella); end
    [~, u] = max([L.datenum]);
    fileMat = fullfile(cartella, L(u).name);
end
S = load(fileMat, 'ind');
ind = S.ind;
fprintf('Risultati letti da %s\n', fileMat);
istante = datestr(now, 'yyyymmdd_HHMMSS');                                    %#ok<TNOW1,DATST>
cartOut = fullfile(cartella, ['Grafici_epsilon_coppie_' istante]);        % cartella finale
cartLav = fullfile(tempdir, ['ASAP_Grafici_epsilon_coppie_' istante]);    % cartella di lavoro
mkdir(cartLav);

%% 3) Figure ------------------------------------------------------------------------
nFig = 0;
for g = 1:numel(ind)
    d = ind(g);
    % metodi scelti presenti nello scalo, nell'ordine di metodiScelti
    sel = zeros(1, 0);
    for t = 1:numel(metodiScelti)
        p = find(strcmp(d.metodi, metodiScelti{t}), 1);
        if ~isempty(p), sel(end + 1) = p; end                          %#ok<SAGROW>
    end
    if numel(sel) < 2
        fprintf('%s: meno di due metodi tra quelli scelti, scalo saltato.\n', d.scalo);
        continue;
    end
    mancanti = setdiff(metodiScelti, d.metodi(sel), 'stable');
    if ~isempty(mancanti)
        fprintf('%s: metodi non presenti nel file: %s\n', d.scalo, strjoin(mancanti, ', '));
    end
    nomi = cell(1, numel(sel));  colori = zeros(numel(sel), 3);
    for t = 1:numel(sel)
        nomi{t}      = valore(nomiFigura, d.metodi{sel(t)}, d.nomiMetodi{sel(t)});
        colori(t, :) = valore(coloriMetodo, d.metodi{sel(t)}, [0.3 0.3 0.3]);
    end
    coppie = nchoosek(1:numel(sel), 2);
    for t = 1:numel(livelliUsati)
        Lf = find(strcmp(d.livelli, livelliUsati{t}), 1);
        if isempty(Lf), error('Insieme sconosciuto in livelliUsati: %s', livelliUsati{t}); end
        E = d.E{Lf}(sel, sel, :);
        fig = coppie_epsilon(E, coppie, nomi, colori, virgola, tolPari);
        salva_figura(fig, fullfile(cartLav, sprintf('%s_%s_%s.png', nomeFile, d.scalo, d.livelli{Lf})));
        close(fig);
        nFig = nFig + 1;
    end
end
if nFig == 0, error('Nessuna figura prodotta.'); end

%% 4) Spostamento nella cartella dei risultati --------------------------------------------
movefile(cartLav, cartOut);
fprintf('%d figure in %s\n', nFig, cartOut);

%% =========================================================================================
%  Funzioni locali
%  =========================================================================================
function v = valore(s, campo, ripiego)
% campo della struct s, oppure ripiego se il campo non c'e'
    if isfield(s, campo), v = s.(campo); else, v = ripiego; end
end

function fig = coppie_epsilon(E, coppie, nomi, colori, virgola, tol)
% Un riquadro per ogni coppia (A, B), al piu' 3 per riga.
    P = size(coppie, 1);
    nc = min(3, P);  nr = ceil(P / nc);  lato = 5.2;
    fig = figure('Units', 'centimeters', 'Position', [2 2 lato * nc + 0.6, (lato + 0.8) * nr]);
    tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'compact', 'Padding', 'compact');
    for c = 1:P
        a = coppie(c, 1);  b = coppie(c, 2);
        ax = nexttile(tl);
        disegna_coppia(ax, squeeze(E(a, b, :)), squeeze(E(b, a, :)), nomi{a}, nomi{b}, ...
                       colori(a, :), colori(b, :), virgola, 8, tol);
    end
end

function disegna_coppia(ax, x, y, nomeA, nomeB, coloreA, coloreB, virgola, fs, tol)
% Un riquadro: un punto per seme, x = I_eps(A, B) in ascissa, y = I_eps(B, A) in ordinata.
% A meglio: y > x + tol (colore di A); B meglio: x > y + tol (colore di B);
% pareggio: |x - y| <= tol (grigio, sulla diagonale).
    ok = isfinite(x) & isfinite(y);  x = x(ok);  y = y(ok);
    hold(ax, 'on');
    lo = min([x; y; 0]);  hi = max([x; y; eps]);
    m = 0.08 * (hi - lo);  lo = lo - (lo < 0) * m;  hi = hi + m;
    plot(ax, [lo hi], [lo hi], '--', 'Color', [0.5 0.5 0.5], 'LineWidth', 0.8);
    meglioA = y > x + tol;                         % A copre B meglio di quanto B copra A
    meglioB = x > y + tol;
    pari = ~meglioA & ~meglioB;
    grigio = [0.55 0.55 0.55];
    scatter(ax, x(meglioA), y(meglioA), 16, coloreA, 'filled', 'MarkerFaceAlpha', 0.7, ...
            'MarkerEdgeColor', 0.6 * coloreA);
    scatter(ax, x(meglioB), y(meglioB), 16, coloreB, 'filled', 'MarkerFaceAlpha', 0.7, ...
            'MarkerEdgeColor', 0.6 * coloreB);
    scatter(ax, x(pari), y(pari), 16, grigio, 'filled', 'MarkerFaceAlpha', 0.7, ...
            'MarkerEdgeColor', 0.6 * grigio);
    n = numel(x);
    text(ax, lo + 0.04 * (hi - lo), lo + 0.95 * (hi - lo), ...
         {sprintf('%s meglio: %d/%d', nomeA, nnz(meglioA), n), sprintf('pari: %d/%d', nnz(pari), n)}, ...
         'FontSize', fs, 'Color', 0.6 * coloreA, 'VerticalAlignment', 'top');
    text(ax, lo + 0.96 * (hi - lo), lo + 0.05 * (hi - lo), ...
         sprintf('%s meglio: %d/%d', nomeB, nnz(meglioB), n), ...
         'FontSize', fs, 'Color', 0.6 * coloreB, 'HorizontalAlignment', 'right', ...
         'VerticalAlignment', 'bottom');
    set(ax, 'XLim', [lo hi], 'YLim', [lo hi], 'Box', 'on', 'FontSize', fs + 1, 'Layer', 'top');
    ax.XGrid = 'on';  ax.YGrid = 'on';  ax.GridLineStyle = '--';  ax.GridAlpha = 0.25;
    axis(ax, 'square');
    xlabel(ax, sprintf('I_\\epsilon(%s, %s)', nomeA, nomeB));
    ylabel(ax, sprintf('I_\\epsilon(%s, %s)', nomeB, nomeA));
    etichette(ax, 'y', virgola);  etichette(ax, 'x', virgola);
    hold(ax, 'off');
end

function etichette(ax, asse, virgola)
% Etichette dei tick con il numero di decimali adatto al passo e la virgola decimale.
    if asse == 'x', A = ax.XAxis; else, A = ax.YAxis; end
    A.Exponent = 0;
    tk = A.TickValues;
    if numel(tk) >= 2, passo = min(diff(tk)); else, passo = max(abs(tk)); end
    if isempty(passo) || ~isfinite(passo) || passo <= 0, passo = 1; end
    dec = max(0, ceil(-log10(passo) - 1e-9));
    c = cell(size(tk));
    for i = 1:numel(tk)
        v = round(tk(i), dec);
        if v == 0, v = 0; end                       % evita -0
        s = sprintf('%.*f', dec, v);
        if virgola, s = strrep(s, '.', ','); end
        c{i} = s;
    end
    A.TickValues = tk;  A.TickLabels = c;
end

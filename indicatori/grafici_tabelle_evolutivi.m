%% ========================================================================
%  GRAFICI_TABELLE_EVOLUTIVI
%  Tabelle e grafici dai risultati di main_indicatori_evolutivi.m
%  (file Indicatori_evolutivi_<data_ora>.mat), per UNO scalo e i soli
%  metodi evolutivi (NSGA-II, MOEA/D, SMS-EMOA).
%
%  PRODUCE, tutto nella stessa cartella risultati/Grafici_tabelle_evolutivi_<Scalo>_<data_ora>/:
%    Tabelle_evolutivi_<Scalo>.xlsx   (solo dati, un foglio per tabella)
%      'Indicatori'      media e deviazione standard sui semi di n, ND, NOS,
%                        Quota, SP, HV, HI_rel
%      'Mediane'         mediana, primo e terzo quartile sui semi
%      'Epsilon'         media e deviazione standard di I_eps(A_s, B_s)
%                        (A = riga, B = colonna)
%      'Epsilon meglio'  frazione dei semi con I_eps(A_s, B_s) < I_eps(B_s, A_s)
%      'Test'            test di Wilcoxon a coppie (vedi sotto)
%      'Valori per seme' tutti i valori, una riga per metodo e seme
%    Tabelle_evolutivi_<Scalo>.tex    le tabelle degli indicatori, di I_eps e
%                                     dei test in LaTeX (servono booktabs e graphicx)
%    Indicatori_<Scalo>.png           un pannello per indicatore: per ogni
%                                     metodo un box (a sinistra) e i valori
%                                     dei semi (a destra), asse verticale
%                                     proprio di ogni pannello
%    Box_<indicatore>_<Scalo>.png     lo stesso, un indicatore per figura
%    Epsilon_mappa_<Scalo>.png        mappa di colore della media di
%                                     I_eps(A_s, B_s), con media e dev. st.
%    Epsilon_coppie_<Scalo>.png       per ogni coppia di metodi, un punto per
%                                     seme: I_eps(A_s, B_s) in ascissa e
%                                     I_eps(B_s, A_s) in ordinata; sopra la
%                                     diagonale A copre B meglio di quanto B
%                                     copra A
%    Epsilon_coppia_<A>_<B>_<Scalo>.png  ogni riquadro di Epsilon_coppie in
%                                     una figura a parte
%
%  CARTELLA DI LAVORO. I file vengono scritti in una cartella temporanea
%  (tempdir) e spostati in risultati/ solo alla fine: un'esecuzione
%  interrotta da un errore non lascia in risultati/ cartelle incomplete
%  (ad esempio con il solo file .tex).
%
%  TEST STATISTICI (senza toolbox, approssimazione normale con correzione
%  per i pareggi e per la continuita'; adeguata con 30 semi)
%    - n, SP, HV, HI_rel sono propri di ogni insieme e le esecuzioni dei
%      metodi sono indipendenti: test di Wilcoxon della somma dei ranghi
%      (Mann-Whitney);
%    - ND, NOS, Quota sono calcolati sull'unione degli archivi dello stesso
%      seme: test di Wilcoxon dei ranghi con segno sulle differenze appaiate;
%    - I_eps: ranghi con segno su I_eps(B_s, A_s) - I_eps(A_s, B_s).
%  Per ogni indicatore i p-value delle coppie sono corretti con il metodo
%  di Holm; nella tabella LaTeX: + (il metodo A e' significativamente
%  migliore di B), - (peggiore), = (differenza non significativa al
%  livello alfa).
%
%  COME SI USA: eseguire dopo main_indicatori_evolutivi.m. Con fileMat = ''
%  si usa il file Indicatori_evolutivi_*.mat piu' recente della cartella
%  dei risultati. Servono tabella_gruppi.m, tabella_latex.m (cartella
%  indicatori) e salva_figura.m (cartella comune).
% =========================================================================
clear; clc;
cartIndicatori = fileparts(mfilename('fullpath'));
radice = fileparts(cartIndicatori);                         % cartella principale
addpath(fullfile(radice, 'comune'), cartIndicatori);

%% 1) Scelte -------------------------------------------------------------------------
cartella = fullfile(radice, 'risultati');
fileMat  = '';                  % '' = il file Indicatori_evolutivi_*.mat piu' recente
scalo    = 'Roma';              % scalo di cui fare tabelle e grafici
indicatoriFigura = {'n', 'NOS', 'SP', 'HI_rel'};    % pannelli (in quest'ordine)
figureSingole = true;           % true = anche una figura per ogni indicatore
formati  = {'.png'};            % formati delle figure (.png a 300 dpi)
virgola  = true;                % true = virgola decimale sulle etichette degli assi
alfa     = 0.05;                % livello dei test (dopo la correzione di Holm)
mostraMedia = true;             % true = rombo bianco sulla media in ogni box
coloriBase = [0.000 0.447 0.741; 0.850 0.325 0.098; 0.929 0.694 0.125; ...
              0.494 0.184 0.556; 0.466 0.674 0.188; 0.301 0.745 0.933];
% nome lungo (assi delle figure singole) e verso di ogni indicatore:
% +1 = piu' alto e' meglio, -1 = piu' basso e' meglio, 0 = nessun verso
etichette = struct('n', 'Numero di soluzioni n', 'ND', 'Soluzioni non dominate ND', ...
                   'NOS', 'NOS', 'Quota', 'Quota', 'SP', 'Spaziatura SP', ...
                   'HV', 'Ipervolume HV', 'HI_rel', 'HI_{rel}');
verso = struct('n', 0, 'ND', 1, 'NOS', 1, 'Quota', 1, 'SP', -1, 'HV', 1, 'HI_rel', 1);

%% 2) Lettura ------------------------------------------------------------------------
if isempty(fileMat)
    L = dir(fullfile(cartella, 'Indicatori_evolutivi_*.mat'));
    if isempty(L), error('Nessun file Indicatori_evolutivi_*.mat in %s.', cartella); end
    [~, u] = max([L.datenum]);
    fileMat = fullfile(cartella, L(u).name);
end
S = load(fileMat, 'ind', 'impostazioni');
imp = S.impostazioni;
g = find(strcmpi({S.ind.scalo}, scalo), 1);
if isempty(g)
    error('Lo scalo %s non e'' nel file %s (scali presenti: %s).', scalo, fileMat, ...
          strjoin({S.ind.scalo}, ', '));
end
d = S.ind(g);
nomeScalo = d.scalo;
nomi = d.nomiMetodi(:)';  J = numel(nomi);
col  = d.colonne(:)';     K = numel(col);
semi = double(d.semi(:)');  nS = numel(semi);
V = d.V;                    % J x K x nS
E = d.E;                    % J x J x nS
colori = coloriBase(mod((1:J) - 1, size(coloriBase, 1)) + 1, :);
fprintf('Risultati letti da %s\nScalo %s: %d metodi, %d semi\n', fileMat, nomeScalo, J, nS);

istante = datestr(now, 'yyyymmdd_HHMMSS');                             %#ok<TNOW1,DATST>
cartOut = fullfile(cartella, ['Grafici_tabelle_evolutivi_' nomeScalo '_' istante]);   % cartella finale
cartLav = fullfile(tempdir, ['ASAP_Grafici_tabelle_evolutivi_' nomeScalo '_' istante]);   % di lavoro
mkdir(cartLav);
fprintf('Cartella di lavoro temporanea: %s\n', cartLav);
fileX   = fullfile(cartLav, ['Tabelle_evolutivi_' nomeScalo '.xlsx']);
fileTex = fullfile(cartLav, ['Tabelle_evolutivi_' nomeScalo '.tex']);
% nomi dei metodi da usare nei nomi dei file (solo lettere e cifre)
if isfield(d, 'metodi'), codici = cellfun(@nome_file, cellstr(d.metodi(:)'), 'UniformOutput', false);
else, codici = cellfun(@nome_file, nomi, 'UniformOutput', false); end

% medie, deviazioni standard e quartili sui semi
M  = mean(V, 3, 'omitnan');           D  = std(V, 0, 3, 'omitnan');
Q  = nan(J, K, 3);
for j = 1:J
    for k = 1:K
        Q(j, k, :) = percentile(squeeze(V(j, k, :)), [25 50 75]);
    end
end
Me = mean(E, 3, 'omitnan');           De = std(E, 0, 3, 'omitnan');
Meglio = nan(J);
for i = 1:J
    for j = 1:J
        if i == j, continue; end
        eij = squeeze(E(i, j, :));  eji = squeeze(E(j, i, :));
        ok = isfinite(eij) & isfinite(eji);
        Meglio(i, j) = mean(eij(ok) < eji(ok));
    end
end

% ipervolume Monte Carlo: errore standard massimo (per le didascalie)
usaMC = isfield(d, 'metodoHV') && any(strcmp(d.metodoHV(:), 'montecarlo'));
errMC = 0;
if usaMC && isfield(d, 'HVerr'), errMC = max(d.HVerr(:)); end

%% 3) Test di Wilcoxon a coppie ---------------------------------------------------------
indicatoriTest = {'ND', 'NOS', 'Quota', 'SP', 'HV', 'I_eps'};
appaiato = struct('n', false, 'ND', true, 'NOS', true, 'Quota', true, ...
                  'SP', false, 'HV', false, 'HI_rel', false);
coppie = nchoosek(1:J, 2);  P = size(coppie, 1);
T = numel(indicatoriTest);
pval = nan(P, T);  segno = zeros(P, T);       % segno: +1 = A migliore, -1 = B migliore
for t = 1:T
    nome = indicatoriTest{t};
    for c = 1:P
        a = coppie(c, 1);  b = coppie(c, 2);
        if strcmp(nome, 'I_eps')
            x = squeeze(E(a, b, :));  y = squeeze(E(b, a, :));
            dd = y - x;                          % > 0: A copre B meglio di quanto B copra A
            [pval(c, t), segno(c, t)] = ranghi_con_segno(dd);
        else
            k = find(strcmp(col, nome), 1);
            x = squeeze(V(a, k, :));  y = squeeze(V(b, k, :));
            if appaiato.(nome)
                [pval(c, t), s] = ranghi_con_segno(x - y);
            else
                [pval(c, t), s] = somma_ranghi(x, y);
            end
            segno(c, t) = s * verso.(nome);      % s > 0: A ha valori piu' alti
        end
    end
    pval(:, t) = holm(pval(:, t));
end
esito = segno .* (pval < alfa);                  % +1, -1, 0

%% 4) Tabelle Excel ----------------------------------------------------------------------
if exist(fileX, 'file') == 2, delete(fileX); end
M3 = reshape(M, J, 1, K);  D3 = reshape(D, J, 1, K);
writecell(tabella_gruppi('Metodo', nomi, {nomeScalo}, col, M3, D3), fileX, 'Sheet', 'Indicatori');

C = cell(2 + 3 * J, 1 + K);
C(1, :) = [{'Metodo'}, col];
r0 = 1;
for j = 1:J
    C(r0 + 1, :) = [{[nomi{j} ' - mediana']}, num2cell(Q(j, :, 2))];
    C(r0 + 2, :) = [{'  primo quartile'},      num2cell(Q(j, :, 1))];
    C(r0 + 3, :) = [{'  terzo quartile'},      num2cell(Q(j, :, 3))];
    r0 = r0 + 3;
end
writecell(C(1:r0, :), fileX, 'Sheet', 'Mediane');

intest = 'A (riga) \ B (colonna)';
writecell(tabella_gruppi(intest, nomi, {nomeScalo}, nomi, reshape(Me, J, 1, J), ...
          reshape(De, J, 1, J)), fileX, 'Sheet', 'Epsilon');
writecell(tabella_gruppi(intest, nomi, {nomeScalo}, nomi, reshape(Meglio, J, 1, J)), ...
          fileX, 'Sheet', 'Epsilon meglio');

C = cell(1 + P, 1 + 2 * T);
C{1, 1} = 'Coppia (A - B)';
for t = 1:T
    C{1, 1 + 2 * t - 1} = [indicatoriTest{t} ' p (Holm)'];
    C{1, 1 + 2 * t}     = [indicatoriTest{t} ' esito'];
end
for c = 1:P
    C{1 + c, 1} = [nomi{coppie(c, 1)} ' - ' nomi{coppie(c, 2)}];
    for t = 1:T
        C{1 + c, 1 + 2 * t - 1} = pval(c, t);
        C{1 + c, 1 + 2 * t}     = simbolo(esito(c, t));
    end
end
writecell(C, fileX, 'Sheet', 'Test');

C = cell(1 + J * nS, 2 + K + 1);
C(1, :) = [{'Metodo', 'Seme'}, col, {'HVerr'}];
r0 = 1;
for j = 1:J
    for h = 1:nS
        r0 = r0 + 1;
        C(r0, :) = [nomi(j), {semi(h)}, num2cell(squeeze(V(j, :, h))), {campo(d, 'HVerr', j, h)}];
    end
end
writecell(C, fileX, 'Sheet', 'Valori per seme');
fprintf('Tabelle Excel scritte.\n');

%% 5) Tabelle LaTeX ----------------------------------------------------------------------
fid = fopen(fileTex, 'w');
if fid < 0, error('Impossibile scrivere %s', fileTex); end
fprintf(fid, '%% Tabelle prodotte da grafici_tabelle_evolutivi.m da %s\n\n', strrep(fileMat, '\', '/'));
colTex = col;
colTex(strcmp(col, 'n'))      = {'$n$'};
colTex(strcmp(col, 'HI_rel')) = {'$HI_{\mathrm{rel}}$'};
cifre = [1 1 3 3 4 4 4];
if K ~= numel(cifre), cifre = 4 * ones(1, K); end
versoTab = zeros(1, K);
for k = 1:K
    if isfield(verso, col{k}) && verso.(col{k}) > 0, versoTab(k) = 1; end
end
testoMC = '';
if usaMC && isfield(imp, 'nCampioni')
    testoMC = sprintf([' HV e $HI_{\\mathrm{rel}}$ sono stimati con il metodo Monte Carlo ' ...
                       '(%s campioni; errore standard al pi\\`u %s).'], ...
                      migliaia(imp.nCampioni), strrep(sprintf('%.4f', errMC), '.', ','));
end
tabella_latex(fid, sprintf(['Indicatori dei metodi evolutivi a %s: media sui %d semi e, tra parentesi, ' ...
              'deviazione standard. ND, NOS e Quota sono calcolati, per ogni seme, sull''unione degli ' ...
              'archivi dei metodi confrontati.%s'], nomeScalo, nS, testoMC), ...
              ['tab:indicatori_evolutivi_' lower(nomeScalo)], 'Metodo', nomi, {nomeScalo}, colTex, ...
              M3, D3, cifre, versoTab, 'righe');
tabella_latex(fid, sprintf(['Indicatore $\\varepsilon$-binario a %s: media sui semi di ' ...
              '$I_\\varepsilon(A_s, B_s)$ (A = riga, B = colonna) e, tra parentesi, deviazione standard. ' ...
              'Valori piccoli: A copre bene B.'], nomeScalo), ...
              ['tab:epsilon_evolutivi_' lower(nomeScalo)], '$A \backslash B$', nomi, {nomeScalo}, nomi, ...
              reshape(Me, J, 1, J), reshape(De, J, 1, J), 4 * ones(1, J), zeros(1, J), 'righe');
latex_test(fid, nomeScalo, nomi, coppie, indicatoriTest, pval, esito, alfa, nS);
fclose(fid);
fprintf('Tabelle LaTeX scritte.\n');

%% 6) Figure -----------------------------------------------------------------------------
quali = indicatoriFigura(ismember(indicatoriFigura, col));
% figura a pannelli
nq = numel(quali);  nc = min(3, nq);
if nq == 4, nc = 2; end                       % 4 pannelli: 2 sopra e 2 sotto
nr = ceil(nq / nc);
fig = figure('Units', 'centimeters', 'Position', [2 2 16 5.2 * nr + 0.6]);
tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'compact', 'Padding', 'compact');
for q = 1:nq
    ax = nexttile(tl);
    pannello(ax, V(:, strcmp(col, quali{q}), :), nomi, colori, mostraMedia, virgola);
    title(ax, titolo(quali{q}, verso), 'FontWeight', 'normal', 'Interpreter', 'tex');
end
salva(fig, fullfile(cartLav, ['Indicatori_' nomeScalo]), formati);
close(fig);
% una figura per indicatore
if figureSingole
    for q = 1:nq
        fig = figure('Units', 'centimeters', 'Position', [2 2 9 7]);
        ax = axes(fig);
        pannello(ax, V(:, strcmp(col, quali{q}), :), nomi, colori, mostraMedia, virgola);
        ylabel(ax, etichette.(quali{q}), 'Interpreter', 'tex');
        salva(fig, fullfile(cartLav, ['Box_' quali{q} '_' nomeScalo]), formati);
        close(fig);
    end
end
% mappa di I_eps
fig = mappa_epsilon(Me, De, nomi, virgola);
salva(fig, fullfile(cartLav, ['Epsilon_mappa_' nomeScalo]), formati);
close(fig);
% I_eps a coppie, seme per seme
fig = coppie_epsilon(E, coppie, nomi, colori, virgola);
salva(fig, fullfile(cartLav, ['Epsilon_coppie_' nomeScalo]), formati);
close(fig);
for c = 1:P                                   % ogni riquadro in una figura a parte
    a = coppie(c, 1);  b = coppie(c, 2);
    fig = figure('Units', 'centimeters', 'Position', [2 2 8.5 8.5]);
    ax = axes(fig);
    disegna_coppia(ax, squeeze(E(a, b, :)), squeeze(E(b, a, :)), nomi{a}, nomi{b}, ...
                   colori(a, :), colori(b, :), virgola);
    salva(fig, fullfile(cartLav, sprintf('Epsilon_coppia_%s_%s_%s', codici{a}, codici{b}, nomeScalo)), formati);
    close(fig);
end
% spostamento nella cartella dei risultati
movefile(cartLav, cartOut);
fprintf('Tabelle e figure in %s\n', cartOut);

%% 7) Riepilogo in console ---------------------------------------------------------------
fprintf('\n%-10s', 'Metodo');  fprintf('%16s', col{:});  fprintf('\n');
for j = 1:J
    fprintf('%-10s', nomi{j});
    for k = 1:K, fprintf('%16s', sprintf('%.4g (%.2g)', M(j, k), D(j, k))); end
    fprintf('\n');
end
fprintf('\nTest di Wilcoxon (Holm, alfa = %g): + A migliore, - A peggiore, = non significativo\n', alfa);
fprintf('%-22s', 'Coppia A - B');  fprintf('%10s', indicatoriTest{:});  fprintf('\n');
for c = 1:P
    fprintf('%-22s', [nomi{coppie(c, 1)} ' - ' nomi{coppie(c, 2)}]);
    for t = 1:T, fprintf('%10s', sprintf('%s %.3g', simbolo(esito(c, t)), pval(c, t))); end
    fprintf('\n');
end
if usaMC
    fprintf('\nIpervolume Monte Carlo: errore standard massimo %.5f; deviazioni standard sui semi:', errMC);
    fprintf(' %.5f', D(:, strcmp(col, 'HV')));  fprintf('\n');
end

%% =========================================================================================
%  Funzioni locali
%  =========================================================================================
function pannello(ax, Vk, nomi, colori, mostraMedia, virgola)
% Un box per metodo (a sinistra della posizione) e i valori dei semi (a destra).
    J = numel(nomi);
    hold(ax, 'on');
    tutti = [];
    for j = 1:J
        y = squeeze(Vk(j, 1, :));  y = y(isfinite(y));
        tutti = [tutti; y]; %#ok<AGROW>
        nuvola(ax, j, y, colori(j, :), mostraMedia);
    end
    set(ax, 'XLim', [0.45, J + 0.55], 'XTick', 1:J, 'XTickLabel', nomi, 'TickLength', [0 0], ...
        'Box', 'on', 'FontSize', 9, 'Layer', 'top');
    ax.YGrid = 'on';  ax.GridLineStyle = '--';  ax.GridAlpha = 0.25;
    if ~isempty(tutti)
        lo = min(tutti);  hi = max(tutti);  amp = hi - lo;
        if amp == 0, amp = max(abs(hi), 1) * 0.02; end
        ylim(ax, [lo - 0.08 * amp, hi + 0.08 * amp]);
    end
    etichette_y(ax, virgola);
    hold(ax, 'off');
end

function nuvola(ax, x, y, colore, mostraMedia)
% Box di Tukey spostato a sinistra di x e punti sparpagliati a destra di x.
    if isempty(y), return; end
    scuro = 0.6 * colore;
    xb = x - 0.17;  w = 0.22;                      % centro e larghezza del box
    q = percentile(y, [25 50 75]);
    di = q(3) - q(1);
    basso = min(y(y >= q(1) - 1.5 * di));
    alto  = max(y(y <= q(3) + 1.5 * di));
    plot(ax, [xb xb], [basso q(1)], '-', 'Color', scuro, 'LineWidth', 0.9);
    plot(ax, [xb xb], [q(3) alto],  '-', 'Color', scuro, 'LineWidth', 0.9);
    plot(ax, xb + [-w w] / 4, [basso basso], '-', 'Color', scuro, 'LineWidth', 0.9);
    plot(ax, xb + [-w w] / 4, [alto alto],   '-', 'Color', scuro, 'LineWidth', 0.9);
    patch(ax, xb + [-w w w -w] / 2, [q(1) q(1) q(3) q(3)], colore, ...
          'FaceAlpha', 0.35, 'EdgeColor', scuro, 'LineWidth', 0.9);
    plot(ax, xb + [-w w] / 2, [q(2) q(2)], '-', 'Color', scuro, 'LineWidth', 1.8);
    if mostraMedia
        plot(ax, xb, mean(y), 'd', 'MarkerSize', 4.5, 'MarkerFaceColor', 'w', ...
             'MarkerEdgeColor', scuro, 'LineWidth', 0.8);
    end
    n = numel(y);
    sposta = 0.05 + 0.24 * mod((1:n)' * 0.6180339887, 1);   % deterministico
    scatter(ax, x + sposta, y, 12, colore, 'filled', 'MarkerFaceAlpha', 0.55, ...
            'MarkerEdgeColor', scuro, 'MarkerEdgeAlpha', 0.6, 'LineWidth', 0.4);
end

function fig = mappa_epsilon(Me, De, nomi, virgola)
% Mappa di colore della media di I_eps(A, B), con media e deviazione standard.
    J = numel(nomi);
    fig = figure('Units', 'centimeters', 'Position', [2 2 11 8.5]);
    ax = axes(fig);
    im = imagesc(ax, Me);
    set(im, 'AlphaData', double(isfinite(Me)));
    hold(ax, 'on');
    for i = 1:J                                    % diagonale in grigio
        rectangle(ax, 'Position', [i - 0.5, i - 0.5, 1, 1], 'FaceColor', [0.85 0.85 0.85], ...
                  'EdgeColor', 'none');
    end
    massimo = max(Me(isfinite(Me)));
    if isempty(massimo) || massimo <= 0, massimo = 1; end
    clim(ax, [0 massimo]);
    t = linspace(0, 1, 256)';
    colormap(ax, (1 - t) * [1 1 1] + t * [0.13 0.40 0.67]);
    cb = colorbar(ax);  cb.Label.String = 'media di I_\epsilon(A, B)';
    for i = 1:J
        for j = 1:J
            if i == j || ~isfinite(Me(i, j)), continue; end
            s = sprintf('%.3f\n(%.3f)', Me(i, j), De(i, j));
            if virgola, s = strrep(s, '.', ','); end
            if Me(i, j) > 0.6 * massimo, ct = 'w'; else, ct = 'k'; end
            text(ax, j, i, s, 'HorizontalAlignment', 'center', 'FontSize', 9, 'Color', ct);
        end
    end
    set(ax, 'XTick', 1:J, 'XTickLabel', nomi, 'YTick', 1:J, 'YTickLabel', nomi, ...
        'TickLength', [0 0], 'FontSize', 9, 'Box', 'on');
    xlabel(ax, 'B');  ylabel(ax, 'A');
    axis(ax, 'square');  xlim(ax, [0.5, J + 0.5]);  ylim(ax, [0.5, J + 0.5]);
    hold(ax, 'off');
    if virgola, etichette_barra(cb); end
end

function fig = coppie_epsilon(E, coppie, nomi, colori, virgola)
% Per ogni coppia (A, B): un punto per seme, I_eps(A, B) in ascissa, I_eps(B, A) in ordinata.
    P = size(coppie, 1);
    fig = figure('Units', 'centimeters', 'Position', [2 2 5.6 * P + 0.6 6.4]);
    tl = tiledlayout(fig, 1, P, 'TileSpacing', 'compact', 'Padding', 'compact');
    for c = 1:P
        a = coppie(c, 1);  b = coppie(c, 2);
        ax = nexttile(tl);
        disegna_coppia(ax, squeeze(E(a, b, :)), squeeze(E(b, a, :)), nomi{a}, nomi{b}, ...
                       colori(a, :), colori(b, :), virgola);
    end
end

function disegna_coppia(ax, x, y, nomeA, nomeB, coloreA, coloreB, virgola)
% Un riquadro: un punto per seme, x = I_eps(A, B) in ascissa, y = I_eps(B, A) in ordinata.
    ok = isfinite(x) & isfinite(y);  x = x(ok);  y = y(ok);
    hold(ax, 'on');
    hi = max([x; y; eps]) * 1.08;
    plot(ax, [0 hi], [0 hi], '--', 'Color', [0.5 0.5 0.5], 'LineWidth', 0.8);
    sopra = y > x;                                 % A copre B meglio di quanto B copra A
    scatter(ax, x(sopra),  y(sopra),  16, coloreA, 'filled', 'MarkerFaceAlpha', 0.7, ...
            'MarkerEdgeColor', 0.6 * coloreA);
    scatter(ax, x(~sopra), y(~sopra), 16, coloreB, 'filled', 'MarkerFaceAlpha', 0.7, ...
            'MarkerEdgeColor', 0.6 * coloreB);
    text(ax, 0.04 * hi, 0.95 * hi, sprintf('%s meglio: %d/%d', nomeA, nnz(sopra), numel(x)), ...
         'FontSize', 8, 'Color', 0.6 * coloreA, 'VerticalAlignment', 'top');
    text(ax, 0.96 * hi, 0.05 * hi, sprintf('%s meglio: %d/%d', nomeB, nnz(~sopra), numel(x)), ...
         'FontSize', 8, 'Color', 0.6 * coloreB, 'HorizontalAlignment', 'right', ...
         'VerticalAlignment', 'bottom');
    set(ax, 'XLim', [0 hi], 'YLim', [0 hi], 'Box', 'on', 'FontSize', 9, 'Layer', 'top');
    ax.XGrid = 'on';  ax.YGrid = 'on';  ax.GridLineStyle = '--';  ax.GridAlpha = 0.25;
    axis(ax, 'square');
    xlabel(ax, sprintf('I_\\epsilon(%s, %s)', nomeA, nomeB));
    ylabel(ax, sprintf('I_\\epsilon(%s, %s)', nomeB, nomeA));
    etichette_y(ax, virgola);  etichette_x(ax, virgola);
    hold(ax, 'off');
end

function s = nome_file(s)
% nome di un metodo utilizzabile in un nome di file (solo lettere e cifre)
    s = regexprep(char(s), '[^A-Za-z0-9]', '');
end

function latex_test(fid, scalo, nomi, coppie, indicatori, pval, esito, alfa, nS)
% Tabella LaTeX dei test: esito (+, -, =) e p-value corretto con Holm.
    P = size(coppie, 1);  T = numel(indicatori);
    intest = strrep(indicatori, 'I_eps', '$I_\varepsilon$');
    fprintf(fid, '\\begin{table}[htbp]\n\\centering\n\\small\\setlength{\\tabcolsep}{4pt}\n');
    fprintf(fid, ['\\caption{Test di Wilcoxon sui %d semi a %s (somma dei ranghi per SP e HV, ranghi con ' ...
                  'segno, appaiati per seme, per ND, NOS, Quota e $I_\\varepsilon$), con la correzione di ' ...
                  'Holm sulle coppie. $+$: A significativamente migliore di B; $-$: peggiore; $=$: ' ...
                  'differenza non significativa al livello %s. Tra parentesi il $p$-value corretto.}' ...
                  '\\label{tab:test_evolutivi_%s}\n'], nS, scalo, strrep(sprintf('%g', alfa), '.', ','), ...
                  lower(scalo));
    fprintf(fid, '\\resizebox{\\ifdim\\width>\\textwidth\\textwidth\\else\\width\\fi}{!}{%%\n');
    fprintf(fid, '\\begin{tabular}{l%s}\n\\toprule\n', repmat('c', 1, T));
    fprintf(fid, 'A -- B');  fprintf(fid, ' & %s', intest{:});  fprintf(fid, ' \\\\\n\\midrule\n');
    for c = 1:P
        fprintf(fid, '%s -- %s', nomi{coppie(c, 1)}, nomi{coppie(c, 2)});
        for t = 1:T
            fprintf(fid, ' & $%s$ (%s)', simbolo(esito(c, t)), testo_p(pval(c, t)));
        end
        fprintf(fid, ' \\\\\n');
    end
    fprintf(fid, '\\bottomrule\n\\end{tabular}%%\n}\n\\end{table}\n\n');
end

function [p, s] = somma_ranghi(x, y)
% Test di Wilcoxon della somma dei ranghi (Mann-Whitney), bilaterale,
% approssimazione normale con correzione per i pareggi e per la continuita'.
% s = +1 se x tende ad avere valori piu' alti di y, -1 se piu' bassi, 0 se pari.
    x = x(isfinite(x));  y = y(isfinite(y));
    nx = numel(x);  ny = numel(y);  N = nx + ny;
    if nx == 0 || ny == 0, p = NaN; s = 0; return; end
    [r, tie] = ranghi([x(:); y(:)]);
    W = sum(r(1:nx));
    mu = nx * (N + 1) / 2;
    v = nx * ny / 12 * ((N + 1) - tie / (N * (N - 1)));
    dW = W - mu;
    if v <= 0, p = 1; s = 0; return; end
    z = (dW - 0.5 * sign(dW)) / sqrt(v);
    p = min(1, erfc(abs(z) / sqrt(2)));
    s = sign(dW);
end

function [p, s] = ranghi_con_segno(dd)
% Test di Wilcoxon dei ranghi con segno sulle differenze dd, bilaterale,
% approssimazione normale con correzione per i pareggi e per la continuita';
% le differenze nulle vengono scartate. s = segno della somma dei ranghi.
    dd = dd(isfinite(dd));
    dd = dd(abs(dd) > 1e-12);
    n = numel(dd);
    if n == 0, p = 1; s = 0; return; end
    [r, tie] = ranghi(abs(dd(:)));
    Wp = sum(r(dd > 0));
    mu = n * (n + 1) / 4;
    v = n * (n + 1) * (2 * n + 1) / 24 - tie / 48;
    dW = Wp - mu;
    if v <= 0, p = 1; s = 0; return; end
    z = (dW - 0.5 * sign(dW)) / sqrt(v);
    p = min(1, erfc(abs(z) / sqrt(2)));
    s = sign(dW);
end

function [r, tie] = ranghi(v)
% Ranghi medi (pareggi con il rango medio) e somma di t^3 - t sui gruppi di pareggi.
    [vs, ord] = sort(v(:));
    n = numel(vs);  r = zeros(n, 1);  tie = 0;
    i = 1;
    while i <= n
        j = i;
        while j < n && vs(j + 1) == vs(i), j = j + 1; end
        r(ord(i:j)) = (i + j) / 2;
        t = j - i + 1;  tie = tie + t^3 - t;
        i = j + 1;
    end
end

function q = holm(p)
% Correzione di Holm-Bonferroni dei p-value p (NaN ignorati).
    q = p;  ok = find(isfinite(p));  m = numel(ok);
    if m == 0, return; end
    [ps, ord] = sort(p(ok));
    adj = min(1, (m:-1:1)' .* ps(:));
    adj = cummax(adj);
    q(ok(ord)) = adj;
end

function s = simbolo(e)
    if e > 0, s = '+'; elseif e < 0, s = '-'; else, s = '='; end
end

function s = testo_p(p)
    if ~isfinite(p), s = '--';
    elseif p < 0.001, s = '$<$0,001';
    else, s = strrep(sprintf('%.3f', p), '.', ',');
    end
end

function s = titolo(nome, verso)
% Titolo del pannello con la freccia del verso migliore.
    t = strrep(nome, 'HI_rel', 'HI_{rel}');
    if isfield(verso, nome) && verso.(nome) > 0, s = [t '  (\uparrow)'];
    elseif isfield(verso, nome) && verso.(nome) < 0, s = [t '  (\downarrow)'];
    else, s = t;
    end
end

function etichette_y(ax, virgola)
    ax.YAxis.Exponent = 0;
    tk = ax.YTick;
    ax.YTick = tk;  ax.YTickLabel = formatta(tk, virgola);
end

function etichette_x(ax, virgola)
    ax.XAxis.Exponent = 0;
    tk = ax.XTick;
    ax.XTick = tk;  ax.XTickLabel = formatta(tk, virgola);
end

function etichette_barra(cb)
    tk = cb.Ticks;
    cb.Ticks = tk;  cb.TickLabels = formatta(tk, true);
end

function c = formatta(tk, virgola)
% Etichette dei tick con il numero di decimali adatto al passo e la virgola decimale.
    if numel(tk) >= 2, passo = min(diff(tk)); else, passo = max(abs(tk)); end
    if ~isfinite(passo) || passo <= 0, passo = 1; end
    dec = max(0, ceil(-log10(passo) - 1e-9));
    c = cell(size(tk));
    for i = 1:numel(tk)
        v = round(tk(i), dec);
        if v == 0, v = 0; end                       % evita -0
        s = sprintf('%.*f', dec, v);
        if virgola, s = strrep(s, '.', ','); end
        c{i} = s;
    end
end

function s = migliaia(x)
% Intero con lo spazio sottile come separatore delle migliaia (LaTeX).
    s = sprintf('%d', round(x));
    k = numel(s) - 3;
    while k > 0
        s = [s(1:k) '\,' s(k+1:end)];
        k = k - 3;
    end
end

function v = campo(d, nome, j, h)
    if isfield(d, nome), v = d.(nome)(j, h); else, v = NaN; end
end

function q = percentile(y, p)
% percentili p (in %) dei valori y, come prctile (interpolazione sui punti (i - 0,5)/n)
    y = sort(y(isfinite(y)));  n = numel(y);
    if n == 0, q = nan(size(p)); return; end
    if n == 1, q = repmat(y, size(p)); return; end
    pos = 100 * ((1:n)' - 0.5) / n;
    q = interp1(pos, y, min(max(p, pos(1)), pos(end)));
end

function salva(fig, base, formati)
    for f = 1:numel(formati)
        salva_figura(fig, [base formati{f}]);
    end
end

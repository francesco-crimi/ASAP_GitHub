%% ========================================================================
%  GRAFICI_TABELLE_TUTTI
%  Tabelle e grafici dai risultati di main_indicatori_tutti.m
%  (file Indicatori_tutti_<data_ora>.mat): confronto tra scalarizzazioni
%  (Chebyshev aumentato, epsilon-vincoli, ...) e metodi evolutivi.
%  I grafici hanno lo stesso aspetto di quelli di grafici_tabelle_evolutivi.m
%  (Roma): un pannello per indicatore, colori fissi per metodo, virgola
%  decimale, PNG a 300 dpi.
%  Ogni confronto e' fatto due volte, prima con le scalarizzazioni
%  rappresentate da A_ott (solo ottimi certificati), poi da A_5% (ottimi
%  oppure gap entro la tolleranza): vedi livelliUsati.
%
%  PRODUCE, tutto nella stessa cartella risultati/Grafici_tabelle_tutti_<data_ora>/:
%    Tabelle_indicatori_tutti.xlsx   (solo dati, un foglio per tabella)
%      'Indicatori A_ott', 'Indicatori A_5%'
%          media sui semi (e, nella riga sotto, deviazione standard) di
%          indicatori di indicatoriTabella (predefiniti n, NOS, SP,
%          HI_rel); righe = metodi, gruppi di colonne = scali. Per i metodi
%          deterministici n, SP e HI_rel sono un valore unico (nessuna
%          deviazione standard).
%      'Epsilon A_ott', ...           media sui semi di I_eps(A_s, B_s)
%          (A = riga, B = colonna) e deviazione standard
%      'Meglio A_ott', ...            frazione dei semi con I_eps(A_s, B_s) < I_eps(B_s, A_s) - tolPari
%      'Pari A_ott', ...              frazione dei semi con |I_eps(A_s, B_s) - I_eps(B_s, A_s)| <= tolPari
%      'Sensibilita'                  scalarizzazioni negli insiemi A_ott e A_5%
%      'Sottoproblemi'                esiti dei sottoproblemi delle scalarizzazioni
%    Tabelle_indicatori_tutti.tex    le stesse tabelle in LaTeX (tabella_latex.m;
%                                    servono booktabs e graphicx)
%    Per ogni scalo <S> e ogni insieme <L> delle scalarizzazioni
%    (<L> = ott, tol, cioe' A_ott, A_5%), in .png:
%    Indicatori_<S>_<L>        un pannello per indicatore, asse verticale
%                              proprio di ogni pannello; per ogni metodo:
%                                - stocastico: box (a sinistra) e valori dei
%                                  semi (a destra), rombo bianco = media;
%                                - deterministico (es. Chebyshev): nessun box;
%                                  stella = valore unico (n, SP, HI_rel), oppure
%                                  valori dei semi con una linea sulla media
%                                  (NOS, che dipende dai metodi
%                                  stocastici con cui e' confrontato);
%                                - insieme vuoto in tutti i semi (es. A_ott di
%                                  Chebyshev a Catania): il metodo non compare
%                                  in nessuna figura di quell'insieme
%                                  (Indicatori, Box, Epsilon_mappa,
%                                  Epsilon_coppie); compare solo nelle tabelle
%    Indicatori_evolutivi_<S>_<L>  la stessa figura con i soli metodi
%                              evolutivi (NSGA-II, MOEA/D, SMS-EMOA). NOS
%                              resta quello del confronto con tutti
%                              i metodi (unione che comprende anche le
%                              scalarizzazioni); per il confronto tra i soli
%                              evolutivi: main_indicatori_evolutivi.m
%    Box_<indicatore>_<S>_<L>  lo stesso, un indicatore per figura
%    Epsilon_mappa_<S>_<L>     mappa di colore della media di I_eps(A_s, B_s),
%                              con media e deviazione standard
%    Epsilon_coppie_<S>_<L>    per ogni coppia di metodi (non entrambi
%                              deterministici), un punto per seme:
%                              I_eps(A_s, B_s) in ascissa e I_eps(B_s, A_s) in
%                              ordinata; sopra la diagonale A copre B meglio
%                              di quanto B copra A; i pareggi (scarto entro
%                              tolPari) sono in grigio e contati a parte
%    Epsilon_coppia_<A>_<B>_<S>_<L>  ogni riquadro di Epsilon_coppie in una
%                              figura a parte
%
%  CARTELLA DI LAVORO. I file vengono scritti in una cartella temporanea
%  (tempdir) e spostati in risultati/ solo alla fine: un'esecuzione
%  interrotta da un errore non lascia in risultati/ cartelle incomplete
%  (ad esempio con il solo file .tex).
%
%  COME SI USA: eseguire dopo main_indicatori_tutti.m. Con fileMat = '' si
%  usa il file Indicatori_tutti_*.mat piu' recente della cartella dei
%  risultati. Servono tabella_gruppi.m, tabella_latex.m (cartella
%  indicatori) e salva_figura.m (cartella comune).
% =========================================================================
clear; clc;
cartIndicatori = fileparts(mfilename('fullpath'));
radice = fileparts(cartIndicatori);
addpath(fullfile(radice, 'comune'), cartIndicatori);

%% 1) Scelte -------------------------------------------------------------------------
cartella = fullfile(radice, 'risultati');
fileMat  = '';              % '' = il file Indicatori_tutti_*.mat piu' recente
indicatoriFigura = {'n', 'NOS', 'SP', 'HI_rel'};     % pannelli (in quest'ordine)
indicatoriTabella = {'n', 'NOS', 'SP', 'HI_rel'};    % colonne delle tabelle Excel e LaTeX
                                                         % (tra n, ND, NOS, Quota, SP, HV, HI_rel)
tolPari = 1e-9;             % |I_eps(A,B) - I_eps(B,A)| <= tolPari: pareggio (non "meglio")
livelliUsati = {'ott', 'tol'};   % insiemi delle scalarizzazioni, nell'ordine dei confronti
                                 % (tabelle e figure): 'ott' = A_ott, 'tol' = A_5%, 'all' = A_all
figureSingole = true;       % true = anche una figura per ogni indicatore
metodiEvolutivi = {'NSGA2', 'MOEAD', 'SMSEMOA'};   % metodi della figura Indicatori_evolutivi
coppieEpsilon = 'tutte';    % 'tutte' | 'scalarizzazioni' (coppie con almeno una
                            % scalarizzazione) | 'nessuna'
formati  = {'.png'};            % formati delle figure (.png a 300 dpi)
virgola  = true;                % true = virgola decimale sulle etichette degli assi
mostraMedia = true;             % true = rombo bianco sulla media in ogni box
% colore e nome di ogni metodo nelle figure (per NSGA-II, MOEA/D e SMS-EMOA
% gli stessi colori di grafici_tabelle_evolutivi.m)
coloriMetodo = struct('NSGA2', [0.000 0.447 0.741], 'MOEAD', [0.850 0.325 0.098], ...
                      'SMSEMOA', [0.929 0.694 0.125], 'Chebyshev', [0.494 0.184 0.556], ...
                      'EpsVincoli', [0.466 0.674 0.188], 'SommaPesata', [0.301 0.745 0.933]);
coloriRiserva = [0.300 0.300 0.300; 0.635 0.078 0.184; 0.000 0.500 0.500];  % altri metodi
nomiFigura = struct('NSGA2', 'NSGA-II', 'MOEAD', 'MOEA/D', 'SMSEMOA', 'SMS-EMOA', ...
                    'Chebyshev', 'Chebyshev', 'EpsVincoli', '\epsilon-vincoli', ...
                    'SommaPesata', 'Somma pesata');
% nome lungo (assi delle figure singole) e verso di ogni indicatore:
% +1 = piu' alto e' meglio, -1 = piu' basso e' meglio, 0 = nessun verso
etichette = struct('n', 'Numero di soluzioni n', 'ND', 'Soluzioni non dominate ND', ...
                   'NOS', 'NOS', 'Quota', 'Quota', 'SP', 'Spaziatura SP', ...
                   'HV', 'Ipervolume HV', 'HI_rel', 'Ipervolume relativo HI_{rel}');
versoFig = struct('n', 0, 'ND', 1, 'NOS', 1, 'Quota', 1, 'SP', -1, 'HV', 1, 'HI_rel', 1);

%% 2) Lettura ------------------------------------------------------------------------
if isempty(fileMat)
    L = dir(fullfile(cartella, 'Indicatori_tutti_*.mat'));
    if isempty(L), error('Nessun file Indicatori_tutti_*.mat in %s.', cartella); end
    [~, u] = max([L.datenum]);
    fileMat = fullfile(cartella, L(u).name);
end
S = load(fileMat, 'ind', 'impostazioni');
ind = S.ind;  imp = S.impostazioni;
fprintf('Risultati letti da %s\n', fileMat);
istante = datestr(now, 'yyyymmdd_HHMMSS');                                    %#ok<TNOW1,DATST>
cartOut = fullfile(cartella, ['Grafici_tabelle_tutti_' istante]);   % cartella finale
cartLav = fullfile(tempdir, ['ASAP_Grafici_tabelle_tutti_' istante]);   % cartella di lavoro
mkdir(cartLav);
fprintf('Cartella di lavoro temporanea: %s\n', cartLav);
fileX   = fullfile(cartLav, 'Tabelle_indicatori_tutti.xlsx');
fileTex = fullfile(cartLav, 'Tabelle_indicatori_tutti.tex');

G = numel(ind);  scali = {ind.scalo};
colTutte = ind(1).colonne;
idxCol = zeros(1, 0);                       % colonne scelte, nell'ordine di indicatoriTabella
for t = 1:numel(indicatoriTabella)
    p = find(strcmp(colTutte, indicatoriTabella{t}), 1);
    if isempty(p), error('Indicatore sconosciuto in indicatoriTabella: %s', indicatoriTabella{t}); end
    idxCol(end + 1) = p;                    %#ok<SAGROW>
end
col = colTutte(idxCol);  K = numel(col);
livelli = ind(1).livelli;  nomiLiv = ind(1).nomiLivelli;
colUnari = find(ismember(col, {'n', 'SP', 'HV', 'HI_rel'}));   % propri del solo insieme A
texLiv = {'$A_{\mathrm{ott}}$', sprintf('$A_{%g\\%%}$', imp.tolRel), '$A_{\mathrm{all}}$'};
descrLiv = {' (solo ottimi certificati)', ' (ottimi o gap entro la tolleranza)', ' (tutte le soluzioni)'};
idxLiv = zeros(1, 0);                       % indici degli insiemi usati, nell'ordine scelto
for t = 1:numel(livelliUsati)
    p = find(strcmp(livelli, livelliUsati{t}), 1);
    if isempty(p), error('Insieme sconosciuto in livelliUsati: %s', livelliUsati{t}); end
    idxLiv(end + 1) = p;                    %#ok<SAGROW>
end

% metodi di tutti gli scali (ordine di prima comparsa) e posizione in ogni scalo
metodiU = {};  nomiU = {};  stocU = false(1, 0);  scalU = false(1, 0);
for g = 1:G
    for j = 1:numel(ind(g).metodi)
        if ~ismember(ind(g).metodi{j}, metodiU)
            metodiU{end+1} = ind(g).metodi{j};          %#ok<SAGROW>
            nomiU{end+1}   = ind(g).nomiMetodi{j};      %#ok<SAGROW>
            stocU(end+1)   = ind(g).stocastico(j);      %#ok<SAGROW>
            scalU(end+1)   = ind(g).scalarizzazione(j); %#ok<SAGROW>
        end
    end
end
J = numel(metodiU);
pos = zeros(G, J);
for g = 1:G
    for j = 1:J
        p = find(strcmp(ind(g).metodi, metodiU{j}), 1);
        if ~isempty(p), pos(g, j) = p; end
    end
end

%% 3) Tabelle Excel e LaTeX ----------------------------------------------------------------
if exist(fileX, 'file') == 2, delete(fileX); end
fid = fopen(fileTex, 'w');
if fid < 0, error('Impossibile scrivere %s', fileTex); end
fprintf(fid, '%% Tabelle prodotte da grafici_tabelle_tutti.m da %s\n\n', strrep(fileMat, '\', '/'));
texInd   = struct('n', '$n$', 'ND', '$ND$', 'NOS', '$NOS$', 'Quota', 'Quota', 'SP', '$SP$', ...
                  'HV', '$HV$', 'HI_rel', '$HI_{\mathrm{rel}}$');
cifreInd = struct('n', 1, 'ND', 1, 'NOS', 3, 'Quota', 3, 'SP', 4, 'HV', 4, 'HI_rel', 4);
versoInd = struct('n', 0, 'ND', 1, 'NOS', 1, 'Quota', 1, 'SP', 0, 'HV', 1, 'HI_rel', 1);  % 1 = piu' alto e' meglio
colTex = cell(1, K);  cifre = zeros(1, K);  verso = zeros(1, K);
for k = 1:K
    colTex{k} = texInd.(col{k});  cifre(k) = cifreInd.(col{k});  verso(k) = versoInd.(col{k});
end
% descrizione, per le didascalie, degli indicatori propri dell'insieme e di quelli che
% dipendono dall'unione con gli altri metodi
nomiUnari = elenco_tex(colTex(colUnari));
nomiUnione = elenco_tex(colTex(setdiff(1:K, colUnari)));
nomiTex = strrep(nomiU, '%', '\%');
for L = idxLiv
    % --- indicatori: media e deviazione standard ----------------------------------------
    M = nan(J, G, K);  D = nan(J, G, K);
    for g = 1:G
        for j = 1:J
            p = pos(g, j);
            if p == 0, continue; end
            M(j, g, :) = ind(g).media{L}(p, idxCol);
            D(j, g, :) = ind(g).ds{L}(p, idxCol);
            if ~stocU(j), D(j, g, colUnari) = NaN; end
        end
    end
    righe = nomiU;  righeTex = nomiTex;
    for j = 1:J
        if scalU(j), righe{j} = [righe{j} ' [' nomiLiv{L} ']'];  righeTex{j} = [righeTex{j} ', ' texLiv{L}]; end
        if ~stocU(j), righe{j} = [righe{j} ' *'];  righeTex{j} = [righeTex{j} '$^{*}$']; end
    end
    writecell(tabella_gruppi('Metodo', righe, scali, col, M, D), fileX, 'Sheet', ['Indicatori ' nomiLiv{L}]);
    didascalia = sprintf(['Confronto con le scalarizzazioni rappresentate da %s: media sui semi ' ...
                  'e, tra parentesi, deviazione standard.'], texLiv{L});
    if ~isempty(nomiUnari)
        didascalia = [didascalia ' $^{*}$ metodo deterministico: ' nomiUnari ' hanno un valore unico'];
        if ~isempty(nomiUnione)
            didascalia = [didascalia ', mentre ' nomiUnione ...
                          ternario(K - numel(colUnari) == 1, ' dipende', ' dipendono') ' dai metodi stocastici ' ...
                          'con cui \`e confrontato in ogni seme'];
        end
        didascalia = [didascalia '.'];
    end
    tabella_latex(fid, didascalia, ...
                  ['tab:indicatori_tutti_' livelli{L}], 'Metodo', righeTex, scali, colTex, M, D, ...
                  cifre, verso, 'righe');

    % --- indicatore epsilon: media, deviazione standard, frazione "meglio" ----------------
    % "meglio" e "pari" ricalcolati dai valori dei semi con la tolleranza tolPari:
    % differenze dell'ordine di 1e-17 (arrotondamento) contano come pareggi
    Me = nan(J, G, J);  De = nan(J, G, J);  Fm = nan(J, G, J);  Fp = nan(J, G, J);
    for g = 1:G
        for i = 1:J
            for j = 1:J
                pa = pos(g, i);  pb = pos(g, j);
                if pa == 0 || pb == 0 || i == j, continue; end
                Me(i, g, j) = ind(g).epsMedia{L}(pa, pb);
                De(i, g, j) = ind(g).epsDs{L}(pa, pb);
                [Fm(i, g, j), Fp(i, g, j)] = frazioni_meglio(squeeze(ind(g).E{L}(pa, pb, :)), ...
                                                             squeeze(ind(g).E{L}(pb, pa, :)), tolPari);
            end
        end
    end
    intest = 'A (riga) \ B (colonna)';
    writecell(tabella_gruppi(intest, righe, scali, righe, Me, De), fileX, 'Sheet', ['Epsilon ' nomiLiv{L}]);
    writecell(tabella_gruppi(intest, righe, scali, righe, Fm), fileX, 'Sheet', ['Meglio ' nomiLiv{L}]);
    writecell(tabella_gruppi(intest, righe, scali, righe, Fp), fileX, 'Sheet', ['Pari ' nomiLiv{L}]);
    tabella_latex(fid, sprintf(['Indicatore $\\varepsilon$-binario, confronto con %s: media sui semi di ' ...
                  '$I_\\varepsilon(A_s, B_s)$ (A = riga, B = colonna) e, tra parentesi, deviazione standard.'], ...
                  texLiv{L}), ['tab:epsilon_tutti_' livelli{L}], '$A \backslash B$', righeTex, scali, ...
                  righeTex, Me, De, 4 * ones(1, J), zeros(1, J), 'righe');
end

% --- sensibilita' alla tolleranza (scalarizzazioni) ---------------------------------------
jsc = find(scalU);
if ~isempty(jsc)
    idxSens = [1, idxCol + 1];              % 'sottoproblemi' e gli indicatori scelti
    colSens = ind(1).colonneSensibilita(idxSens);  KS = numel(colSens);
    R = numel(jsc) * numel(idxLiv);
    M = nan(R, G, KS);  D = nan(R, G, KS);  righe = cell(1, R);  righeTex = cell(1, R);
    r0 = 0;
    for j = jsc
        for L = idxLiv
            r0 = r0 + 1;
            righe{r0} = sprintf('%s [%s]%s', nomiU{j}, nomiLiv{L}, ternario(stocU(j), '', ' *'));
            righeTex{r0} = sprintf('%s, %s%s', nomiTex{j}, texLiv{L}, ternario(stocU(j), '', '$^{*}$'));
            for g = 1:G
                p = pos(g, j);
                if p == 0, continue; end
                M(r0, g, :) = ind(g).sensibilitaMedia(p, L, idxSens);
                D(r0, g, :) = ind(g).sensibilitaDs(p, L, idxSens);
                if ~stocU(j), D(r0, g, [1, colUnari + 1]) = NaN; end
            end
        end
    end
    writecell(tabella_gruppi('Metodo [insieme]', righe, scali, colSens, M, D), fileX, 'Sheet', 'Sensibilita');
    colSensTex = [{'Sottopr.'}, colTex];
    elenco = strcat(texLiv(idxLiv), descrLiv(idxLiv));
    if numel(elenco) > 1, elenco = [strjoin(elenco(1:end-1), ', ') ' e ' elenco{end}]; else, elenco = elenco{1}; end
    tabella_latex(fid, ['Sensibilit\`a delle scalarizzazioni alla tolleranza sul gap: ' elenco ...
                  '. Sottopr. = sottoproblemi del gruppo; ' ternario(isempty(nomiUnione), '', ...
                  [nomiUnione ' nel confronto dello stesso livello; ']) ...
                  'media sui semi e, tra parentesi, deviazione standard.'], ...
                  'tab:sensibilita_tolleranza', 'Metodo, insieme', righeTex, scali, colSensTex, M, D, ...
                  [1 cifre], zeros(1, KS), 'righe');

    % --- esiti dei sottoproblemi --------------------------------------------------------------
    colDiag = ind(1).colonneDiagnostica;  KD = numel(colDiag);
    M = nan(numel(jsc), G, KD);  D = nan(numel(jsc), G, KD);
    righe = nomiU(jsc);
    for t = 1:numel(jsc)
        j = jsc(t);
        if ~stocU(j), righe{t} = [righe{t} ' *']; end
        for g = 1:G
            p = pos(g, j);
            if p == 0, continue; end
            M(t, g, :) = mean(ind(g).diagnostica(p, :, :), 3, 'omitnan');
            if stocU(j), D(t, g, :) = std(ind(g).diagnostica(p, :, :), 0, 3, 'omitnan'); end
        end
    end
    writecell(tabella_gruppi('Metodo', righe, scali, colDiag, M, D), fileX, 'Sheet', 'Sottoproblemi');
end
fclose(fid);
fprintf('Tabelle Excel e LaTeX scritte.\n');

%% 4) Figure: per ogni scalo e ogni insieme delle scalarizzazioni -----------------------------
for g = 1:G
    d = ind(g);  nomeScalo = d.scalo;
    Jg = numel(d.metodi);
    nomiF = cell(1, Jg);  colF = zeros(Jg, 3);
    for j = 1:Jg
        nomiF{j} = valore(nomiFigura, d.metodi{j}, d.nomiMetodi{j});
        colF(j, :) = valore(coloriMetodo, d.metodi{j}, coloriRiserva(mod(j - 1, size(coloriRiserva, 1)) + 1, :));
    end
    stocF = logical(d.stocastico(:)');  scalF = logical(d.scalarizzazione(:)');
    quali = indicatoriFigura(ismember(indicatoriFigura, d.colonne));
    nq = numel(quali);
    % coppie di metodi per Epsilon_coppie (mai due metodi deterministici: valori costanti)
    coppie = zeros(0, 2);
    if Jg >= 2 && ~strcmpi(coppieEpsilon, 'nessuna')
        tutte = nchoosek(1:Jg, 2);
        tieni = stocF(tutte(:, 1)) | stocF(tutte(:, 2));
        if strcmpi(coppieEpsilon, 'scalarizzazioni')
            tieni = tieni & (scalF(tutte(:, 1)) | scalF(tutte(:, 2)));
        end
        coppie = tutte(tieni, :);
    end
    jev = find(ismember(d.metodi, metodiEvolutivi));   % metodi evolutivi presenti
    for Lf = idxLiv
        if Lf > numel(d.V), continue; end
        suff = [nomeScalo '_' d.livelli{Lf}];
        V = d.V{Lf};  E = d.E{Lf};
        % metodi con almeno una soluzione nell'insieme in qualche seme: un metodo con
        % insieme vuoto in tutti i semi (es. Chebyshev con A_ott a Catania) non
        % compare nelle figure di questo insieme
        kn = strcmp(d.colonne, 'n');
        pres = find(any(V(:, kn, :) > 0, 3))';
        Jp = numel(pres);
        if Jp == 0, continue; end
        coppieL = coppie(all(ismember(coppie, pres), 2), :);
        % figura a pannelli
        if Jp <= 3, nc = min(3, nq);  alt = 5.2; else, nc = min(2, nq);  alt = 5.8; end
        nr = ceil(nq / nc);
        fig = figure('Units', 'centimeters', 'Position', [2 2 16 alt * nr + 0.6]);
        tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'compact', 'Padding', 'compact');
        for q = 1:nq
            ax = nexttile(tl);
            pannello(ax, V(pres, strcmp(d.colonne, quali{q}), :), nomiF(pres), colF(pres, :), ...
                     stocF(pres), mostraMedia, virgola);
            title(ax, titolo(quali{q}, versoFig), 'FontWeight', 'normal', 'Interpreter', 'tex');
        end
        salva(fig, fullfile(cartLav, ['Indicatori_' suff]), formati);
        close(fig);
        % la stessa figura con i soli metodi evolutivi
        if ~isempty(jev) && numel(jev) < Jp
            Je = numel(jev);
            if Je <= 3, nce = min(3, nq);  alte = 5.2; else, nce = min(2, nq);  alte = 5.8; end
            nre = ceil(nq / nce);
            fig = figure('Units', 'centimeters', 'Position', [2 2 16 alte * nre + 0.6]);
            tl = tiledlayout(fig, nre, nce, 'TileSpacing', 'compact', 'Padding', 'compact');
            for q = 1:nq
                ax = nexttile(tl);
                pannello(ax, V(jev, strcmp(d.colonne, quali{q}), :), nomiF(jev), colF(jev, :), ...
                         stocF(jev), mostraMedia, virgola);
                title(ax, titolo(quali{q}, versoFig), 'FontWeight', 'normal', 'Interpreter', 'tex');
            end
            salva(fig, fullfile(cartLav, ['Indicatori_evolutivi_' suff]), formati);
            close(fig);
        end
        % una figura per indicatore
        if figureSingole
            if Jp <= 3, larg = 9; else, larg = 11; end
            for q = 1:nq
                fig = figure('Units', 'centimeters', 'Position', [2 2 larg 7.5]);
                ax = axes(fig);
                pannello(ax, V(pres, strcmp(d.colonne, quali{q}), :), nomiF(pres), colF(pres, :), ...
                         stocF(pres), mostraMedia, virgola);
                ylabel(ax, etichette.(quali{q}), 'Interpreter', 'tex');
                salva(fig, fullfile(cartLav, ['Box_' quali{q} '_' suff]), formati);
                close(fig);
            end
        end
        % mappa di I_eps (media e deviazione standard sui semi)
        if Jp >= 2
            Me = d.epsMedia{Lf}(pres, pres);  De = d.epsDs{Lf}(pres, pres);
            Me(logical(eye(Jp))) = NaN;  De(logical(eye(Jp))) = NaN;
            fig = mappa_epsilon(Me, De, nomiF(pres), virgola);
            salva(fig, fullfile(cartLav, ['Epsilon_mappa_' suff]), formati);
            close(fig);
        end
        % I_eps a coppie, seme per seme (solo coppie di metodi presenti)
        if ~isempty(coppieL)
            fig = coppie_epsilon(E, coppieL, nomiF, colF, virgola, tolPari);
            salva(fig, fullfile(cartLav, ['Epsilon_coppie_' suff]), formati);
            close(fig);
            for c = 1:size(coppieL, 1)                % ogni riquadro in una figura a parte
                a = coppieL(c, 1);  b = coppieL(c, 2);
                fig = figure('Units', 'centimeters', 'Position', [2 2 8.5 8.5]);
                ax = axes(fig);
                disegna_coppia(ax, squeeze(E(a, b, :)), squeeze(E(b, a, :)), nomiF{a}, nomiF{b}, ...
                               colF(a, :), colF(b, :), virgola, 8, tolPari);
                salva(fig, fullfile(cartLav, sprintf('Epsilon_coppia_%s_%s_%s', ...
                      nome_file(d.metodi{a}), nome_file(d.metodi{b}), suff)), formati);
                close(fig);
            end
        end
    end
end

%% 5) Spostamento nella cartella dei risultati ----------------------------------------------
movefile(cartLav, cartOut);
fprintf('Tabelle e figure in %s\n', cartOut);

%% =========================================================================================
%  Funzioni locali
%  =========================================================================================
function [fm, fp] = frazioni_meglio(xab, xba, tol)
% Frazione dei semi con I_eps(A_s, B_s) < I_eps(B_s, A_s) - tol (A meglio di B) e
% frazione dei pareggi |I_eps(A_s, B_s) - I_eps(B_s, A_s)| <= tol.
    ok = isfinite(xab) & isfinite(xba);
    if ~any(ok), fm = NaN;  fp = NaN;  return; end
    fm = mean(xab(ok) < xba(ok) - tol);
    fp = mean(abs(xab(ok) - xba(ok)) <= tol);
end

function s = elenco_tex(v)
% 'a', 'a e b', 'a, b e c'
    if isempty(v), s = '';
    elseif numel(v) == 1, s = v{1};
    else, s = [strjoin(v(1:end-1), ', ') ' e ' v{end}];
    end
end

function s = ternario(c, a, b)
    if c, s = a; else, s = b; end
end

function v = valore(s, campo, ripiego)
% campo della struct s, oppure ripiego se il campo non c'e'
    if isfield(s, campo), v = s.(campo); else, v = ripiego; end
end

function pannello(ax, Vk, nomi, colori, stoc, mostraMedia, virgola)
% Per ogni metodo: stocastico = box (a sinistra) e valori dei semi (a destra);
% deterministico = solo il valore (stella) o i valori dei semi con la media.
    J = numel(nomi);
    hold(ax, 'on');
    tutti = [];  vuoto = false(1, J);
    for j = 1:J
        y = squeeze(Vk(j, 1, :));  y = y(isfinite(y));
        if isempty(y), vuoto(j) = true;  continue; end
        tutti = [tutti; y(:)]; %#ok<AGROW>
        if stoc(j)
            nuvola(ax, j, y, colori(j, :), mostraMedia);
        else
            punti_deterministico(ax, j, y, colori(j, :));
        end
    end
    set(ax, 'XLim', [0.45, J + 0.55], 'XTick', 1:J, 'XTickLabel', nomi, 'TickLength', [0 0], ...
        'Box', 'on', 'FontSize', 9, 'Layer', 'top');
    if J > 3, ax.XTickLabelRotation = 30; end
    ax.YGrid = 'on';  ax.GridLineStyle = '--';  ax.GridAlpha = 0.25;
    if ~isempty(tutti)
        lo = min(tutti);  hi = max(tutti);  amp = hi - lo;
        if amp == 0, amp = max(abs(hi), 1) * 0.02; end
        ylim(ax, [lo - 0.08 * amp, hi + 0.08 * amp]);
    end
    etichette_y(ax, virgola);
    yl = ylim(ax);
    for j = find(vuoto)                            % insieme vuoto: nessun valore
        text(ax, j, yl(1) + 0.06 * diff(yl), 'n.d.', 'HorizontalAlignment', 'center', ...
             'VerticalAlignment', 'bottom', 'FontSize', 8, 'Color', [0.4 0.4 0.4]);
    end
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

function punti_deterministico(ax, x, y, colore)
% Metodo deterministico, senza box: un valore unico (stella), oppure i valori
% dei semi (quando dipendono dai metodi stocastici confrontati) con una linea
% orizzontale sulla media.
    scuro = 0.6 * colore;
    if max(y) - min(y) <= 1e-12 * max(1, abs(max(y)))
        plot(ax, x, y(1), 'p', 'MarkerSize', 9, 'MarkerFaceColor', colore, ...
             'MarkerEdgeColor', scuro, 'LineWidth', 0.8);
    else
        n = numel(y);
        sposta = (mod((1:n)' * 0.6180339887, 1) - 0.5) * 0.36;   % deterministico
        scatter(ax, x + sposta, y, 12, colore, 'filled', 'MarkerFaceAlpha', 0.55, ...
                'MarkerEdgeColor', scuro, 'MarkerEdgeAlpha', 0.6, 'LineWidth', 0.4);
        plot(ax, x + [-0.24 0.24], mean(y) * [1 1], '-', 'Color', scuro, 'LineWidth', 1.6);
    end
end

function fig = mappa_epsilon(Me, De, nomi, virgola)
% Mappa di colore della media di I_eps(A, B), con media e deviazione standard.
    J = numel(nomi);
    if J <= 3, fig = figure('Units', 'centimeters', 'Position', [2 2 11 8.5]);  fs = 9;
    else,      fig = figure('Units', 'centimeters', 'Position', [2 2 14 11]);   fs = 7.5; end
    ax = axes(fig);
    im = imagesc(ax, Me);
    set(im, 'AlphaData', double(isfinite(Me)));
    hold(ax, 'on');
    for i = 1:J                                    % diagonale in grigio
        rectangle(ax, 'Position', [i - 0.5, i - 0.5, 1, 1], 'FaceColor', [0.85 0.85 0.85], ...
                  'EdgeColor', 'none');
    end
    valori = Me(isfinite(Me));
    if isempty(valori), valori = 0; end
    minimo = min([valori; 0]);  massimo = max(valori);
    if massimo <= minimo, massimo = minimo + 1; end
    clim(ax, [minimo massimo]);
    t = linspace(0, 1, 256)';
    colormap(ax, (1 - t) * [1 1 1] + t * [0.13 0.40 0.67]);
    cb = colorbar(ax);  cb.Label.String = 'media di I_\epsilon(A, B)';
    for i = 1:J
        for j = 1:J
            if i == j || ~isfinite(Me(i, j)), continue; end
            s = sprintf('%.3f\n(%.3f)', Me(i, j), De(i, j));
            if virgola, s = strrep(s, '.', ','); end
            if Me(i, j) > minimo + 0.6 * (massimo - minimo), ct = 'w'; else, ct = 'k'; end
            text(ax, j, i, s, 'HorizontalAlignment', 'center', 'FontSize', fs, 'Color', ct);
        end
    end
    set(ax, 'XTick', 1:J, 'XTickLabel', nomi, 'YTick', 1:J, 'YTickLabel', nomi, ...
        'TickLength', [0 0], 'FontSize', 9, 'Box', 'on');
    if J > 3, ax.XTickLabelRotation = 30; end
    xlabel(ax, 'B');  ylabel(ax, 'A');
    axis(ax, 'square');  xlim(ax, [0.5, J + 0.5]);  ylim(ax, [0.5, J + 0.5]);
    hold(ax, 'off');
    if virgola, etichette_barra(cb); end
end

function fig = coppie_epsilon(E, coppie, nomi, colori, virgola, tol)
% Per ogni coppia (A, B): un punto per seme, I_eps(A, B) in ascissa, I_eps(B, A) in ordinata.
    P = size(coppie, 1);
    if P <= 3, nc = P;  lato = 5.6;  fs = 8;
    else                                           % righe equilibrate: al piu' 4 riquadri
        nr = ceil(P / 4);  nc = ceil(P / nr);      % per riga (6 coppie = 3 + 3)
        lato = 4.4;  fs = 7;
    end
    nr = ceil(P / nc);
    fig = figure('Units', 'centimeters', 'Position', [2 2 lato * nc + 0.6, (lato + 0.8) * nr]);
    tl = tiledlayout(fig, nr, nc, 'TileSpacing', 'compact', 'Padding', 'compact');
    for c = 1:P
        a = coppie(c, 1);  b = coppie(c, 2);
        ax = nexttile(tl);
        disegna_coppia(ax, squeeze(E(a, b, :)), squeeze(E(b, a, :)), nomi{a}, nomi{b}, ...
                       colori(a, :), colori(b, :), virgola, fs, tol);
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
    etichette_y(ax, virgola);  etichette_x(ax, virgola);
    hold(ax, 'off');
end

function s = nome_file(s)
% nome di un metodo utilizzabile in un nome di file (solo lettere e cifre)
    s = regexprep(char(s), '[^A-Za-z0-9]', '');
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

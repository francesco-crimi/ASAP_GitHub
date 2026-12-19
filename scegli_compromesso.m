function scelta = scegli_compromesso(file, voti, nProposte, quale)
% SCEGLI_COMPROMESSO  Il decisore sceglie l'assegnazione da usare fra quelle trovate.
%
%   scelta = scegli_compromesso(file)
%   scelta = scegli_compromesso(file, voti)
%   scelta = scegli_compromesso(file, voti, nProposte)
%   scelta = scegli_compromesso(file, voti, nProposte, quale)
%
%   file       file dei risultati di un metodo, in uno dei due formati:
%                Risultati_<Metodo>_<Scalo>[_seme<k>]_soluzioni.mat
%                Risultati_<Metodo>_<Scalo>[_seme<k>].xlsx (con il foglio
%                'Tutte le assegnazioni')
%              oppure un cell array di piu' file dello stesso scalo (per
%              esempio tutti i semi): si usa la loro unione, senza le
%              soluzioni ripetute o dominate. Se manca, si apre la finestra
%              di scelta del file.
%   voti       vettore di 7 voti da 1 a 10, uno per obiettivo (f1, ..., f7):
%              10 = obiettivo molto importante. Se manca, i voti vengono
%              chiesti nella finestra dei comandi.
%   nProposte  numero di soluzioni proposte al decisore (predefinito 10)
%   quale      posizione, nell'elenco proposto, della soluzione scelta
%              (1 = la prima). Se manca, viene chiesta.
%
%   PROCEDURA (somma pesata sugli obiettivi normalizzati):
%     1) i voti diventano pesi che sommano a 1:  w_k = voto_k / sum(voti);
%     2) per ogni soluzione h si calcola il punteggio
%            s(h) = sum_k  w_k * Fnorm(h, k)
%        dove Fnorm sono gli obiettivi normalizzati della frontiera
%        (0 = vettore ideale, 1 = vettore anti-ideale, con -f6 per l'obiettivo da
%        massimizzare): punteggio piu' basso = soluzione migliore per quei voti;
%     3) si propongono le nProposte soluzioni con il punteggio piu' basso;
%     4) il decisore ne sceglie una.
%   Con sette voti uguali si ottiene il compromesso di mostra_risultati.m
%   (minimo della somma degli obiettivi normalizzati).
%
%   USCITE, nella cartella del (primo) file, con data e ora nel nome per
%   non sovrascrivere scelte precedenti:
%     Scelta_<nome>_<data>.xlsx  fogli 'Voti e pesi', 'Soluzioni proposte',
%                                'Assegnazione scelta'
%     Scelta_<nome>_<data>.png   coordinate parallele: in grigio tutte le
%                                soluzioni, in blu le proposte, in rosso la scelta
%   scelta  struct con voti, pesi, proposte, soluzione scelta e assegnazione.
%
%   Esempi:
%     scegli_compromesso('risultati/Risultati_NSGA2_Catania_seme1_soluzioni.mat')
%     scegli_compromesso('risultati/Risultati_NSGA2_Catania_seme1.xlsx', [8 5 3 6 6 9 7], 10, 1)
%     f = arrayfun(@(k) sprintf('risultati/Risultati_SMSEMOA_Roma_seme%d_soluzioni.mat', k), ...
%                  1:10, 'UniformOutput', false);
%     scegli_compromesso(f, [10 4 2 5 5 8 6])       % unione dei 10 semi

    radice = fileparts(mfilename('fullpath'));
    addpath(fullfile(radice, 'comune'));
    if nargin < 3 || isempty(nProposte), nProposte = 10; end

    %% 1) Lettura delle soluzioni ------------------------------------------
    if nargin < 1 || isempty(file)
        [nome, cart] = uigetfile({'*_soluzioni.mat;*.xlsx', 'Risultati (.mat o .xlsx)'}, ...
                                 'File dei risultati', fullfile(radice, 'risultati'));
        if isequal(nome, 0), scelta = []; return; end
        file = fullfile(cart, nome);
    end
    if ischar(file) || isstring(file), file = cellstr(file); end
    D = leggi_soluzioni(file{1});
    for j = 2:numel(file)
        D = unisci(D, leggi_soluzioni(file{j}));
    end
    if numel(file) > 1
        [~, tieni] = insieme_non_dominato(D.Fnorm);
        D = sottoinsieme(D, tieni);
        fprintf('Unione di %d file: %d soluzioni distinte e non dominate.\n', numel(file), size(D.Fnorm, 1));
    end
    nSol = size(D.Fnorm, 1);
    k = size(D.Fnorm, 2);
    nomi = D.nomi;
    fprintf('Soluzioni disponibili: %d\n', nSol);

    %% 2) Voti e pesi --------------------------------------------------------
    costante = all(abs(D.Fnorm - D.Fnorm(1, :)) < 1e-12, 1);   % es. f3 a Trapani
    if nargin < 2 || isempty(voti)
        fprintf('\nImportanza di ogni obiettivo, da 1 (poco importante) a 10 (molto importante).\n');
        voti = zeros(1, k);
        for i = 1:k
            nota = '';
            if costante(i), nota = ' [costante su queste soluzioni: il voto non cambia la scelta]'; end
            voti(i) = chiedi_numero(sprintf('  %s%s: ', nomi{i}, nota), 1, 10);
        end
    end
    voti = double(voti(:)');
    if numel(voti) ~= k || any(~isfinite(voti)) || any(voti < 1 | voti > 10)
        error('Servono %d voti compresi fra 1 e 10.', k);
    end
    w = voti / sum(voti);

    %% 3) Somma pesata e soluzioni proposte -------------------------------------
    punteggio = D.Fnorm * w';
    [~, ordine] = sort(punteggio);                 % a parita' vale l'ordine del file
    nProposte = min(round(nProposte), nSol);
    proposte = ordine(1:nProposte);

    fprintf('\nPesi:');  fprintf(' %.3f', w);  fprintf('\n');
    fprintf('\nSoluzioni proposte (punteggio = somma pesata degli obiettivi normalizzati)\n');
    fprintf('%4s %-30s %10s', 'pos', 'soluzione', 'punteggio');
    fprintf('%10s', 'f1', 'f2', 'f3', 'f4', 'f5', 'f6', 'f7');  fprintf('\n');
    for p = 1:nProposte
        h = proposte(p);
        fprintf('%4d %-30s %10.4f', p, D.etichetta{h}, punteggio(h));
        fprintf('%10.1f', D.Fnat(h, :));  fprintf('\n');
    end
    fprintf('(f6 con il segno naturale, da massimizzare; gli altri da minimizzare)\n');

    %% 4) Scelta del decisore -------------------------------------------------
    if nargin < 4 || isempty(quale)
        quale = chiedi_numero(sprintf('\nPosizione della soluzione scelta (1-%d): ', nProposte), 1, nProposte);
    end
    if quale < 1 || quale > nProposte || quale ~= round(quale)
        error('La posizione scelta deve essere un intero fra 1 e %d.', nProposte);
    end
    hScelta = proposte(quale);
    fprintf('Scelta: %s (posizione %d, punteggio %.4f)\n', D.etichetta{hScelta}, quale, punteggio(hScelta));

    %% 5) Salvataggio ----------------------------------------------------------
    [cartella, base] = fileparts(file{1});
    base = regexprep(base, '^Risultati_', '');
    base = regexprep(base, '_soluzioni$', '');
    if numel(file) > 1, base = regexprep(base, '_seme\d+$', '_unione'); end
    timbro = datestr(now, 'yyyymmdd_HHMMSS'); %#ok<TNOW1,DATST>
    fileUscita = fullfile(cartella, sprintf('Scelta_%s_%s.xlsx', base, timbro));

    T1 = [{'Obiettivo', 'Voto', 'Peso'}; [nomi(:), num2cell(voti(:)), num2cell(w(:))]];
    T1 = [T1; {'', '', ''}; {'File usati', '', ''}; [file(:), repmat({''}, numel(file), 2)]];
    T2 = [[{'Posizione', 'Soluzione', 'Punteggio'}, nomi, strcat(nomi, ' (norm.)'), {'Scelta'}]; ...
          [num2cell((1:nProposte)'), D.etichetta(proposte), num2cell(punteggio(proposte)), ...
           num2cell(D.Fnat(proposte, :)), num2cell(D.Fnorm(proposte, :)), ...
           num2cell(double((1:nProposte)' == quale))]];
    T3 = [{'ID', 'Volo arrivo', 'Volo partenza', 'Stand'}; ...
          [D.voli.id, D.voli.voloArr, D.voli.voloPar, num2cell(D.stand(hScelta, :)')]];
    if exist(fileUscita, 'file'), delete(fileUscita); end
    writecell(T1, fileUscita, 'Sheet', 'Voti e pesi');
    writecell(T2, fileUscita, 'Sheet', 'Soluzioni proposte');
    writecell(T3, fileUscita, 'Sheet', 'Assegnazione scelta');
    fprintf('Scelta salvata in %s\n', fileUscita);

    % coordinate parallele: tutte in grigio, proposte in blu, scelta in rosso
    fig = figure('Name', 'Scelta del decisore');
    plot(1:k, D.Fnorm', 'Color', [0.8 0.8 0.8]); hold on;
    plot(1:k, D.Fnorm(proposte, :)', 'Color', [0.2 0.4 0.9], 'LineWidth', 1);
    plot(1:k, D.Fnorm(hScelta, :), 'r', 'LineWidth', 2.5);
    set(gca, 'XTick', 1:k, 'XTickLabel', {'f_1','f_2','f_3','f_4','f_5','f_6','f_7'});
    ylabel('valore normalizzato (0 = ideale, 1 = anti-ideale)'); grid on;
    title(sprintf('Voti %s: in blu le %d proposte, in rosso la scelta', mat2str(voti), nProposte));
    salva_figura(fig, fullfile(cartella, sprintf('Scelta_%s_%s.png', base, timbro)));

    scelta = struct('voti', voti, 'pesi', w, 'proposte', {D.etichetta(proposte)}, ...
                    'punteggi', punteggio(proposte), 'soluzione', D.etichetta{hScelta}, ...
                    'obiettivi', D.Fnat(hScelta, :), 'obiettiviNormalizzati', D.Fnorm(hScelta, :), ...
                    'stand', D.stand(hScelta, :)', 'voli', D.voli, 'fileUscita', fileUscita);
end

%% ========================================================================
function D = leggi_soluzioni(file)
% Soluzioni di un file (.mat di mostra_risultati oppure .xlsx dei risultati).
%   D.Fnat, D.Fnorm  n x 7;  D.stand  n x m (stand assegnati);
%   D.voli  id, voloArr, voloPar (m x 1);  D.nomi;  D.etichetta  n x 1
    [~, nome, est] = fileparts(file);
    if ~exist(file, 'file'), error('File non trovato: %s', file); end
    if strcmpi(est, '.mat')
        S = load(file);
        D.Fnat  = S.Fnat;
        D.Fnorm = S.Fnorm;
        D.stand = reshape(S.standId(double(S.X)), size(S.X));
        D.voli  = S.voli;
        D.nomi  = S.nomiObiettivi;
    else
        try
            % anche se le assegnazioni sono divise in piu' fogli
            % ('Tutte le assegnazioni', 'Tutte le assegnazioni (2)', ...)
            A = leggi_tutte_assegnazioni(file);
        catch
            error(['%s non ha il foglio ''Tutte le assegnazioni'' (file prodotto prima di ' ...
                   'questa versione): rieseguire il metodo oppure usare il file _soluzioni.mat.'], file);
        end
        R  = readcell(file, 'Sheet', 'Frontiera');
        Rn = readcell(file, 'Sheet', 'Frontiera normalizzata');
        D.nomi  = R(1, 2:end);
        D.Fnat  = cell2mat(R(2:end, 2:end));
        D.Fnorm = cell2mat(Rn(2:end, 2:end));
        vuote = cellfun(@(x) isempty(x) || (isnumeric(x) && isscalar(x) && isnan(x)) || ...
                        isa(x, 'missing'), A);
        A(vuote) = {''};
        D.voli  = struct('id', {A(2:end, 1)}, 'voloArr', {A(2:end, 2)}, 'voloPar', {A(2:end, 3)});
        D.stand = cell2mat(A(2:end, 4:end))';
    end
    n = size(D.Fnorm, 1);
    if size(D.stand, 1) ~= n
        error('In %s il numero di assegnazioni (%d) non coincide con quello delle soluzioni (%d).', ...
              file, size(D.stand, 1), n);
    end
    nome = regexprep(nome, '^Risultati_', '');
    nome = regexprep(nome, '_soluzioni$', '');
    D.etichetta = arrayfun(@(h) sprintf('%s #%d', nome, h), (1:n)', 'UniformOutput', false);
end

function D = unisci(D, E)
    if numel(D.voli.id) ~= numel(E.voli.id) || ~isequal(D.voli.id(:), E.voli.id(:))
        error('I file non si riferiscono agli stessi voli (scali diversi?).');
    end
    D.Fnat  = [D.Fnat;  E.Fnat];
    D.Fnorm = [D.Fnorm; E.Fnorm];
    D.stand = [D.stand; E.stand];
    D.etichetta = [D.etichetta; E.etichetta];
end

function D = sottoinsieme(D, tieni)
    D.Fnat  = D.Fnat(tieni, :);
    D.Fnorm = D.Fnorm(tieni, :);
    D.stand = D.stand(tieni, :);
    D.etichetta = D.etichetta(tieni);
end

function x = chiedi_numero(domanda, lo, hi)
    while true
        x = input(domanda);
        if isnumeric(x) && isscalar(x) && isfinite(x) && x >= lo && x <= hi && x == round(x)
            return;
        end
        fprintf('  Scrivere un numero intero fra %d e %d.\n', lo, hi);
    end
end

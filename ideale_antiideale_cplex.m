%% ========================================================================
%  IDEALE_ANTIIDEALE_CPLEX
%  Vettore ideale e vettore anti-ideale degli scali, calcolati con CPLEX.
%  Per ogni scalo e ogni obiettivo f_r (r = 1, ..., 7) si risolvono due
%  problemi a un solo obiettivo sulla regione X (costruisci_milp.m):
%      min f_r(x)   e   max f_r(x),    x in X.
%  Ideale = valore migliore, anti-ideale = valore peggiore: per f1..f5 e f7
%  il minimo e il massimo; per f6 (preferenze, da massimizzare) il contrario.
%
%  FORMULAZIONI
%    f1..f6  lineari nelle sole variabili binarie x.
%    min f7  variabili [x; n; phi] e rette tangenti phi_s >= j n_s - j(j+1)/2
%            (le stesse di base_scalare.m): al minimo phi_s = n_s(n_s-1)/2.
%    max f7  le tangenti non bastano (phi crescerebbe senza limite), quindi
%            si usa la forma esatta: per ogni segmento s variabili binarie
%            y_{s,k}, k = 0, ..., nmax_s, con  sum_k y_{s,k} = 1,
%            sum_k k y_{s,k} = n_s = B(s,:) x,  f7 = sum_s len_s sum_k k(k-1)/2 y_{s,k}.
%
%  CPLEX viene chiamato come programma (cplex.exe, Interactive Optimizer):
%  per ogni problema si scrive un file LP, si lancia CPLEX con il limite di
%  tempo "tempoMax" e si rilegge la soluzione. Ogni soluzione viene
%  ricontrollata con valuta.m, che ricalcola i sette obiettivi.
%
%  ESITO di ogni valore:
%    "ottimo"                     CPLEX ha dimostrato l'ottimalita'
%                                 (gap relativo <= 1e-6);
%    "approssimato (limite L)"    tempo scaduto: il valore e' quello della
%                                 migliore soluzione trovata, L e' il limite
%                                 dimostrato (inferiore per un minimo,
%                                 superiore per un massimo).
%
%  USCITE
%    dati/Vettori_ideale_antiideale_ASAP.xlsx, cioe' il file dei riferimenti
%    letto da carica_riferimenti.m (e quindi da tutti i codici). Per ogni
%    scalo calcolato il suo foglio viene riscritto da capo (colonne
%    Obiettivo, Vettore ideale, Esito ideale, Vettore anti-ideale, Esito
%    anti-ideale, Tempo ideale, Tempo anti-ideale); i fogli degli altri scali
%    restano come sono. ATTENZIONE: i risultati gia' ottenuti per quello
%    scalo sono stati normalizzati con i riferimenti vecchi e vanno rifatti.
%    risultati/cplex_ideale/: file LP, registri e soluzioni di CPLEX.
% =========================================================================
clear; clc;
radice = fileparts(mfilename('fullpath'));                  % cartella principale
addpath(fullfile(radice, 'comune'), fullfile(radice, 'scalarizzazione'));

%% Scelte ------------------------------------------------------------------------
aeroporti = {'Trapani'};       % es. {'Trapani', 'Catania', 'Roma'}
tempoMax  = 900;               % secondi di CPLEX per ogni problema (14 problemi per scalo)
thread    = 0;                 % 0 = CPLEX sceglie da solo (tutti i core)
cpx = 'C:\Program Files\IBM\ILOG\CPLEX_Studio222\cplex\bin\x64_win64\cplex.exe';
fileUscita = fullfile(radice, 'dati', 'Vettori_ideale_antiideale_ASAP.xlsx');   % file dei riferimenti
cartLavoro = fullfile(radice, 'risultati', 'cplex_ideale');
if ~exist(cartLavoro, 'dir'), mkdir(cartLavoro); end
if ~exist(cpx, 'file'), error('CPLEX non trovato in %s', cpx); end

nomiOb = {'f1 - costo di stazionamento (u.m.)', 'f2 - costo bus (u.m.)', ...
          'f3 - costo di manovra (u.m.)', 'f4 - tempo a piedi al terminal (min)', ...
          'f5 - tempo di rullaggio (min)', 'f6 - preferenze (da massimizzare)', ...
          'f7 - interferenze (min)'};

for a = 1:numel(aeroporti)
    scalo = [upper(aeroporti{a}(1)) lower(aeroporti{a}(2:end))];
    fprintf('\n===== %s =====\n', scalo);
    ist = carica_istanza(fullfile(radice, 'dati', [scalo '_ASAP.xlsx']));
    mdl = costruisci_modello(ist);
    P = costruisci_milp(mdl);
    N = P.N;  K = size(P.B, 1);
    fprintf('m = %d coppie di voli, n = %d stand, variabili x = %d, segmenti di f7 = %d\n', ...
            mdl.m, mdl.n, N, K);

    % parte comune per min f7: base_scalare con ideale 0 e anti-ideale 1
    % (cosi' gli "obiettivi normalizzati" coincidono con quelli originali)
    S = base_scalare(P, struct('zid', zeros(1, 7), 'antiId', ones(1, 7)));

    ideale = nan(7, 1);  anti = nan(7, 1);  esI = strings(7, 1);  esA = strings(7, 1);
    tI = nan(7, 1);  tA = nan(7, 1);
    for r = 1:7
        for senso = ["min", "max"]
            nome = sprintf('%s_f%d_%s', scalo, r, senso);
            % ---- costruzione del problema ----------------------------------
            if r <= 6
                Q = struct('c', P.C(:, r), 'A', P.A, 'b', P.b, 'Aeq', P.Aeq, 'beq', P.beq, ...
                           'lb', zeros(N, 1), 'ub', ones(N, 1), 'bin', true(N, 1));
            elseif senso == "min"
                Q = struct('c', [zeros(N + K, 1); P.lenSeg], 'A', S.A, 'b', S.b, 'Aeq', S.Aeq, ...
                           'beq', S.beq, 'lb', S.lb, 'ub', S.ub, 'bin', [true(N, 1); false(2 * K, 1)]);   % variabili [x; n; phi] (base_scalare compatta)
            else
                Q = f7_massimo(P);
            end
            % ---- soluzione con CPLEX -------------------------------------------
            [z, valLP, limLP, stato, tempo] = risolvi_cplex(Q, senso, nome, cartLavoro, cpx, tempoMax, thread);
            if isempty(z)
                fprintf('f%d %s: nessuna soluzione (%s)\n', r, senso, stato);
                continue;
            end
            % ---- verifica: obiettivi ricalcolati sull'assegnazione ----------
            x = round(z(1:N));  p = zeros(1, P.m);  p(P.V(x == 1)) = P.S(x == 1);
            [F, viol] = valuta(mdl, p);
            Fnat = F;  Fnat(6) = -F(6);                    % f6 con il segno naturale
            val = Fnat(r);
            if abs(val - valLP) > 1e-4 * max(1, abs(val))
                fprintf('  attenzione: valore di CPLEX %.4f diverso da quello ricalcolato %.4f\n', valLP, val);
            end
            ottimo = startsWith(stato, 'integer optimal');
            if ottimo, esito = "ottimo";
            else, esito = "approssimato (limite " + strrep(sprintf('%.1f', limLP), '.', ',') + ")"; end
            fprintf('f%d %s: %12.4f  %-34s %7.1f s  violazioni %g\n', r, senso, val, esito, tempo, viol);
            % ---- ideale o anti-ideale? -------------------------------------------
            migliore = (senso == "min") ~= (r == 6);       % f6 si massimizza
            if migliore, ideale(r) = val;  esI(r) = esito;  tI(r) = tempo;
            else,        anti(r) = val;    esA(r) = esito;  tA(r) = tempo; end
        end
    end
    T = [{'Obiettivo', 'Vettore ideale', 'Esito ideale', 'Vettore anti-ideale', 'Esito anti-ideale', ...
          'Tempo ideale (s)', 'Tempo anti-ideale (s)'}; ...
         [nomiOb', num2cell(ideale), cellstr(esI), num2cell(anti), cellstr(esA), num2cell(round(tI, 1)), ...
          num2cell(round(tA, 1))]];
    % 'overwritesheet' svuota prima il foglio dello scalo (niente resti dei
    % valori vecchi); gli altri fogli del file non vengono toccati
    writecell(T, fileUscita, 'Sheet', scalo, 'WriteMode', 'overwritesheet');
    fprintf('Risultati di %s salvati in %s\n', scalo, fileUscita);
end

%% ==================================================================================
%  Funzioni locali
% ==================================================================================
function Q = f7_massimo(P)
% max f7 in forma esatta: variabili [x; y], y_{s,k} = 1 se nel segmento s
% ci sono esattamente k finestre attive (k = 0, ..., nmax_s)
    N = P.N;  K = size(P.B, 1);  nm = P.nmax(:);
    nY = sum(nm + 1);
    seg = repelem((1:K)', nm + 1);                         % segmento di ogni y
    k = cell2mat(arrayfun(@(t) (0:t)', nm, 'UniformOutput', false));   % valore k di ogni y
    Q.c = [zeros(N, 1); P.lenSeg(seg) .* k .* (k - 1) / 2];
    Q.A = [P.A, sparse(size(P.A, 1), nY)];  Q.b = P.b;
    Q.Aeq = [P.Aeq, sparse(P.m, nY); ...
             sparse(K, N), sparse(seg, (1:nY)', 1, K, nY); ...        % sum_k y_{s,k} = 1
             -P.B, sparse(seg, (1:nY)', k, K, nY)];                   % sum_k k y_{s,k} = n_s
    Q.beq = [P.beq; ones(K, 1); zeros(K, 1)];
    Q.lb = zeros(N + nY, 1);  Q.ub = ones(N + nY, 1);  Q.bin = true(N + nY, 1);
end

function [z, val, lim, stato, tempo] = risolvi_cplex(Q, senso, nome, cart, cpx, tempoMax, thread)
% scrive il problema in formato LP, lancia cplex.exe e rilegge la soluzione
    base = fullfile(cart, nome);
    fileSol = [base '.sol'];  fileLog = [base '_log.txt'];
    if exist(fileSol, 'file'), delete(fileSol); end
    if exist(fileLog, 'file'), delete(fileLog); end
    scrivi_lp([base '.lp'], Q, senso);
    com = {['set logfile ' fileLog], ['read ' base '.lp'], sprintf('set timelimit %d', tempoMax), ...
           sprintf('set threads %d', thread), 'set mip tolerances mipgap 1e-6', ...
           'set mip tolerances absmipgap 1e-7', 'optimize', ['write ' fileSol], 'quit'};
    [~, ~] = system(['"' cpx '" -c ' sprintf('"%s" ', com{:})]);
    z = [];  val = NaN;  lim = NaN;  stato = 'nessuna soluzione';  tempo = NaN;
    if exist(fileLog, 'file')
        reg = fileread(fileLog);
        t = regexp(reg, 'Solution time\s*=\s*([0-9.]+)', 'tokens');
        if ~isempty(t), tempo = str2double(t{end}{1}); end
        b = regexp(reg, 'best bound\s*=\s*([-+0-9.eE]+)', 'tokens');
        if ~isempty(b), lim = str2double(b{end}{1}); end
        if contains(reg, 'infeasible', 'IgnoreCase', false) && ~exist(fileSol, 'file'), stato = 'infeasible'; end
    end
    if ~exist(fileSol, 'file'), return; end
    sol = fileread(fileSol);
    stato = regexp(sol, 'solutionStatusString="([^"]*)"', 'tokens', 'once');  stato = stato{1};
    val = str2double(regexp(sol, 'objectiveValue="([^"]*)"', 'tokens', 'once'));
    if startsWith(stato, 'integer optimal'), lim = val; end
    v = regexp(sol, '<variable name="z(\d+)" index="\d+" value="([^"]*)"', 'tokens');
    z = zeros(numel(Q.c), 1);
    for i = 1:numel(v), z(str2double(v{i}{1})) = str2double(v{i}{2}); end
end

function scrivi_lp(file, Q, senso)
% problema in formato LP di CPLEX (variabili z1, ..., zn)
    fid = fopen(file, 'w');
    if senso == "min", fprintf(fid, 'Minimize\n obj:'); else, fprintf(fid, 'Maximize\n obj:'); end
    c = full(Q.c(:))';  j = find(c);
    if isempty(j), fprintf(fid, ' 0 z1'); end
    for s = 1:6:numel(j)
        q = j(s:min(s + 5, numel(j)));  fprintf(fid, ' %+.17g z%d', [c(q); q]);  fprintf(fid, '\n');
    end
    fprintf(fid, '\nSubject To\n');
    righe_lp(fid, Q.A, Q.b, '<=', 'c');
    righe_lp(fid, Q.Aeq, Q.beq, '=', 'e');
    fprintf(fid, 'Bounds\n');
    bin = Q.bin(:) & Q.lb(:) == 0 & Q.ub(:) == 1;
    for j = find(~bin)'
        fprintf(fid, ' %s <= z%d <= %s\n', num_lp(Q.lb(j)), j, num_lp(Q.ub(j)));
    end
    if any(bin), fprintf(fid, 'Binaries\n');  fprintf(fid, ' z%d\n', find(bin)); end
    fprintf(fid, 'End\n');  fclose(fid);
end

function righe_lp(fid, A, b, segno, pref)
    [ii, rr, vv] = find(A');
    inizio = [0; cumsum(accumarray(rr, 1, [size(A, 1), 1]))];
    for r = 1:size(A, 1)
        if isinf(b(r)) && b(r) > 0, continue; end
        k = inizio(r) + 1 : inizio(r + 1);
        if isempty(k), continue; end
        fprintf(fid, ' %s%d:', pref, r);
        idx = ii(k)';  val = full(vv(k))';
        for s = 1:6:numel(idx)
            q = s:min(s + 5, numel(idx));  fprintf(fid, ' %+.17g z%d', [val(q); idx(q)]);  fprintf(fid, '\n');
        end
        fprintf(fid, ' %s %.17g\n', segno, b(r));
    end
end

function s = num_lp(x)
    if isinf(x), if x > 0, s = '+inf'; else, s = '-inf'; end
    else, s = sprintf('%.17g', x); end
end

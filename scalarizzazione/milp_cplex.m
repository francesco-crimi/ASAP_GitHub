function [z, fval, esito] = milp_cplex(f, intcon, A, b, Aeq, beq, lb, ub, z0, oc, tempo, lpFast)
% MILP_CPLEX  Risolve un problema lineare intero con CPLEX (Interactive Optimizer).
%
%   [z, fval, esito] = milp_cplex(f, intcon, A, b, Aeq, beq, lb, ub, z0, oc, tempo)
%   [z, fval, esito] = milp_cplex(..., lpFast)
%
%       min f'z   s.t.  A z <= b,  Aeq z = beq,  lb <= z <= ub,
%                       z_j intera per j in intcon
%
%   Stessi argomenti di intlinprog (A, Aeq possono essere vuote), piu':
%   z0     punto di partenza (vettore completo, [] = nessuno), passato a CPLEX
%          come "MIP start"
%   oc     opzioni (opzioni_cplex.m); se oc.polishAfter > 0 imposta
%          'set mip polishafter time <oc.polishAfter>', se == 0 non lo scrive
%   tempo  limite di tempo in secondi
%   lpFast (facoltativo) struct con campi base (S.lpBase), Aextra, bextra:
%          evita di riscrivere da zero tutti i vincoli base nel file p.lp
%          (scrittura diretta con fwrite del blocco pre-serializzato)
%
%   z      soluzione ([] se CPLEX non ne ha trovate); le componenti intere
%          sono arrotondate
%   fval   f'z secondo CPLEX (NaN senza soluzione)
%   esito.stato    "ottimo"           ottimo dimostrato (entro gapRel/gapAbs)
%                  "non certificato"  soluzione trovata, ottimo non dimostrato
%                  "inammissibile"    il problema non ha soluzioni
%                  "nessuna soluzione" nessuna soluzione nel tempo concesso
%   esito.limite   miglior limite inferiore dimostrato su f'z (best bound);
%                  uguale a fval se ottimo, NaN se non disponibile
%   esito.tempo    secondi della chiamata (scrittura del file compresa)
%
%   Come funziona: il problema viene scritto in formato LP in una
%   sottocartella nuova di oc.cartella; cplex.exe viene lanciato da quella
%   sottocartella con i comandi read / set / optimize / write; la soluzione
%   (file .sol, XML) e il registro vengono riletti e la sottocartella viene
%   cancellata. Ogni chiamata ha la sua sottocartella: piu' worker in
%   parallelo non si scambiano i file (nemmeno i clone*.log dei thread).
%   Le variabili si chiamano z1, ..., zn nell'ordine del vettore MATLAB.

    t0 = tic;
    if nargin < 12, lpFast = []; end
    n = numel(f);
    if isempty(A),   A   = sparse(0, n);  b   = zeros(0, 1); end
    if isempty(Aeq), Aeq = sparse(0, n);  beq = zeros(0, 1); end
    if isempty(lb),  lb  = -inf(n, 1); end
    if isempty(ub),  ub  =  inf(n, 1); end

    if ~exist(oc.cartella, 'dir'), mkdir(oc.cartella); end
    cartella = tempname(oc.cartella);
    mkdir(cartella);

    if ~isempty(lpFast) && isfield(lpFast, 'base') && ~isempty(lpFast.base) && n >= lpFast.base.nBase
        scrivi_lp_veloce(fullfile(cartella, 'p.lp'), f, intcon, lb, ub, lpFast);
    else
        scrivi_lp(fullfile(cartella, 'p.lp'), f, intcon, A, b, Aeq, beq, lb, ub);
    end

    com = {'set logfile p.log', 'read p.lp'};
    if ~isempty(z0)
        scrivi_mst(fullfile(cartella, 'p.mst'), z0);
        com{end + 1} = 'read p.mst';
    end
    com = [com, {sprintf('set timelimit %.10g', max(1, tempo)), ...
                 sprintf('set threads %d', oc.thread), ...
                 sprintf('set mip tolerances mipgap %.10g', oc.gapRel), ...
                 sprintf('set mip tolerances absmipgap %.10g', oc.gapAbs)}];
    if isfield(oc, 'polishAfter') && ~isempty(oc.polishAfter) && oc.polishAfter > 0
        com{end + 1} = sprintf('set mip polishafter time %.10g', oc.polishAfter);
    end
    com = [com, oc.extra(:)', {'optimize', 'write p.sol', 'quit'}];
    comando = sprintf('cd /d "%s" && "%s" -c %s', cartella, oc.eseguibile, sprintf('"%s" ', com{:}));
    [~, uscita] = system(comando);

    % ---- lettura di registro e soluzione ------------------------------------
    z = [];  fval = NaN;
    esito = struct('stato', "nessuna soluzione", 'limite', NaN, 'tempo', NaN);
    fileLog = fullfile(cartella, 'p.log');  fileSol = fullfile(cartella, 'p.sol');
    reg = '';  if exist(fileLog, 'file') == 2, reg = fileread(fileLog); end
    t = regexp(reg, 'best bound\s*=\s*([-+0-9.eE]+)', 'tokens');
    if ~isempty(t), esito.limite = str2double(t{end}{1}); end

    if exist(fileSol, 'file') == 2
        sol = fileread(fileSol);
        stato = regexp(sol, 'solutionStatusString="([^"]*)"', 'tokens', 'once');
        fval = str2double(regexp(sol, 'objectiveValue="([^"]*)"', 'tokens', 'once'));
        v = regexp(sol, '<variable name="z(\d+)" index="\d+" value="([^"]*)"', 'tokens');
        v = vertcat(v{:});
        z = zeros(n, 1);
        if ~isempty(v), z(str2double(v(:, 1))) = str2double(v(:, 2)); end
        z(intcon) = round(z(intcon));
        if ~isempty(stato) && startsWith(stato{1}, 'integer optimal')
            esito.stato = "ottimo";  esito.limite = fval;
        else
            esito.stato = "non certificato";
        end
    elseif ~isempty(regexp(reg, 'Integer infeasible|Presolve - Infeasible|Infeasible row|Row ''[^'']*'' infeasible', 'once'))
        esito.stato = "inammissibile";
    else
        % senza soluzione il comando "write" da' l'errore 1217 (No solution
        % exists): e' normale. Qualunque altro errore ferma il programma.
        codici = regexp([reg uscita], 'CPLEX Error\s+(\d+)', 'tokens');
        codici = setdiff(cellfun(@(c) str2double(c{1}), codici), 1217);
        if ~isempty(codici) || isempty(reg)
            error(['Errore di CPLEX (file conservati in %s).\nComando: %s\nUscita:\n%s'], ...
                  cartella, comando, strtrim([reg uscita]));
        end
    end
    esito.tempo = toc(t0);

    if ~oc.conserva
        try, rmdir(cartella, 's'); catch, end
    end
end

% =========================================================================
function scrivi_lp_veloce(file, f, intcon, lb, ub, lpFast)
% Scrive p.lp copiando i blocchi base pre-serializzati in base_scalare.m
% e aggiungendo solo obiettivo, vincoli extra e eventuali variabili extra.
    lpBase = lpFast.base;
    n = numel(f);  nBase = lpBase.nBase;
    lb = lb(:);  ub = ub(:);

    nExtra = n - nBase;
    interaExtra = false(nExtra, 1);
    if nExtra > 0
        icExtra = intcon(intcon > nBase) - nBase;
        interaExtra(icExtra) = true;
    end
    lbE = lb(nBase + 1 : n);  ubE = ub(nBase + 1 : n);
    binExtra = interaExtra & (lbE == 0) & (ubE == 1);
    genExtra = interaExtra & ~binExtra;

    fid = fopen(file, 'w');
    if fid < 0, error('Impossibile scrivere %s', file); end
    fprintf(fid, 'Minimize\n obj:');
    c = full(f(:))';  j = find(c);
    if isempty(j), fprintf(fid, ' 0 z1\n'); else, termini(fid, c(j), j); end

    fprintf(fid, 'Subject To\n');
    if ~isempty(lpBase.vincoli)
        fwrite(fid, lpBase.vincoli, 'uint8');
    end
    if isfield(lpFast, 'Aextra') && ~isempty(lpFast.Aextra)
        vincoli(fid, lpFast.Aextra, lpFast.bextra, '<=', 's');
    end
    if isfield(lpFast, 'AeqExtra') && ~isempty(lpFast.AeqExtra)
        vincoli(fid, lpFast.AeqExtra, lpFast.beqExtra, '=', 'q');
    end

    fprintf(fid, 'Bounds\n');
    if ~isempty(lpBase.bounds)
        fwrite(fid, lpBase.bounds, 'uint8');
    end
    for rel = find(~binExtra)'
        k = nBase + rel;
        if isinf(lb(k)) && lb(k) < 0 && isinf(ub(k)) && ub(k) > 0
            fprintf(fid, ' z%d free\n', k);
        else
            fprintf(fid, ' %s <= z%d <= %s\n', num_lp(lb(k)), k, num_lp(ub(k)));
        end
    end

    if ~isempty(lpBase.binaries) || any(binExtra)
        fprintf(fid, 'Binaries\n');
        if ~isempty(lpBase.binaries), fwrite(fid, lpBase.binaries, 'uint8'); end
        if any(binExtra), fprintf(fid, ' z%d\n', nBase + find(binExtra)); end
    end
    if ~isempty(lpBase.generals) || any(genExtra)
        fprintf(fid, 'Generals\n');
        if ~isempty(lpBase.generals), fwrite(fid, lpBase.generals, 'uint8'); end
        if any(genExtra), fprintf(fid, ' z%d\n', nBase + find(genExtra)); end
    end
    fprintf(fid, 'End\n');
    fclose(fid);
end

function scrivi_lp(file, f, intcon, A, b, Aeq, beq, lb, ub)
% Problema in formato LP di CPLEX (scrittura completa, usata p.es. in LNS).
    n = numel(f);  intera = false(n, 1);  intera(intcon) = true;
    lb = lb(:);  ub = ub(:);
    bin = intera & lb == 0 & ub == 1;
    fid = fopen(file, 'w');
    if fid < 0, error('Impossibile scrivere %s', file); end
    fprintf(fid, 'Minimize\n obj:');
    c = full(f(:))';  j = find(c);
    if isempty(j), fprintf(fid, ' 0 z1\n'); else, termini(fid, c(j), j); end
    fprintf(fid, 'Subject To\n');
    vincoli(fid, A, b, '<=', 'c');
    vincoli(fid, Aeq, beq, '=', 'e');
    fprintf(fid, 'Bounds\n');
    for k = find(~bin)'
        if isinf(lb(k)) && lb(k) < 0 && isinf(ub(k)) && ub(k) > 0
            fprintf(fid, ' z%d free\n', k);
        else
            fprintf(fid, ' %s <= z%d <= %s\n', num_lp(lb(k)), k, num_lp(ub(k)));
        end
    end
    if any(bin),           fprintf(fid, 'Binaries\n');  fprintf(fid, ' z%d\n', find(bin)); end
    if any(intera & ~bin), fprintf(fid, 'Generals\n');  fprintf(fid, ' z%d\n', find(intera & ~bin)); end
    fprintf(fid, 'End\n');
    fclose(fid);
end

function vincoli(fid, A, b, segno, prefisso)
% Una riga del file per ogni vincolo (vuoti e con termine noto +Inf saltati).
    if isempty(A), return; end
    [col, riga, val] = find(A');
    inizio = [0; cumsum(accumarray(riga(:), 1, [size(A, 1), 1]))];
    for r = 1:size(A, 1)
        if isinf(b(r)) && b(r) > 0, continue; end
        k = inizio(r) + 1 : inizio(r + 1);
        if isempty(k), continue; end
        fprintf(fid, ' %s%d:', prefisso, r);
        termini(fid, full(val(k))', col(k)');
        fprintf(fid, ' %s %.17g\n', segno, b(r));
    end
end

function termini(fid, coef, idx)
% Termini "coefficiente variabile", sei per riga, 17 cifre significative.
    fprintf(fid, [repmat(' %+.17g z%d', 1, 6) '\n'], [coef(:)'; idx(:)']);
    if mod(numel(idx), 6) ~= 0, fprintf(fid, '\n'); end
end

function scrivi_mst(file, z0)
% Punto di partenza nel formato XML di CPLEX (MIP start).
    n = numel(z0);  fid = fopen(file, 'w');
    fprintf(fid, '<?xml version="1.0" encoding="UTF-8"?>\n<CPLEXSolutions version="1.2">\n');
    fprintf(fid, ' <CPLEXSolution version="1.2">\n  <header problemName="p"/>\n  <variables>\n');
    fprintf(fid, '   <variable name="z%d" index="%d" value="%.17g"/>\n', [1:n; 0:n - 1; z0(:)']);
    fprintf(fid, '  </variables>\n </CPLEXSolution>\n</CPLEXSolutions>\n');
    fclose(fid);
end

function s = num_lp(x)
    if isinf(x)
        if x > 0, s = '+inf'; else, s = '-inf'; end
    else
        s = sprintf('%.17g', x);
    end
end

function S = base_scalare(P, rif)
% BASE_SCALARE  Parte comune a tutti i problemi scalarizzati dell'ASAP.
%
%   S = base_scalare(P, rif)
%
%   P     formulazione lineare intera della regione X (costruisci_milp.m)
%   rif   vettore ideale rif.zid e vettore anti-ideale rif.antiId (1 x 7), nella
%         forma "da minimizzare" (f1, ..., f5, -f6, f7)
%
%   Ogni metodo di scalarizzazione (Chebyshev aumentato, epsilon-vincoli,
%   ...) lavora sugli stessi oggetti:
%
%   a) gli OBIETTIVI NORMALIZZATI (normalizzazione min-max della tesi)
%
%          fn_r(x) = ( f_r(x) - zid_r ) / ( antiId_r - zid_r ),
%
%      scritti come funzioni lineari delle variabili del MILP:
%
%          fn_r = Nx(:,r)' * x  +  Naux(:,r)' * [n; phi]  -  n0(r).
%
%      f1..f6 dipendono solo da x. f7, quadratica in x, e' scritta con le
%      variabili ausiliarie n_s e phi_s (una coppia per segmento temporale s):
%          f7 = sum_s len_s * phi_s,     phi_s = n_s (n_s - 1) / 2,
%      dove n_s = B(s,:) x e' il numero di finestre di manovra attive nel
%      segmento s (vedi costruisci_milp.m);
%
%   b) la REGIONE AMMISSIBILE nelle variabili z = [x; n; phi]
%      (formulazione compatta):
%        - i vincoli di X (costruisci_milp.m);
%        - un vincolo per segmento che definisce n_s, intera in [0, nmax_s]:
%              n_s - B(s,:) x = 0;
%        - le rette tangenti che legano phi_s a n_s, con due coefficienti
%          ciascuna:
%              j * n_s - phi_s <= j (j + 1) / 2,     j = 1, ..., nmax_s - 1.
%      La riga B(s,:) compare una volta sola, nel vincolo che definisce n_s.
%      Se le tangenti fossero scritte direttamente su B(s,:) x, ognuna
%      ripeterebbe l'intera riga (a Roma circa 31 milioni di coefficienti in
%      tutto, un file di CPLEX di circa 33 MB per ogni problema): le
%      soluzioni intere sono le stesse, ma il problema e' molto piu' grande.
%
%      Per n_s intero il massimo delle tangenti vale proprio n_s(n_s-1)/2:
%      quindi phi_s >= n_s(n_s-1)/2, con uguaglianza ogni volta che phi_s
%      viene spinta verso il basso (cioe' quando f7 e' minimizzata o
%      limitata da una soglia).
%
%   c) il BLOCCO LP PRE-SERIALIZZATO (S.lpBase):
%      vincoli base (A, Aeq), limiti (Bounds) e tipi delle variabili
%      (Binaries, Generals) in formato CPLEX LP, preparati una sola volta
%      in memoria come array uint8. milp_cplex.m copia questo blocco con un
%      solo fwrite e aggiunge solo obiettivo e vincoli specifici del singolo
%      problema scalare.
%
%   Campi di S:
%     P            la formulazione ricevuta (serve a completa_soluzione)
%     N, K         numero di variabili x e di segmenti temporali
%     KA           numero di variabili ausiliarie [n; phi] (= 2K)
%     noncostanti  (1 x 7) vero per gli obiettivi non costanti (antiId_r > zid_r)
%     Nx (N x 7), Naux (KA x 7), n0 (1 x 7)   obiettivi normalizzati
%     Nphi (K x 7)                            coefficienti delle sole phi
%     segAux (KA x 1)   segmento di ogni variabile ausiliaria
%     intAux (KA x 1)   vero per le ausiliarie intere (le n_s)
%     A, b, Aeq, beq, lb, ub                 regione ammissibile in [x; n; phi]
%     lpBase       blocchi LP fissi pre-serializzati per milp_cplex.m

    N = P.N;  K = size(P.B, 1);
    den = rif.antiId - rif.zid;                 % ampiezze antiId_r - zid_r
    noncostanti = den > 0;                      % obiettivi non costanti su X

    % f_r = Cx(:,r)' x + Cphi(:,r)' phi   (forma da minimizzare: -f6)
    Cx   = [P.C(:, 1:5), -P.C(:, 6), zeros(N, 1)];
    Cphi = [zeros(K, 6), P.lenSeg];
    % divisione per l'ampiezza (0 per gli obiettivi costanti, che spariscono)
    sc = zeros(1, 7);  sc(noncostanti) = 1 ./ den(noncostanti);
    S.Nx = Cx .* sc;  S.Nphi = Cphi .* sc;
    S.Naux = [zeros(K, 7); S.Nphi];             % le n_s non entrano negli obiettivi
    S.n0 = rif.zid .* sc;

    % tangenti  j * n_s - phi_s <= j (j + 1) / 2,  j = 1, ..., nmax_s - 1
    nm = P.nmax;                                % n. massimo di finestre per segmento
    J = arrayfun(@(t) (1:t-1)', nm, 'UniformOutput', false);
    riga = repelem((1:K)', nm - 1);             % segmento di ogni tangente
    j = vertcat(J{:});  R = numel(j);           % pendenza di ogni tangente
    At = [sparse(R, N), sparse((1:R)', riga, j, R, K), sparse((1:R)', riga, -1, R, K)];

    S.A   = [P.A, sparse(size(P.A, 1), 2 * K); At];
    S.b   = [P.b; j .* (j + 1) / 2];
    % assegnamento e definizione di n:  n_s - B(s,:) x = 0
    S.Aeq = [P.Aeq, sparse(P.m, 2 * K); -P.B, speye(K), sparse(K, K)];
    S.beq = [P.beq; zeros(K, 1)];
    S.lb  = zeros(N + 2 * K, 1);
    S.ub  = [ones(N, 1); nm; nm .* (nm - 1) / 2];

    S.segAux = [(1:K)'; (1:K)'];
    S.intAux = [true(K, 1); false(K, 1)];
    S.KA = 2 * K;
    S.P = P;  S.N = N;  S.K = K;  S.noncostanti = noncostanti;

    % pre-serializzazione dei blocchi fissi del file LP (una sola volta per scalo)
    S.lpBase = prepara_lp_base(S);
end

% =========================================================================
function lpBase = prepara_lp_base(S)
% Prepara in memoria (come byte uint8) le parti del file .lp comuni a tutti
% i problemi scalarizzati sullo stesso scalo.
    nBase = S.N + S.KA;
    intera = false(nBase, 1);
    intera([1:S.N, S.N + find(S.intAux)']) = true;
    lb = S.lb(:);  ub = S.ub(:);
    bin = intera & (lb == 0) & (ub == 1);
    gen = intera & ~bin;

    lpBase.nBase    = nBase;
    lpBase.vincoli  = cattura_bytes(@(fid) scrivi_vincoli_base(fid, S));
    lpBase.bounds   = cattura_bytes(@(fid) scrivi_bounds_base(fid, lb, ub, bin));
    lpBase.binaries = cattura_bytes(@(fid) scrivi_lista_var(fid, find(bin)));
    lpBase.generals = cattura_bytes(@(fid) scrivi_lista_var(fid, find(gen)));
end

function bytes = cattura_bytes(fn)
    tmp = [tempname '.lpbuf'];
    c = onCleanup(@() rimuovi_se_esiste(tmp));
    fid = fopen(tmp, 'w');
    if fid < 0, error('base_scalare: impossibile creare il file temporaneo %s', tmp); end
    fn(fid);
    fclose(fid);
    fid = fopen(tmp, 'r');
    bytes = fread(fid, Inf, '*uint8');
    fclose(fid);
    clear c;
end

function rimuovi_se_esiste(f)
    if exist(f, 'file') == 2, delete(f); end
end

function scrivi_vincoli_base(fid, S)
    vincoli_lp(fid, S.A, S.b, '<=', 'c');
    vincoli_lp(fid, S.Aeq, S.beq, '=', 'e');
end

function scrivi_bounds_base(fid, lb, ub, bin)
    for k = find(~bin)'
        if isinf(lb(k)) && lb(k) < 0 && isinf(ub(k)) && ub(k) > 0
            fprintf(fid, ' z%d free\n', k);
        else
            fprintf(fid, ' %s <= z%d <= %s\n', num_lp(lb(k)), k, num_lp(ub(k)));
        end
    end
end

function scrivi_lista_var(fid, idx)
    if ~isempty(idx)
        fprintf(fid, ' z%d\n', idx);
    end
end

function vincoli_lp(fid, A, b, segno, prefisso)
    if isempty(A), return; end
    [col, riga, val] = find(A');
    inizio = [0; cumsum(accumarray(riga(:), 1, [size(A, 1), 1]))];
    for r = 1:size(A, 1)
        if isinf(b(r)) && b(r) > 0, continue; end
        k = inizio(r) + 1 : inizio(r + 1);
        if isempty(k), continue; end
        fprintf(fid, ' %s%d:', prefisso, r);
        termini_lp(fid, full(val(k))', col(k)');
        fprintf(fid, ' %s %.17g\n', segno, b(r));
    end
end

function termini_lp(fid, coef, idx)
    fprintf(fid, [repmat(' %+.17g z%d', 1, 6) '\n'], [coef(:)'; idx(:)']);
    if mod(numel(idx), 6) ~= 0, fprintf(fid, '\n'); end
end

function s = num_lp(x)
    if isinf(x)
        if x > 0, s = '+inf'; else, s = '-inf'; end
    else
        s = sprintf('%.17g', x);
    end
end

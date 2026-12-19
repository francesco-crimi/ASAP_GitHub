function [p, info] = lns_scalare(M, S, mdl, p0, tempoTot, oc, nLiberi)
% LNS_SCALARE  Ricerca a grande vicinato ("fix-and-optimize") per un MILP
%              scalarizzato M (scalarizza_chebyshev.m, scalarizza_epsvincoli.m, ...).
%
%   [p, info] = lns_scalare(M, S, mdl, p0, tempoTot)
%   [p, info] = lns_scalare(M, S, mdl, p0, tempoTot, oc, nLiberi)
%
%   oc       opzioni di CPLEX (opzioni_cplex.m); [] o assente = predefinite
%   nLiberi  numero iniziale di voli liberati (predefinito 25)
%
%   Si usa quando il branch-and-bound di CPLEX non chiude il problema nel
%   tempo concesso.
%   Partendo dalla soluzione ammissibile p0 si ripete:
%     1) si sceglie un gruppo di circa nLiberi coppie di voli da liberare
%        (a turno: voli vicini nel tempo, voli di alcuni gruppi di stand,
%        voli scelti a caso);
%     2) gli altri voli restano fermi sul loro stand e si risolve con
%        CPLEX (milp_cplex.m) il MILP ridotto, partendo dalla soluzione
%        attuale (al piu' 20 secondi per sottoproblema);
%     3) se il valore scalare migliora (e i vincoli propri del metodo,
%        M.ammissibile, sono rispettati), la nuova soluzione viene accettata.
%   La soluzione resta sempre ammissibile. E' la stessa idea di
%   lns_migliora.m, resa indipendente dal tipo di obiettivo: le variabili
%   ausiliarie da liberare sono indicate da M.seg (quelle dei segmenti
%   temporali toccati dai voli liberati) e da M.libere (sempre libere).

    if nargin < 6 || isempty(oc), oc = opzioni_cplex(); end
    if nargin < 7 || isempty(nLiberi), nLiberi = 25; end
    % nei sottoproblemi brevi della LNS non si attiva il Solution Polishing
    ocSub = oc;
    if isfield(ocSub, 'polishAfter'), ocSub.polishAfter = 0; end

    P = S.P;  m = P.m;  N = P.N;
    z = M.completa(p0);
    val = M.f' * z;
    isInt = false(numel(M.f), 1);  isInt(M.intcon) = true;
    [~, ~, gr] = unique(mdl.GRP | logical(eye(mdl.n)), 'rows');   % gruppo di ogni stand
    info.iter = 0;  info.migliorie = 0;
    t0 = tic;
    while toc(t0) < tempoTot
        info.iter = info.iter + 1;
        % ---- 1) scelta del vicinato ----------------------------------------
        pAtt = zeros(1, m);  xa = round(z(1:N)) == 1;  pAtt(P.V(xa)) = P.S(xa);
        switch mod(info.iter, 3)
            case 1                                  % finestra temporale
                tc = min(mdl.hatA) + rand * (max(mdl.hatA) - min(mdl.hatA));
                [~, o] = sort(abs(mdl.hatA - tc));
                liberi = o(1:min(nLiberi, m));
            case 2                                  % gruppi di stand
                liberi = [];
                gp = gr(pAtt);
                for g = randperm(max(gr))
                    liberi = [liberi; find(gp(:) == g)];           %#ok<AGROW>
                    if numel(liberi) >= nLiberi, break; end
                end
            otherwise                               % casuale
                liberi = randperm(m, min(nLiberi, m));
        end
        libero = false(m, 1);  libero(liberi) = true;
        cx = libero(P.V);
        cl = M.libere;  cl(1:N) = cx;
        if M.K > 0
            segToccati = [false; any(P.B(:, cx), 2)];   % indice 1 = "nessun segmento"
            cl = cl | segToccati(M.seg + 1);
        end
        % ---- 2) sottoproblema ----------------------------------------------
        A = M.A(:, cl);  b = M.b - M.A(:, ~cl) * z(~cl);
        r = any(A, 2);  A = A(r, :);  b = b(r);
        Aeq = M.Aeq(:, cl);  beq = M.beq - M.Aeq(:, ~cl) * z(~cl);
        r = any(Aeq, 2);  Aeq = Aeq(r, :);  beq = beq(r);
        ic = find(isInt(cl));
        tMax = max(1, min(20, tempoTot - toc(t0)));
        tSub = tic;
        try
            [zs, ~, es] = milp_cplex(M.f(cl), ic, A, b, Aeq, beq, M.lb(cl), M.ub(cl), z(cl), ocSub, tMax);
            chiuso = es.stato == "ottimo";
        catch e                                     % errore di CPLEX: si prova un altro vicinato
            warning('lns_scalare: %s', e.message);
            zs = [];  chiuso = false;
        end
        tSub = toc(tSub);
        % ---- 3) accettazione ------------------------------------------------
        if ~isempty(zs)
            zs(ic) = round(zs(ic));
            nuovo = z;  nuovo(cl) = zs;
            xa = round(nuovo(1:N)) == 1;  pN = zeros(1, m);  pN(P.V(xa)) = P.S(xa);
            nuovo = M.completa(pN);                 % variabili ausiliarie esatte
            vNuovo = M.f' * nuovo;
            if vNuovo < val - 1e-9 && M.ammissibile(pN)
                z = nuovo;  val = vNuovo;  info.migliorie = info.migliorie + 1;
            end
        end
        % dimensione del vicinato: cresce se il sottoproblema si chiude in
        % fretta, cala se raggiunge il limite di tempo
        % (tSub comprende anche la scrittura del file e l'avvio di CPLEX)
        if chiuso && tSub < 5
            nLiberi = min(m, round(1.15 * nLiberi));
        elseif ~chiuso
            nLiberi = max(10, round(0.8 * nLiberi));
        end
        if nLiberi >= m && chiuso, break; end       % risolto l'intero problema
    end
    xa = round(z(1:N)) == 1;
    p = zeros(1, m);  p(P.V(xa)) = P.S(xa);
    info.valore = val;
end
